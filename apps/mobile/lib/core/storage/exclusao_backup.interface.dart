/// Marca caminhos como fora do backup do sistema (SECURITY.md, backups do SO). No Android a exclusão é
/// declarativa (manifest + `res/xml`), então só o iOS precisa fazer algo em tempo de execução.
abstract interface class ExclusaoBackupInterface {
  /// Falha lança [ExcecaoArmazenamento]: guardar o cofre onde o backup o alcança não é aceitável.
  Future<void> excluir(List<String> caminhos);
}
