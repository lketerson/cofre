import 'dart:typed_data';

import '../../../../core/cryptography/valor_secreto.util.dart';
import '../../../../core/storage/banco_local.interface.dart';
import '../../domain/entities/campo_credencial.entity.dart';
import '../../domain/entities/credencial.entity.dart';
import '../../domain/entities/resumo_credencial.entity.dart';
import '../../domain/enums/tipo_campo_credencial.enum.dart';
import '../../domain/repositories/credencial.repository.interface.dart';

/// Credenciais no banco local cifrado (ADR-024). O banco deve estar aberto; se o cofre bloquear e o banco
/// fechar, as operações lançam [ExcecaoArmazenamento]. Os segredos entram e saem como cópias: o que o
/// repositório lê do banco é zerado depois de virar [ValorSecreto], e o que recebe nunca é assumido.
class RepositorioCredencialSqlite implements RepositorioCredencialInterface {
  RepositorioCredencialSqlite(BancoLocalInterface banco) : _banco = banco;

  final BancoLocalInterface _banco;
  Future<void>? _esquema;

  Future<void> _preparar() => _esquema ??= _criarEsquema().catchError((Object e) {
    _esquema = null;
    throw e;
  });

  Future<void> _criarEsquema() => _banco.transacao(() async {
    await _banco.executar('''
      create table if not exists credenciais (
        id text primary key not null,
        nome text not null,
        criado_em integer not null,
        atualizado_em integer not null
      )''');
    await _banco.executar('''
      create table if not exists origens (
        credencial_id text not null,
        ordem integer not null,
        origem text not null,
        primary key (credencial_id, ordem)
      )''');
    await _banco.executar('''
      create table if not exists campos (
        id text not null,
        credencial_id text not null,
        ordem integer not null,
        tipo text not null,
        rotulo text not null,
        segredo blob not null,
        primary key (credencial_id, id)
      )''');
  });

  @override
  Future<List<ResumoCredencial>> listarResumos() async {
    await _preparar();
    final linhas = await _banco.consultar(
      'select id, nome, criado_em, atualizado_em from credenciais order by criado_em, id',
    );
    final origens = await _origensPorCredencial();
    return [for (final l in linhas) _resumo(l, origens[l['id']] ?? const [])];
  }

  @override
  Future<ResumoCredencial?> obterResumo(String id) async {
    await _preparar();
    final linhas = await _banco.consultar('select id, nome, criado_em, atualizado_em from credenciais where id = ?', [
      id,
    ]);
    if (linhas.isEmpty) return null;
    return _resumo(linhas.first, (await _origensPorCredencial(id))[id] ?? const []);
  }

  @override
  Future<bool> existe(String id) async {
    await _preparar();
    return (await _banco.consultar('select 1 from credenciais where id = ?', [id])).isNotEmpty;
  }

  @override
  Future<List<Credencial>> listar() async {
    final resumos = await listarResumos();
    final credenciais = <Credencial>[];
    try {
      for (final r in resumos) {
        credenciais.add(await _completa(r));
      }
    } on Object {
      for (final c in credenciais) {
        for (final f in c.campos) {
          f.segredo.descartar();
        }
      }
      rethrow;
    }
    return credenciais;
  }

  @override
  Future<Credencial?> obter(String id) async {
    final resumo = await obterResumo(id);
    return resumo == null ? null : _completa(resumo);
  }

  @override
  Future<void> salvar(Credencial credencial) => salvarLote([credencial]);

  /// Uma única transação para o lote todo: `transacao` do banco não é reentrante, então a gravação de cada
  /// credencial ([_gravar]) não abre transação própria.
  @override
  Future<void> salvarLote(List<Credencial> credenciais) async {
    await _preparar();
    await _banco.transacao(() async {
      for (final c in credenciais) {
        await _gravar(c);
      }
    });
  }

  Future<void> _gravar(Credencial credencial) async {
    // Cópias próprias dos segredos, zeradas no fim: o banco copia os bytes ao gravar.
    final segredos = [for (final f in credencial.campos) f.segredo.usar(Uint8List.fromList)];
    try {
      await _apagar(credencial.id);
      await _banco.executar('insert into credenciais (id, nome, criado_em, atualizado_em) values (?, ?, ?, ?)', [
        credencial.id,
        credencial.nome,
        credencial.criadoEm.microsecondsSinceEpoch,
        credencial.atualizadoEm.microsecondsSinceEpoch,
      ]);
      for (var i = 0; i < credencial.origensPermitidas.length; i++) {
        await _banco.executar('insert into origens (credencial_id, ordem, origem) values (?, ?, ?)', [
          credencial.id,
          i,
          credencial.origensPermitidas[i],
        ]);
      }
      for (var i = 0; i < credencial.campos.length; i++) {
        final f = credencial.campos[i];
        await _banco.executar(
          'insert into campos (id, credencial_id, ordem, tipo, rotulo, segredo) values (?, ?, ?, ?, ?, ?)',
          [f.id, credencial.id, i, f.tipo.name, f.rotulo, segredos[i]],
        );
      }
    } finally {
      for (final s in segredos) {
        s.fillRange(0, s.length, 0);
      }
    }
  }

  @override
  Future<void> excluir(String id) async {
    await _preparar();
    await _banco.transacao(() => _apagar(id));
  }

  Future<void> _apagar(String id) async {
    for (final tabela in ['campos', 'origens']) {
      await _banco.executar('delete from $tabela where credencial_id = ?', [id]);
    }
    await _banco.executar('delete from credenciais where id = ?', [id]);
  }

  Future<Credencial> _completa(ResumoCredencial r) async {
    final linhas = await _banco.consultar(
      'select id, tipo, rotulo, segredo from campos where credencial_id = ? order by ordem',
      [r.id],
    );
    final campos = <CampoCredencial>[];
    for (final l in linhas) {
      final bytes = l['segredo']! as Uint8List;
      campos.add(
        CampoCredencial(
          id: l['id']! as String,
          tipo: TipoCampoCredencial.values.byName(l['tipo']! as String),
          rotulo: l['rotulo']! as String,
          segredo: ValorSecreto(bytes),
        ),
      );
      bytes.fillRange(0, bytes.length, 0);
    }
    return Credencial(
      id: r.id,
      nome: r.nome,
      origensPermitidas: r.origensPermitidas,
      campos: campos,
      criadoEm: r.criadoEm,
      atualizadoEm: r.atualizadoEm,
    );
  }

  Future<Map<Object?, List<String>>> _origensPorCredencial([String? id]) async {
    final linhas = await _banco.consultar(
      id == null
          ? 'select credencial_id, origem from origens order by credencial_id, ordem'
          : 'select credencial_id, origem from origens where credencial_id = ? order by ordem',
      id == null ? const [] : [id],
    );
    final mapa = <Object?, List<String>>{};
    for (final l in linhas) {
      (mapa[l['credencial_id']] ??= []).add(l['origem']! as String);
    }
    return mapa;
  }

  ResumoCredencial _resumo(Map<String, Object?> l, List<String> origens) => ResumoCredencial(
    id: l['id']! as String,
    nome: l['nome']! as String,
    origensPermitidas: origens,
    criadoEm: DateTime.fromMicrosecondsSinceEpoch(l['criado_em']! as int, isUtc: true),
    atualizadoEm: DateTime.fromMicrosecondsSinceEpoch(l['atualizado_em']! as int, isUtc: true),
  );
}
