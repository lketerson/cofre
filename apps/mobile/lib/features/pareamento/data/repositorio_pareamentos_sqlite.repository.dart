import '../../../../core/storage/banco_local.interface.dart';
import '../domain/entities/parceiro_pareado.entity.dart';
import '../domain/services/repositorio_pareamentos.interface.dart';

/// Pareamentos no banco local cifrado (ADR-024). Só guarda ids e chaves públicas: nada secreto.
final class RepositorioPareamentosSqlite implements RepositorioPareamentosInterface {
  RepositorioPareamentosSqlite(BancoLocalInterface banco) : _banco = banco;

  final BancoLocalInterface _banco;
  Future<void>? _esquema;

  Future<void> _preparar() => _esquema ??= _banco
      .executar('''
        create table if not exists pareamentos (
          id_dispositivo text primary key not null,
          chave_identidade text not null,
          nome text not null,
          pareado_em integer not null
        )''')
      .catchError((Object e) {
        _esquema = null;
        throw e;
      });

  @override
  Future<void> gravar(ParceiroPareado parceiro) async {
    await _preparar();
    await _banco.executar(
      'insert or replace into pareamentos (id_dispositivo, chave_identidade, nome, pareado_em) values (?, ?, ?, ?)',
      [parceiro.idDispositivo, parceiro.chaveIdentidade, parceiro.nome, parceiro.pareadoEmUtc.millisecondsSinceEpoch],
    );
  }

  @override
  Future<Map<String, String>> identidades() async {
    await _preparar();
    final linhas = await _banco.consultar('select id_dispositivo, chave_identidade from pareamentos');
    return {for (final l in linhas) l['id_dispositivo']! as String: l['chave_identidade']! as String};
  }
}
