import 'dart:io';
import 'dart:typed_data';

import 'package:cofre/core/cryptography/valor_secreto.util.dart';
import 'package:cofre/core/errors/app.exception.dart';
import 'package:cofre/core/storage/sqlite3.adapter.dart';
import 'package:cofre/features/credenciais/data/repositories/credencial_sqlite.repository.dart';
import 'package:cofre/features/credenciais/domain/entities/credencial.entity.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio.fake.dart';

Credencial cred(String id, {String nome = 'Banco fictício', String valor = 'valor-ficticio'}) => Credencial(
  id: id,
  nome: nome,
  origensPermitidas: const ['https://exemplo.test', 'https://outro.test'],
  campos: [
    campoFicticio(id: 'a', valor: valor),
    campoFicticio(id: 'b', valor: '$valor-2'),
  ],
  criadoEm: DateTime.utc(2026, 12, 10, 12),
  atualizadoEm: DateTime.utc(2026, 12, 10, 13),
);

String texto(ValorSecreto s) => s.usar(String.fromCharCodes);

void main() {
  late Directory dir;
  late String caminho;
  late BancoLocalSqlite banco;
  late RepositorioCredencialSqlite repo;
  final chave = Uint8List.fromList(List.generate(32, (i) => i + 9));

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('cofre_repo_');
    caminho = '${dir.path}/cofre.db';
    banco = BancoLocalSqlite.arquivo(caminho: caminho, exclusaoBackup: ExclusaoBackupNula());
    await banco.abrir(chave);
    repo = RepositorioCredencialSqlite(banco);
  });
  tearDown(() async {
    await banco.fechar();
    dir.deleteSync(recursive: true);
  });

  test('salva e lê de volta com campos, origens e datas', () async {
    final original = cred('1');
    await repo.salvar(original);
    final lida = (await repo.obter('1'))!;
    expect(lida, original);
    expect([for (final f in lida.campos) texto(f.segredo)], ['valor-ficticio', 'valor-ficticio-2']);
    expect(await repo.existe('1'), isTrue);
    expect(await repo.existe('2'), isFalse);
    expect(await repo.obter('2'), isNull);
  });

  test('salvar não assume nem altera os segredos recebidos', () async {
    final original = cred('1');
    await repo.salvar(original);
    expect(texto(original.campos.first.segredo), 'valor-ficticio');
  });

  test('salvar com o mesmo id substitui campos e origens', () async {
    await repo.salvar(cred('1'));
    await repo.salvar(
      Credencial(
        id: '1',
        nome: 'Novo',
        origensPermitidas: const ['https://novo.test'],
        campos: [campoFicticio(id: 'z', valor: 'novo-ficticio')],
        criadoEm: DateTime.utc(2026),
        atualizadoEm: DateTime.utc(2027),
      ),
    );
    final r = (await repo.obter('1'))!;
    expect(r.nome, 'Novo');
    expect(r.origensPermitidas, ['https://novo.test']);
    expect(r.campos.map((c) => c.id), ['z']);
    expect(await repo.listarResumos(), hasLength(1));
  });

  test('resumos e listar não misturam credenciais', () async {
    await repo.salvar(cred('1', nome: 'A'));
    await repo.salvar(cred('2', nome: 'B', valor: 'outro'));
    final resumos = await repo.listarResumos();
    expect(resumos.map((r) => r.nome), unorderedEquals(['A', 'B']));
    expect(resumos.every((r) => r.origensPermitidas.length == 2), isTrue);
    expect((await repo.obterResumo('2'))!.nome, 'B');
    final todas = await repo.listar();
    expect(todas, hasLength(2));
    expect(texto(todas.firstWhere((c) => c.id == '2').campos.first.segredo), 'outro');
  });

  test('excluir remove tudo e ignora id inexistente', () async {
    await repo.salvar(cred('1'));
    await repo.excluir('1');
    await repo.excluir('nada');
    expect(await repo.existe('1'), isFalse);
    expect(await banco.consultar('select count(*) n from campos'), [
      {'n': 0},
    ]);
    expect(await banco.consultar('select count(*) n from origens'), [
      {'n': 0},
    ]);
  });

  test('persiste entre aberturas e falha fechado com o banco fechado', () async {
    await repo.salvar(cred('1'));
    await banco.fechar();
    await expectLater(repo.obter('1'), throwsA(isA<ExcecaoArmazenamento>()));

    final novo = BancoLocalSqlite.arquivo(caminho: caminho, exclusaoBackup: ExclusaoBackupNula());
    await novo.abrir(chave);
    final r = RepositorioCredencialSqlite(novo);
    expect(texto((await r.obter('1'))!.campos.first.segredo), 'valor-ficticio');
    await novo.fechar();
  });

  test('o arquivo do banco não contém texto claro da credencial', () async {
    await repo.salvar(cred('1', nome: 'NOME_FICTICIO_QWXZ', valor: 'SEGREDO_FICTICIO_QWXZ'));
    await banco.fechar();
    final conteudo = String.fromCharCodes(File(caminho).readAsBytesSync());
    for (final marca in ['NOME_FICTICIO_QWXZ', 'SEGREDO_FICTICIO_QWXZ', 'exemplo.test', 'credenciais']) {
      expect(conteudo, isNot(contains(marca)));
    }
  });
}
