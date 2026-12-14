import '../../../../core/storage/banco_local.interface.dart';
import '../domain/entities/registro_login_avulso.entity.dart';
import '../domain/services/historico_login_avulso.interface.dart';

/// Histórico de login avulso no banco local cifrado (ADR-024/030). Só origem e data (ms UTC).
final class HistoricoLoginAvulsoSqlite implements HistoricoLoginAvulsoInterface {
  HistoricoLoginAvulsoSqlite(BancoLocalInterface banco) : _banco = banco;

  final BancoLocalInterface _banco;
  Future<void>? _esquema;

  // Migração no padrão do app: a tabela nasce na primeira escrita/leitura, sem mexer nas existentes.
  Future<void> _preparar() => _esquema ??= _banco
      .executar('''
        create table if not exists historico_login_avulso (
          origem text not null,
          em integer not null,
          primary key (origem, em)
        )''')
      .catchError((Object e) {
        _esquema = null;
        throw e;
      });

  @override
  Future<void> registrar(RegistroLoginAvulso registro) async {
    await _preparar();
    await _inserir(registro);
  }

  @override
  Future<List<RegistroLoginAvulso>> listar() async {
    await _preparar();
    final linhas = await _banco.consultar('select origem, em from historico_login_avulso order by em, origem');
    return [
      for (final l in linhas)
        RegistroLoginAvulso(
          origem: l['origem']! as String,
          emUtc: DateTime.fromMillisecondsSinceEpoch(l['em']! as int, isUtc: true),
        ),
    ];
  }

  @override
  Future<void> importar(List<RegistroLoginAvulso> registros) async {
    await _preparar();
    await _banco.transacao(() async {
      for (final r in registros) {
        await _inserir(r);
      }
    });
  }

  Future<void> _inserir(RegistroLoginAvulso r) => _banco.executar(
    'insert or ignore into historico_login_avulso (origem, em) values (?, ?)',
    [r.origem, r.emUtc.millisecondsSinceEpoch],
  );
}
