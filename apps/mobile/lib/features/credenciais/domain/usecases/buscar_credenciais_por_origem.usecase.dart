import '../../../../core/errors/app.failure.dart';
import '../../../../core/protocol/origem.util.dart';
import '../entities/credencial.entity.dart';
import '../repositories/credencial.repository.interface.dart';

/// Credenciais cuja lista de origens contém exatamente a origem pedida (base do preenchimento, #21).
/// Subdomínio, porta diferente ou HTTP não casam.
class BuscarCredenciaisPorOrigemUseCase {
  const BuscarCredenciaisPorOrigemUseCase(this._repositorio);

  final RepositorioCredencialInterface _repositorio;

  Future<List<Credencial>> executar(String origem) async {
    final alvo = NormalizadorOrigem.normalizar(origem);
    if (alvo == null) throw const FalhaOrigemInvalida();
    final todas = await _repositorio.listar();
    return [
      for (final c in todas)
        if (c.origensPermitidas.contains(alvo)) c,
    ];
  }
}
