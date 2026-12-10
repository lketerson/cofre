import Flutter
import Foundation

/// Canal `cofre/armazenamento`: marca caminhos como excluídos do backup do iCloud/iTunes.
/// Marcar o diretório cobre também os arquivos auxiliares do SQLite (-wal, -shm, -journal) criados depois.
/// Erro fixo: nunca devolve o caminho nem texto de exceção.
enum ExclusaoBackupCanal {
  static func registrar(messenger: FlutterBinaryMessenger) {
    let canal = FlutterMethodChannel(name: "cofre/armazenamento", binaryMessenger: messenger)
    canal.setMethodCallHandler { chamada, resultado in
      guard chamada.method == "excluirDoBackup", let caminhos = chamada.arguments as? [String] else {
        resultado(FlutterMethodNotImplemented)
        return
      }
      for caminho in caminhos where FileManager.default.fileExists(atPath: caminho) {
        var url = URL(fileURLWithPath: caminho)
        var valores = URLResourceValues()
        valores.isExcludedFromBackup = true
        do {
          try url.setResourceValues(valores)
        } catch {
          resultado(FlutterError(code: "exclusao_backup", message: nil, details: nil))
          return
        }
      }
      resultado(nil)
    }
  }
}
