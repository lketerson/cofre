import CryptoKit
import XCTest

@testable import Runner

final class RunnerTests: XCTestCase {
  // ios/RunnerTests/RunnerTests.swift -> raiz do repo: sobe 5 componentes (arquivo, RunnerTests, ios, mobile, apps).
  private let vetores = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("packages/protocol/vetores")

  private func json(_ nome: String) throws -> [String: Any] {
    let dados = try Data(contentsOf: vetores.appendingPathComponent("\(nome).json"))
    return try XCTUnwrap(JSONSerialization.jsonObject(with: dados) as? [String: Any])
  }

  private func hex(_ s: Any?) -> Data {
    let t = Array((s as? String ?? "").utf8)
    var saida = Data()
    var i = 0
    while i + 1 < t.count {
      saida.append(UInt8(String(decoding: t[i...i + 1], as: UTF8.self), radix: 16)!)
      i += 2
    }
    return saida
  }

  func testVetorOficialRFC9180() throws {
    let v = try json("hpke-rfc9180")
    let privada = try Curve25519.KeyAgreement.PrivateKey(rawRepresentation: hex(v["skRm"]))
    var r = try HPKE.Recipient(
      privateKey: privada, ciphersuite: HpkeNativo.suite, info: hex(v["info"]), encapsulatedKey: hex(v["enc"]))
    let e = try XCTUnwrap((v["encryptions"] as? [[String: Any]])?.first)
    // O vetor oficial usa AAD não vazio; aqui o CryptoKit aceita AAD, só o app é que o mantém vazio.
    XCTAssertEqual(try r.open(hex(e["ct"]), authenticating: hex(e["aad"])), hex(e["pt"]))
  }

  func testAbreEnvelopesSeladosPeloTS() throws {
    let casos = try XCTUnwrap(try json("hpke-interop")["casos"] as? [[String: Any]])
    XCTAssertFalse(casos.isEmpty)
    for c in casos {
      let pt = try HpkeNativo.abrir(
        chavePrivada: hex(c["chavePrivada"]), enc: hex(c["enc"]), info: hex(c["info"]), ct: hex(c["ct"]))
      XCTAssertEqual(pt, hex(c["pt"]), c["nome"] as? String ?? "")
    }
  }

  func testAbreEnvelopesSeladosPeloTinkDoAndroid() throws {
    let casos = try XCTUnwrap(try json("hpke-interop-dart")["casos"] as? [[String: Any]])
    XCTAssertFalse(casos.isEmpty)
    for c in casos {
      let pt = try HpkeNativo.abrir(
        chavePrivada: hex(c["chavePrivada"]), enc: hex(c["enc"]), info: hex(c["info"]), ct: hex(c["ct"]))
      XCTAssertEqual(pt, hex(c["pt"]), c["nome"] as? String ?? "")
    }
  }

  func testIdaEVoltaEFalhas() throws {
    let par = HpkeNativo.gerarParChaves()
    let info = Data("cofre/teste".utf8)
    let claro = Data([1, 2, 3, 4])
    let env = try HpkeNativo.selar(chavePublica: par.publica, info: info, textoClaro: claro)
    XCTAssertEqual(env.enc.count, 32)
    XCTAssertEqual(try HpkeNativo.abrir(chavePrivada: par.privada, enc: env.enc, info: info, ct: env.ct), claro)
    XCTAssertThrowsError(try HpkeNativo.abrir(chavePrivada: par.privada, enc: env.enc, info: Data([0]), ct: env.ct))
    var adulterado = env.ct
    adulterado[adulterado.startIndex] ^= 1  // ct pode ser fatia de Data com startIndex != 0
    XCTAssertThrowsError(try HpkeNativo.abrir(chavePrivada: par.privada, enc: env.enc, info: info, ct: adulterado))
  }
}
