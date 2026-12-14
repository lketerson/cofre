import '../entities/registro_login_avulso.entity.dart';

/// Histórico dos logins avulsos (ADR-030), guardado no cofre cifrado: acompanha backup e troca de celular.
abstract interface class HistoricoLoginAvulsoInterface {
  Future<void> registrar(RegistroLoginAvulso registro);

  /// Do mais antigo ao mais recente.
  Future<List<RegistroLoginAvulso>> listar();

  /// Junta registros vindos de um backup numa transação; os repetidos (mesmo site e data) são ignorados.
  Future<void> importar(List<RegistroLoginAvulso> registros);
}
