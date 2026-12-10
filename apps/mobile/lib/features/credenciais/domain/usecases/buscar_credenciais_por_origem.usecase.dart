import '../../../../core/errors/app.failure.dart';
import '../../../../core/protocol/origem.util.dart';
import '../entities/credencial.entity.dart';
import '../repositories/credencial.repository.interface.dart';

/// Credenciais cuja lista de origens contém exatamente a origem pedida (base do preenchimento, #21).
/// Subdomínio, porta diferente ou HTTP não casam.
///
/// Posse dos segredos: as credenciais devolvidas trazem cópias de `ValorSecreto`; o chamador as
/// descarta (`segredo.descartar()`) assim que terminar de usar. As que não casam são descartadas aqui.
class BuscarCredenciaisPorOrigemUseCase {
  const BuscarCredenciaisPorOrigemUseCase(this._repositorio);

  final RepositorioCredencialInterface _repositorio;

  Future<List<Credencial>> executar(String origem) async {
    final alvo = NormalizadorOrigem.normalizar(origem);
    if (alvo == null) throw const FalhaOrigemInvalida();
    final todas = await _repositorio.listar();
    final casadas = <Credencial>[];
    for (final c in todas) {
      if (c.origensPermitidas.contains(alvo)) {
        casadas.add(c);
      } else {
        for (final campo in c.campos) {
          campo.segredo.descartar();
        }
      }
    }
    return casadas;
  }
}
