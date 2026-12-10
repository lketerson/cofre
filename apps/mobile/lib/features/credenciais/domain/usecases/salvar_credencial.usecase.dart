import '../../../../core/cryptography/fonte_aleatoria.util.dart';
import '../../../../core/errors/app.failure.dart';
import '../../../../core/protocol/origem.util.dart';
import '../../../../core/protocol/relogio.util.dart';
import '../../../../core/protocol/uuid.util.dart';
import '../entities/campo_credencial.entity.dart';
import '../entities/credencial.entity.dart';
import '../repositories/credencial.repository.interface.dart';

/// Cria (sem [id]) ou atualiza uma credencial e devolve só o ID, nunca a entidade com segredos.
///
/// Posse dos segredos: o repositório guarda a própria cópia e este caso de uso não descarta os
/// `ValorSecreto` de `campos`; quem os criou (o `SalvarCredencialCubit`) os descarta após salvar.
class SalvarCredencialUseCase {
  const SalvarCredencialUseCase(this._repositorio, this._relogio, this._fonte);

  static const maxNome = 200;
  static const maxOrigens = 20;
  static const maxCampos = 50;
  static const maxRotulo = 100;
  static const maxSegredoBytes = 4096;

  final RepositorioCredencialInterface _repositorio;
  final Relogio _relogio;
  final FonteAleatoria _fonte;

  Future<String> executar({
    String? id,
    required String nome,
    required List<String> origensPermitidas,
    required List<CampoCredencial> campos,
  }) async {
    final origens = _validar(nome, origensPermitidas, campos);
    final agora = _relogio.agoraUtc();
    final existente = id == null ? null : await _repositorio.obterResumo(id);
    if (id != null && existente == null) throw const FalhaCredencialNaoEncontrada();
    final credencial = Credencial(
      id: id ?? GeradorUuid.v4(_fonte),
      nome: nome,
      origensPermitidas: origens,
      campos: campos,
      criadoEm: existente?.criadoEm ?? agora,
      atualizadoEm: agora,
    );
    await _repositorio.salvar(credencial);
    return credencial.id;
  }

  /// Origens normalizadas e sem repetição; qualquer entrada fora das regras recusa a operação inteira.
  List<String> _validar(String nome, List<String> origens, List<CampoCredencial> campos) {
    if (nome.trim().isEmpty || nome.length > maxNome) throw const FalhaCredencialInvalida();
    if (origens.isEmpty || origens.length > maxOrigens || campos.length > maxCampos) {
      throw const FalhaCredencialInvalida();
    }
    final normalizadas = <String>{};
    for (final o in origens) {
      final n = NormalizadorOrigem.normalizar(o);
      if (n == null) throw const FalhaOrigemInvalida();
      normalizadas.add(n);
    }
    final ids = <String>{};
    for (final c in campos) {
      if (c.id.isEmpty || c.rotulo.trim().isEmpty || c.rotulo.length > maxRotulo || !ids.add(c.id)) {
        throw const FalhaCredencialInvalida();
      }
      if (c.segredo.tamanho > maxSegredoBytes) throw const FalhaCredencialInvalida();
    }
    return normalizadas.toList();
  }
}
