import 'dart:io';
import 'dart:typed_data';

import 'package:cofre/core/errors/app.failure.dart';
import 'package:cofre/core/storage/sqlite3.adapter.dart';
import 'package:cofre/features/credenciais/data/repositories/credencial_sqlite.repository.dart';
import 'package:cofre/features/credenciais/domain/entities/credencial.entity.dart';
import 'package:cofre/features/credenciais/domain/services/importacao_credenciais.service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../credenciais/apoio.fake.dart';

Credencial _cred(String id, {String valor = 'segredo-ficticio', String? campo2}) => Credencial(
  id: id,
  nome: 'Conta fictícia $id',
  origensPermitidas: const ['https://exemplo.test'],
  campos: [
    campoFicticio(id: 's', valor: '$valor-$id'),
    if (campo2 != null) campoFicticio(id: campo2, valor: 'outro-ficticio'),
  ],
  criadoEm: DateTime.utc(2026, 1, 2),
  atualizadoEm: DateTime.utc(2026, 2, 3),
);

void main() {
  late Directory dir;
  late BancoLocalSqlite banco;
  late RepositorioCredencialSqlite repo;
  late ServicoImportacaoCredenciais importador;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('cofre_importacao_');
    banco = BancoLocalSqlite.arquivo(caminho: '${dir.path}/cofre.db', exclusaoBackup: ExclusaoBackupNula());
    await banco.abrir(Uint8List.fromList(List.generate(32, (i) => i + 7)));
    repo = RepositorioCredencialSqlite(banco);
    importador = ServicoImportacaoCredenciais(repo, FonteFalsa());
  });
  tearDown(() async {
    await banco.fechar();
    dir.deleteSync(recursive: true);
  });

  Future<String> segredo(String id) async => (await repo.obter(id))!.campos.first.segredo.usar(String.fromCharCodes);

  group('falha no meio desfaz tudo (SQLCipher real)', () {
    test('salvarLote: a terceira viola a chave primária e nada fica', () async {
      await repo.salvar(_cred('a', valor: 'local'));
      final lote = [_cred('a', valor: 'novo'), _cred('b'), _cred('c', campo2: 's')];
      await expectLater(repo.salvarLote(lote), throwsA(anything));
      expect((await repo.listarResumos()).map((r) => r.id), ['a']);
      expect(await segredo('a'), 'local-a');
    });

    test('importar: falha vira FalhaBackup.armazenamento e o cofre fica intacto', () async {
      await repo.salvar(_cred('a', valor: 'local'));
      final lidas = [_cred('a', valor: 'novo'), _cred('b'), _cred('c', campo2: 's')];
      await expectLater(
        importador.importar(lidas, politica: PoliticaConflito.substituir),
        throwsA(isA<FalhaBackup>().having((f) => f.motivo, 'motivo', MotivoFalhaBackup.armazenamento)),
      );
      expect((await repo.listarResumos()).map((r) => r.id), ['a']);
      expect(await segredo('a'), 'local-a');
    });

    test('o banco continua utilizável depois do rollback', () async {
      await expectLater(repo.salvarLote([_cred('x'), _cred('y', campo2: 's')]), throwsA(anything));
      await repo.salvar(_cred('z'));
      expect((await repo.listarResumos()).map((r) => r.id), ['z']);
    });
  });

  group('conflitos', () {
    setUp(() => repo.salvar(_cred('a', valor: 'local')));

    test('cancelar (padrão): recusa tudo e não altera nada', () async {
      await expectLater(
        importador.importar([_cred('a', valor: 'novo'), _cred('b')]),
        throwsA(isA<FalhaBackup>().having((f) => f.motivo, 'motivo', MotivoFalhaBackup.conflito)),
      );
      expect((await repo.listarResumos()).map((r) => r.id), ['a']);
      expect(await segredo('a'), 'local-a');
    });

    test('idsEmConflito lista só os que já existem', () async {
      expect(await importador.idsEmConflito([_cred('a'), _cred('b')]), ['a']);
    });

    test('manterExistentes: ignora a conflitante', () async {
      final r = await importador.importar([
        _cred('a', valor: 'novo'),
        _cred('b'),
      ], politica: PoliticaConflito.manterExistentes);
      expect((r.importadas, r.substituidas, r.ignoradas, r.duplicadas), (1, 0, 1, 0));
      expect(await segredo('a'), 'local-a');
    });

    test('substituir: a importada vence', () async {
      final r = await importador.importar([
        _cred('a', valor: 'novo'),
        _cred('b'),
      ], politica: PoliticaConflito.substituir);
      expect((r.importadas, r.substituidas, r.ignoradas, r.duplicadas), (1, 1, 0, 0));
      expect(await segredo('a'), 'novo-a');
    });

    test('manterAmbos: a conflitante ganha UUID novo e a local fica', () async {
      final r = await importador.importar([
        _cred('a', valor: 'novo'),
        _cred('b'),
      ], politica: PoliticaConflito.manterAmbos);
      expect((r.importadas, r.substituidas, r.ignoradas, r.duplicadas), (1, 0, 0, 1));
      final ids = (await repo.listarResumos()).map((x) => x.id).toSet();
      expect(ids.length, 3);
      expect(ids, containsAll(['a', 'b']));
      expect(await segredo('a'), 'local-a');
      final novoId = ids.difference({'a', 'b'}).single;
      expect(await segredo(novoId), 'novo-a');
    });
  });

  for (final n in [1, 100, 1000]) {
    test('importa $n credenciais fictícias numa transação só', () async {
      final r = await importador.importar([for (var i = 0; i < n; i++) _cred('c$i')]);
      expect(r.importadas, n);
      expect((await repo.listarResumos()).length, n);
      expect(await segredo('c${n - 1}'), 'segredo-ficticio-c${n - 1}');
    }, timeout: const Timeout(Duration(minutes: 2)));
  }
}
