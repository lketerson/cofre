import '../entities/credencial.entity.dart';

/// Persistência das credenciais. A implementação durável aguarda ADR-024/025; falhas viram [FalhaApp].
abstract interface class RepositorioCredencialInterface {
  Future<List<Credencial>> listar();

  Future<Credencial?> obter(String id);

  /// Cria ou substitui pelo [Credencial.id].
  Future<void> salvar(Credencial credencial);

  Future<void> excluir(String id);
}
