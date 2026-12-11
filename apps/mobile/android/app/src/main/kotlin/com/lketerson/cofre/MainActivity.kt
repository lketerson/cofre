package com.lketerson.cofre

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cofre/hpke")
            .setMethodCallHandler { chamada, resultado -> tratarHpke(chamada, resultado) }
    }

    // Mensagem de erro fixa: nunca inclui dado de entrada nem texto de exceção (podem carregar segredo).
    private fun tratarHpke(chamada: MethodCall, resultado: MethodChannel.Result) {
        try {
            fun bytes(nome: String): ByteArray = chamada.argument<ByteArray>(nome)!!
            when (chamada.method) {
                "gerarParChaves" -> {
                    val (publica, privada) = HpkeNativo.gerarParChaves()
                    resultado.success(mapOf("chavePublica" to publica, "chavePrivada" to privada))
                }
                "selar" -> {
                    val e = HpkeNativo.selar(bytes("chavePublica"), bytes("info"), bytes("textoClaro"))
                    resultado.success(mapOf("enc" to e.enc, "ct" to e.ct))
                }
                "abrir" -> resultado.success(
                    HpkeNativo.abrir(
                        bytes("chavePublica"), bytes("chavePrivada"), bytes("enc"), bytes("info"), bytes("ct"),
                    ),
                )
                else -> resultado.notImplemented()
            }
        } catch (_: Exception) {
            resultado.error("hpke_falhou", chamada.method, null)
        }
    }
}
