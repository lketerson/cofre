package com.lketerson.cofre

import com.google.crypto.tink.hybrid.HpkeParameters
import com.google.crypto.tink.hybrid.internal.HpkeContext
import com.google.crypto.tink.hybrid.internal.HpkeKemPrivateKey
import com.google.crypto.tink.hybrid.internal.HpkePrimitiveFactory
import com.google.crypto.tink.util.Bytes
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Assume.assumeTrue
import org.junit.Test
import java.io.File

class HpkeNativoTest {
    // Os testes JVM rodam em android/app; os vetores ficam em packages/protocol/vetores.
    private val vetores = File("../../../../packages/protocol/vetores")

    private fun json(nome: String) = JSONObject(File(vetores, "$nome.json").readText())

    private fun hex(s: String) = ByteArray(s.length / 2) { s.substring(it * 2, it * 2 + 2).toInt(16).toByte() }

    private fun hex(b: ByteArray) = b.joinToString("") { "%02x".format(it) }

    private fun falha(bloco: () -> Unit) {
        try {
            bloco()
        } catch (_: Exception) {
            return
        }
        fail("era esperada uma exceção")
    }

    @Test
    fun `vetor oficial RFC 9180 abre pelo contexto interno do Tink (so teste)`() {
        val v = json("hpke-rfc9180")
        val sk = Bytes.copyFrom(hex(v.getString("skRm")))
        val pk = Bytes.copyFrom(hex(v.getString("pkRm")))
        val contexto = HpkeContext.createRecipientContext(
            hex(v.getString("enc")),
            HpkeKemPrivateKey(sk, pk),
            HpkePrimitiveFactory.createKem(HpkeParameters.KemId.DHKEM_X25519_HKDF_SHA256),
            HpkePrimitiveFactory.createKdf(HpkeParameters.KdfId.HKDF_SHA256),
            HpkePrimitiveFactory.createAead(HpkeParameters.AeadId.AES_256_GCM),
            hex(v.getString("info")),
        )
        val e = v.getJSONArray("encryptions").getJSONObject(0)
        assertArrayEquals(hex(e.getString("pt")), contexto.open(hex(e.getString("ct")), hex(e.getString("aad"))))
    }

    @Test
    fun `abre os envelopes selados pelo TS (hpke-interop)`() {
        val casos: JSONArray = json("hpke-interop").getJSONArray("casos")
        assertTrue(casos.length() > 0)
        for (i in 0 until casos.length()) {
            val c = casos.getJSONObject(i)
            val pt = HpkeNativo.abrir(
                hex(c.getString("chavePublica")), hex(c.getString("chavePrivada")),
                hex(c.getString("enc")), hex(c.getString("info")), hex(c.getString("ct")),
            )
            assertArrayEquals(c.getString("nome"), hex(c.getString("pt")), pt)
        }
    }

    @Test
    fun `ida e volta, info diferente e ct adulterado falham`() {
        val (publica, privada) = HpkeNativo.gerarParChaves()
        assertEquals(HpkeNativo.TAMANHO_CHAVE, publica.size)
        assertEquals(HpkeNativo.TAMANHO_CHAVE, privada.size)
        val info = "cofre/teste".toByteArray()
        val claro = byteArrayOf(1, 2, 3, 4)
        val env = HpkeNativo.selar(publica, info, claro)
        assertEquals(HpkeNativo.TAMANHO_CHAVE, env.enc.size)
        assertArrayEquals(claro, HpkeNativo.abrir(publica, privada, env.enc, info, env.ct))
        falha { HpkeNativo.abrir(publica, privada, env.enc, byteArrayOf(0), env.ct) }
        falha { HpkeNativo.abrir(publica, privada, env.enc, info, env.ct.also { it[0] = (it[0].toInt() xor 1).toByte() }) }
    }

    @Test
    fun `o que o Tink sela e RFC 9180 com AAD vazio (abre pelo contexto interno)`() {
        val (publica, privada) = HpkeNativo.gerarParChaves()
        val info = "cofre/teste".toByteArray()
        val claro = "dado fictício".toByteArray()
        val env = HpkeNativo.selar(publica, info, claro)
        val contexto = HpkeContext.createRecipientContext(
            env.enc,
            HpkeKemPrivateKey(Bytes.copyFrom(privada), Bytes.copyFrom(publica)),
            HpkePrimitiveFactory.createKem(HpkeParameters.KemId.DHKEM_X25519_HKDF_SHA256),
            HpkePrimitiveFactory.createKdf(HpkeParameters.KdfId.HKDF_SHA256),
            HpkePrimitiveFactory.createAead(HpkeParameters.AeadId.AES_256_GCM),
            info,
        )
        assertArrayEquals(claro, contexto.open(env.ct, ByteArray(0)))
    }

    /** Regenera hpke-interop-dart.json (chaves de teste geradas, dados fictícios): GERAR_VETORES=1 ./gradlew ... */
    @Test
    fun `gera hpke-interop-dart json`() {
        assumeTrue(System.getenv("GERAR_VETORES") != null)
        val entradas = listOf(
            Triple("login_request", "cofre/login/v1|sessao-ficticia-0002", """{"challenge":"desafio-ficticio-42"}"""),
            Triple("pt_acentuado", "cofre/login/v1", "dado fictício acentuado: ação"),
            Triple("pt_vazio", "cofre/teste", ""),
        )
        val casos = entradas.joinToString(",\n") { (nome, info, pt) ->
            val (publica, privada) = HpkeNativo.gerarParChaves()
            val env = HpkeNativo.selar(publica, info.toByteArray(), pt.toByteArray())
            """    {
      "nome": "$nome",
      "chavePrivada": "${hex(privada)}",
      "chavePublica": "${hex(publica)}",
      "info": "${hex(info.toByteArray())}",
      "pt": "${hex(pt.toByteArray())}",
      "enc": "${hex(env.enc)}",
      "ct": "${hex(env.ct)}"
    }"""
        }
        val descricao = "Selagens feitas pelo nativo do Android (Tink) para o TS abrir: RFC 9180 base, " +
            "kem 0x0020 / kdf 0x0001 / aead 0x0002. Chaves de teste geradas, dados fictícios. " +
            "Valores em hex; o TS abre (chavePrivada, enc, ct, info; aad sempre vazio) e confere pt."
        File(vetores, "hpke-interop-dart.json").writeText(
            """{
  "descricao": "$descricao",
  "suite": {
    "mode": 0,
    "kem_id": 32,
    "kdf_id": 1,
    "aead_id": 2
  },
  "casos": [
$casos
  ]
}
""",
        )
    }
}
