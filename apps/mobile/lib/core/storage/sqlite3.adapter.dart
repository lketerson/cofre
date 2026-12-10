import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';

import '../errors/app.exception.dart';
import 'banco_local.interface.dart';
import 'exclusao_backup.interface.dart';

/// SQLite com SQLCipher (build hook do pacote `sqlite3`, ver `pubspec.yaml`). Chave bruta, sem KDF.
class BancoLocalSqlite implements BancoLocalInterface {
  /// Em memória: só testes, nada vai para disco.
  BancoLocalSqlite.memoria() : _caminho = null, _exclusaoBackup = null;

  /// Arquivo no disco. A [exclusaoBackup] é obrigatória e chamada com o arquivo e o diretório do banco
  /// (cobre -wal/-journal) a cada abertura; se falhar, o banco não abre (ADR de backup do SO, #34).
  BancoLocalSqlite.arquivo({required String caminho, required ExclusaoBackupInterface exclusaoBackup})
    : _caminho = caminho, // ignore: prefer_initializing_formals
      _exclusaoBackup = exclusaoBackup; // ignore: prefer_initializing_formals

  final String? _caminho;
  final ExclusaoBackupInterface? _exclusaoBackup;
  Database? _db;
  Future<void> _fila = Future<void>.value();

  @override
  bool get aberto => _db != null;

  @override
  Future<void> abrir(Uint8List chave) async {
    if (_db != null) return;
    if (chave.length != 32) throw const ExcecaoArmazenamento(causaSegura: 'chave do banco inválida');
    Database? db;
    try {
      db = _caminho == null ? sqlite3.openInMemory() : sqlite3.open(_caminho);
      db.execute('pragma key = "x\'${_hex(chave)}\'"');
      // Sem SQLCipher o pragma acima seria ignorado e o arquivo ficaria em claro: abortar.
      final versao = db.select('pragma cipher_version');
      if (versao.isEmpty || '${versao.first.values.first}'.isEmpty) {
        throw const ExcecaoArmazenamento(causaSegura: 'SQLCipher ausente');
      }
      db.select('select count(*) from sqlite_master'); // chave errada falha aqui
      final caminho = _caminho;
      if (caminho != null) await _exclusaoBackup!.excluir([caminho, File(caminho).parent.path]);
      _db = db;
    } on ExcecaoArmazenamento {
      db?.close();
      rethrow;
    } on Object {
      db?.close();
      throw const ExcecaoArmazenamento(causaSegura: 'falha ao abrir o banco');
    }
  }

  Database get _aberto {
    final db = _db;
    if (db == null) throw const ExcecaoArmazenamento(causaSegura: 'banco fechado');
    return db;
  }

  @override
  Future<void> executar(String sql, [List<Object?> parametros = const []]) async {
    try {
      _aberto.execute(sql, parametros);
    } on ExcecaoArmazenamento {
      rethrow;
    } on Object {
      throw const ExcecaoArmazenamento(causaSegura: 'falha ao executar');
    }
  }

  @override
  Future<List<Map<String, Object?>>> consultar(String sql, [List<Object?> parametros = const []]) async {
    try {
      return [for (final linha in _aberto.select(sql, parametros)) Map<String, Object?>.of(linha)];
    } on ExcecaoArmazenamento {
      rethrow;
    } on Object {
      throw const ExcecaoArmazenamento(causaSegura: 'falha ao consultar');
    }
  }

  @override
  Future<T> transacao<T>(Future<T> Function() acao) {
    final anterior = _fila;
    final resultado = anterior.then((_) async {
      await executar('begin immediate');
      try {
        final r = await acao();
        await executar('commit');
        return r;
      } on Object {
        if (_db != null) await executar('rollback').catchError((Object _) {});
        rethrow;
      }
    });
    _fila = resultado.then<void>((_) {}, onError: (Object _) {});
    return resultado;
  }

  @override
  Future<void> fechar() async {
    _db?.close();
    _db = null;
  }

  static String _hex(Uint8List b) => [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
}
