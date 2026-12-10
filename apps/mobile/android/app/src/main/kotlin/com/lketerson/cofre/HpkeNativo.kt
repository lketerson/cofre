package com.lketerson.cofre

import com.google.crypto.tink.HybridDecrypt
import com.google.crypto.tink.HybridEncrypt
import com.google.crypto.tink.InsecureSecretKeyAccess
import com.google.crypto.tink.KeysetHandle
import com.google.crypto.tink.RegistryConfiguration
import com.google.crypto.tink.hybrid.HpkeParameters
import com.google.crypto.tink.hybrid.HpkePrivateKey
import com.google.crypto.tink.hybrid.HpkePublicKey
import com.google.crypto.tink.hybrid.HybridConfig
import com.google.crypto.tink.util.Bytes
import com.google.crypto.tink.util.SecretBytes

/**
 * HPKE RFC 9180, modo base, DHKEM(X25519, HKDF-SHA256) + HKDF-SHA256 + AES-256-GCM, single-shot.
 * Só a API pública do Tink (HybridEncrypt/HybridDecrypt sobre chaves HPKE NO_PREFIX).
 * AAD é sempre vazio (a API pública não aceita AAD); o contexto vai inteiro no info.
 * Segredos nunca são logados nem entram em mensagens de exceção.
 */
object HpkeNativo {
    const val TAMANHO_CHAVE = 32 // X25519: enc, chave pública e privada têm 32 bytes.

    private val parametros: HpkeParameters by lazy {
        HybridConfig.register()
        HpkeParameters.builder()
            .setVariant(HpkeParameters.Variant.NO_PREFIX)
            .setKemId(HpkeParameters.KemId.DHKEM_X25519_HKDF_SHA256)
            .setKdfId(HpkeParameters.KdfId.HKDF_SHA256)
            .setAeadId(HpkeParameters.AeadId.AES_256_GCM)
            .build()
    }

    class Envelope(val enc: ByteArray, val ct: ByteArray)

    /** Retorna (chavePublica, chavePrivada), 32 bytes cada. */
    fun gerarParChaves(): Pair<ByteArray, ByteArray> {
        val chave = KeysetHandle.generateNew(parametros).getAt(0).key as HpkePrivateKey
        return Pair(
            chave.publicKey.publicKeyBytes.toByteArray(),
            chave.privateKeyBytes.toByteArray(InsecureSecretKeyAccess.get()),
        )
    }

    fun selar(chavePublica: ByteArray, info: ByteArray, textoClaro: ByteArray): Envelope {
        val publica = HpkePublicKey.create(parametros, Bytes.copyFrom(chavePublica), null)
        val handle = KeysetHandle.newBuilder()
            .addEntry(KeysetHandle.importKey(publica).withFixedId(1).makePrimary())
            .build()
        val saida = handle.getPrimitive(RegistryConfiguration.get(), HybridEncrypt::class.java)
            .encrypt(textoClaro, info)
        // Saída do Tink NO_PREFIX = enc || ciphertext.
        return Envelope(saida.copyOfRange(0, TAMANHO_CHAVE), saida.copyOfRange(TAMANHO_CHAVE, saida.size))
    }

    fun abrir(chavePublica: ByteArray, chavePrivada: ByteArray, enc: ByteArray, info: ByteArray, ct: ByteArray): ByteArray {
        val publica = HpkePublicKey.create(parametros, Bytes.copyFrom(chavePublica), null)
        val privada = HpkePrivateKey.create(publica, SecretBytes.copyFrom(chavePrivada, InsecureSecretKeyAccess.get()))
        val handle = KeysetHandle.newBuilder()
            .addEntry(KeysetHandle.importKey(privada).withFixedId(1).makePrimary())
            .build()
        return handle.getPrimitive(RegistryConfiguration.get(), HybridDecrypt::class.java)
            .decrypt(enc + ct, info)
    }
}
