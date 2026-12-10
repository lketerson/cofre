import CryptoKit
import Flutter
import Foundation

/// HPKE RFC 9180, modo base, DHKEM(X25519, HKDF-SHA256) + HKDF-SHA256 + AES-256-GCM, single-shot (CryptoKit, iOS 17+).
/// AAD é sempre vazio; o contexto do protocolo vai inteiro no info. Segredos nunca são logados.
enum HpkeNativo {
  static let suite = HPKE.Ciphersuite(kem: .Curve25519_HKDF_SHA256, kdf: .HKDF_SHA256, aead: .AES_GCM_256)

  static func gerarParChaves() -> (publica: Data, privada: Data) {
    let chave = Curve25519.KeyAgreement.PrivateKey()
    return (chave.publicKey.rawRepresentation, chave.rawRepresentation)
  }

  static func selar(chavePublica: Data, info: Data, textoClaro: Data) throws -> (enc: Data, ct: Data) {
    let publica = try Curve25519.KeyAgreement.PublicKey(rawRepresentation: chavePublica)
    var remetente = try HPKE.Sender(recipientKey: publica, ciphersuite: suite, info: info)
    let ct = try remetente.seal(textoClaro, authenticating: Data())
    return (remetente.encapsulatedKey, ct)
  }

  static func abrir(chavePrivada: Data, enc: Data, info: Data, ct: Data) throws -> Data {
    let privada = try Curve25519.KeyAgreement.PrivateKey(rawRepresentation: chavePrivada)
    var destinatario = try HPKE.Recipient(privateKey: privada, ciphersuite: suite, info: info, encapsulatedKey: enc)
    return try destinatario.open(ct, authenticating: Data())
  }
}

/// Canal `cofre/hpke`. Erro fixo: nunca devolve texto de exceção nem dado de entrada (podem carregar segredo).
enum HpkeCanal {
  static func registrar(messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "cofre/hpke", binaryMessenger: messenger).setMethodCallHandler { chamada, resultado in
      func bytes(_ nome: String) throws -> Data {
        guard let args = chamada.arguments as? [String: Any], let b = args[nome] as? FlutterStandardTypedData else {
          throw CocoaError(.coderInvalidValue)
        }
        return b.data
      }
      do {
        switch chamada.method {
        case "gerarParChaves":
          let par = HpkeNativo.gerarParChaves()
          resultado([
            "chavePublica": FlutterStandardTypedData(bytes: par.publica),
            "chavePrivada": FlutterStandardTypedData(bytes: par.privada),
          ])
        case "selar":
          let e = try HpkeNativo.selar(
            chavePublica: bytes("chavePublica"), info: bytes("info"), textoClaro: bytes("textoClaro"))
          resultado(["enc": FlutterStandardTypedData(bytes: e.enc), "ct": FlutterStandardTypedData(bytes: e.ct)])
        case "abrir":
          let pt = try HpkeNativo.abrir(
            chavePrivada: bytes("chavePrivada"), enc: bytes("enc"), info: bytes("info"), ct: bytes("ct"))
          resultado(FlutterStandardTypedData(bytes: pt))
        default:
          resultado(FlutterMethodNotImplemented)
        }
      } catch {
        resultado(FlutterError(code: "hpke_falhou", message: chamada.method, details: nil))
      }
    }
  }
}
