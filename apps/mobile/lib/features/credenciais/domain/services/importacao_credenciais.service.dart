import '../../../../core/cryptography/fonte_aleatoria.util.dart';
import '../../../../core/cryptography/valor_secreto.util.dart';
import '../../../../core/errors/app.failure.dart';
import '../../../../core/protocol/uuid.util.dart';
import '../entities/campo_credencial.entity.dart';
import '../entities/credencial.entity.dart';
import '../repositories/credencial.repository.interface.dart';

/// O que fazer com credenciais importadas cujo UUID já existe no cofre. Nunca se sobrescreve em silêncio:
/// o padrão é [cancelar], e [substituir] só acontece quando o chamador a pede (após confirmação do usuário).
enum PoliticaConflito {
  /// Recusa a importação inteira se houver qualquer conflito.
  cancelar,

  /// Ignora as importadas que conflitam; o cofre fica como está.
  manterExistentes,

  /// A importada substitui a existente.
  substituir,

  /// Guarda as duas: a importada que conflita ganha um UUID novo.
  manterAmbos,
}

final class ResultadoImportacao {
  const ResultadoImportacao({
    required this.importadas,
    required this.substituidas,
    required this.ignoradas,
    this.duplicadas = 0,
  });
  final int importadas;
  final int substituidas;
  final int ignoradas;

  /// Conflitos guardados com UUID novo ([PoliticaConflito.manterAmbos]); não entram em [importadas].
  final int duplicadas;
}

/// Rotina única de importação (backup e migração óptica): recebe credenciais já validadas
/// (`CodecCredenciaisJson.ler`), resolve conflitos pela política e grava tudo numa transação só
/// ([RepositorioCredencialInterface.salvarLote]): ou entra tudo, ou nada. O chamador continua dono dos
/// segredos de [lidas] e os descarta.
class ServicoImportacaoCredenciais {
  ServicoImportacaoCredenciais(this._repositorio, this._fonte);

  final RepositorioCredencialInterface _repositorio;
  final FonteAleatoria _fonte;

  /// IDs de [lidas] que já existem no cofre, para o usuário confirmar antes de [importar].
  Future<List<String>> idsEmConflito(List<Credencial> lidas) async {
    final existentes = {for (final r in await _repositorio.listarResumos()) r.id};
    return [
      for (final c in lidas)
        if (existentes.contains(c.id)) c.id,
    ];
  }

  Future<ResultadoImportacao> importar(
    List<Credencial> lidas, {
    PoliticaConflito politica = PoliticaConflito.cancelar,
  }) async {
    final existentes = {for (final r in await _repositorio.listarResumos()) r.id};
    final conflitos = lidas.where((c) => existentes.contains(c.id)).length;
    if (conflitos > 0 && politica == PoliticaConflito.cancelar) {
      throw const FalhaBackup(MotivoFalhaBackup.conflito);
    }
    final copias = <Credencial>[];
    try {
      final usados = {...existentes, for (final c in lidas) c.id};
      final gravar = <Credencial>[];
      for (final c in lidas) {
        if (!existentes.contains(c.id) || politica == PoliticaConflito.substituir) {
          gravar.add(c);
        } else if (politica == PoliticaConflito.manterAmbos) {
          var novoId = GeradorUuid.v4(_fonte);
          while (!usados.add(novoId)) {
            novoId = GeradorUuid.v4(_fonte);
          }
          final copia = _comNovoId(c, novoId);
          copias.add(copia);
          gravar.add(copia);
        }
      }
      try {
        await _repositorio.salvarLote(gravar);
      } on Object {
        throw const FalhaBackup(MotivoFalhaBackup.armazenamento);
      }
      final substituidas = politica == PoliticaConflito.substituir ? conflitos : 0;
      final duplicadas = politica == PoliticaConflito.manterAmbos ? conflitos : 0;
      return ResultadoImportacao(
        importadas: gravar.length - substituidas - duplicadas,
        substituidas: substituidas,
        duplicadas: duplicadas,
        ignoradas: lidas.length - gravar.length,
      );
    } finally {
      for (final c in copias) {
        for (final f in c.campos) {
          f.segredo.descartar();
        }
      }
    }
  }

  Credencial _comNovoId(Credencial c, String id) => Credencial(
    id: id,
    nome: c.nome,
    origensPermitidas: c.origensPermitidas,
    campos: [
      for (final f in c.campos)
        CampoCredencial(id: f.id, tipo: f.tipo, rotulo: f.rotulo, segredo: f.segredo.usar(ValorSecreto.new)),
    ],
    criadoEm: c.criadoEm,
    atualizadoEm: c.atualizadoEm,
  );
}
