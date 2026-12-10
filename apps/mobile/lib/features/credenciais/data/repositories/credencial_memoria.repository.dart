import '../../../../core/cryptography/valor_secreto.util.dart';
import '../../domain/entities/campo_credencial.entity.dart';
import '../../domain/entities/credencial.entity.dart';
import '../../domain/entities/resumo_credencial.entity.dart';
import '../../domain/repositories/credencial.repository.interface.dart';

/// Implementação em memória para testes e composição provisória; não persiste nada.
/// Guarda e devolve cópias dos segredos, para o chamador poder descartar os seus sem afetar o repositório.
class RepositorioCredencialMemoria implements RepositorioCredencialInterface {
  final _porId = <String, Credencial>{};

  @override
  Future<List<ResumoCredencial>> listarResumos() async => [for (final c in _porId.values) _resumo(c)];

  @override
  Future<ResumoCredencial?> obterResumo(String id) async {
    final c = _porId[id];
    return c == null ? null : _resumo(c);
  }

  @override
  Future<bool> existe(String id) async => _porId.containsKey(id);

  @override
  Future<List<Credencial>> listar() async => [for (final c in _porId.values) _copiar(c)];

  @override
  Future<Credencial?> obter(String id) async {
    final c = _porId[id];
    return c == null ? null : _copiar(c);
  }

  @override
  Future<void> salvar(Credencial credencial) async {
    final anterior = _porId[credencial.id];
    _porId[credencial.id] = _copiar(credencial);
    _descartarCampos(anterior);
  }

  /// Tudo ou nada: as cópias são feitas antes de tocar no mapa, que só muda ao final.
  @override
  Future<void> salvarLote(List<Credencial> credenciais) async {
    final copias = [for (final c in credenciais) _copiar(c)];
    for (final c in copias) {
      final anterior = _porId[c.id];
      _porId[c.id] = c;
      _descartarCampos(anterior);
    }
  }

  @override
  Future<void> excluir(String id) async => _descartarCampos(_porId.remove(id));

  void _descartarCampos(Credencial? c) => c?.campos.forEach((f) => f.segredo.descartar());

  ResumoCredencial _resumo(Credencial c) => ResumoCredencial(
    id: c.id,
    nome: c.nome,
    origensPermitidas: c.origensPermitidas,
    criadoEm: c.criadoEm,
    atualizadoEm: c.atualizadoEm,
  );

  /// Só para testes: os segredos do registro interno (não cópias), para verificar o descarte.
  List<ValorSecreto> segredosInternosParaTeste(String id) => [for (final f in _porId[id]!.campos) f.segredo];

  Credencial _copiar(Credencial c) => Credencial(
    id: c.id,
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
