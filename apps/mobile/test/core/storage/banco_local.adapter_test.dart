import 'dart:io';
import 'dart:typed_data';

import 'package:cofre/core/errors/app.exception.dart';
import 'package:cofre/core/storage/sqlite3.adapter.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/credenciais/apoio.fake.dart';

import 'package:sqlite3/sqlite3.dart' as plano;

Uint8List chave(int base) => Uint8List.fromList(List.generate(32, (i) => (base + i) & 0xff));

void main() {
  late Directory dir;
  late String caminho;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('cofre_banco_');
    caminho = '${dir.path}/cofre.db';
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('SQLCipher está presente (cipher_version não vazio)', () async {
    final db = plano.sqlite3.openInMemory();
    final v = db.select('pragma cipher_version');
    db.close();
    expect(v, isNotEmpty);
    expect('${v.first.values.first}', isNotEmpty);
  });

  test('abre e fecha com a chave certa e os dados persistem', () async {
    final a = BancoLocalSqlite.arquivo(caminho: caminho, exclusaoBackup: ExclusaoBackupNula());
    await a.abrir(chave(1));
    await a.executar('create table t (v text)');
    await a.executar('insert into t values (?)', ['x']);
    await a.fechar();
    expect(a.aberto, isFalse);

    final b = BancoLocalSqlite.arquivo(caminho: caminho, exclusaoBackup: ExclusaoBackupNula());
    await b.abrir(chave(1));
    expect(await b.consultar('select v from t'), [
      {'v': 'x'},
    ]);
    await b.fechar();
    await b.fechar(); // idempotente
  });

  test('chave errada falha fechado, sem vazar a chave', () async {
    final a = BancoLocalSqlite.arquivo(caminho: caminho, exclusaoBackup: ExclusaoBackupNula());
    await a.abrir(chave(1));
    await a.executar('create table t (v text)');
    await a.fechar();

    final b = BancoLocalSqlite.arquivo(caminho: caminho, exclusaoBackup: ExclusaoBackupNula());
    await expectLater(
      b.abrir(chave(2)),
      throwsA(
        isA<ExcecaoArmazenamento>().having((e) => e.toString() + (e.causaSegura ?? ''), 'msg', isNot(contains('0102'))),
      ),
    );
    expect(b.aberto, isFalse);
    await expectLater(b.consultar('select 1'), throwsA(isA<ExcecaoArmazenamento>()));
  });

  test('chave com tamanho errado é recusada', () async {
    final b = BancoLocalSqlite.arquivo(caminho: caminho, exclusaoBackup: ExclusaoBackupNula());
    await expectLater(b.abrir(Uint8List(16)), throwsA(isA<ExcecaoArmazenamento>()));
    expect(File(caminho).existsSync(), isFalse);
  });

  test('o arquivo não tem texto claro nem abre sem chave', () async {
    const marca = 'MARCA_FICTICIA_QWXZ';
    final a = BancoLocalSqlite.arquivo(caminho: caminho, exclusaoBackup: ExclusaoBackupNula());
    await a.abrir(chave(7));
    await a.executar('create table segredos (nome text, valor blob)');
    await a.executar('insert into segredos values (?, ?)', [marca, Uint8List.fromList('${marca}_SEGREDO'.codeUnits)]);
    await a.fechar();

    final bytes = File(caminho).readAsBytesSync();
    final texto = String.fromCharCodes(bytes);
    expect(texto, isNot(contains(marca)));
    expect(texto, isNot(contains('segredos')));
    expect(texto, isNot(contains('SQLite format 3')));

    final claro = plano.sqlite3.open(caminho);
    expect(() => claro.select('select count(*) from sqlite_master'), throwsA(isA<plano.SqliteException>()));
    claro.close();
  });

  test('transação desfaz se a ação lançar e serializa chamadas', () async {
    final a = BancoLocalSqlite.arquivo(caminho: caminho, exclusaoBackup: ExclusaoBackupNula());
    await a.abrir(chave(3));
    await a.executar('create table t (v integer)');
    await expectLater(
      a.transacao(() async {
        await a.executar('insert into t values (1)');
        throw StateError('falha');
      }),
      throwsStateError,
    );
    await Future.wait([
      a.transacao(() async => a.executar('insert into t values (2)')),
      a.transacao(() async => a.executar('insert into t values (3)')),
    ]);
    expect(await a.consultar('select v from t order by v'), [
      {'v': 2},
      {'v': 3},
    ]);
    await a.fechar();
  });
}
