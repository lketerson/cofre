import '../entities/credencial.entity.dart';
import '../entities/resumo_credencial.entity.dart';

/// Persistência das credenciais. A implementação durável aguarda ADR-024/025; falhas viram [FalhaApp].
///
/// Segredos: [listar] e [obter] devolvem cópias dos [ValorSecreto]; quem recebe descarta. Prefira
/// [listarResumos], [obterResumo] e [existe], que nunca tocam em segredo.
abstract interface class RepositorioCredencialInterface {
  Future<List<ResumoCredencial>> listarResumos();

  Future<ResumoCredencial?> obterResumo(String id);

  Future<bool> existe(String id);

  /// Credenciais completas, com cópias dos segredos. Só para quem precisa deles (ex.: busca por origem).
  Future<List<Credencial>> listar();

  Future<Credencial?> obter(String id);

  /// Cria ou substitui pelo [Credencial.id]; o repositório guarda cópia e não assume os segredos recebidos.
  Future<void> salvar(Credencial credencial);

  /// Cria ou substitui todas numa transação única: se qualquer uma falhar, nenhuma alteração fica.
  /// Mesmas regras de [salvar] sobre cópias dos segredos.
  Future<void> salvarLote(List<Credencial> credenciais);

  Future<void> excluir(String id);
}
