import '../../../../core/cryptography/valor_secreto.util.dart';
import '../../domain/entities/campo_credencial.entity.dart';
import '../../domain/entities/credencial.entity.dart';
import '../../domain/repositories/credencial.repository.interface.dart';

/// Implementação em memória para testes e composição provisória; não persiste nada.
/// Guarda e devolve cópias dos segredos, para o chamador poder descartar os seus sem afetar o repositório.
class RepositorioCredencialMemoria implements RepositorioCredencialInterface {
  final _porId = <String, Credencial>{};

  @override
  Future<List<Credencial>> listar() async => [for (final c in _porId.values) _copiar(c)];

  @override
  Future<Credencial?> obter(String id) async {
    final c = _porId[id];
    return c == null ? null : _copiar(c);
  }

  @override
  Future<void> salvar(Credencial credencial) async => _porId[credencial.id] = _copiar(credencial);

  @override
  Future<void> excluir(String id) async {
    _porId.remove(id)?.campos.forEach((c) => c.segredo.descartar());
  }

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
