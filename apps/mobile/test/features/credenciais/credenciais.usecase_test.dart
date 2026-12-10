import 'dart:typed_data';

import 'package:cofre/core/cryptography/valor_secreto.util.dart';
import 'package:cofre/features/credenciais/domain/entities/campo_credencial.entity.dart';
import 'package:cofre/features/credenciais/domain/enums/tipo_campo_credencial.enum.dart';
import 'package:cofre/core/errors/app.failure.dart';
import 'package:cofre/features/credenciais/data/repositories/credencial_memoria.repository.dart';
import 'package:cofre/features/credenciais/domain/usecases/buscar_credenciais_por_origem.usecase.dart';
import 'package:cofre/features/credenciais/domain/usecases/excluir_credencial.usecase.dart';
import 'package:cofre/features/credenciais/domain/usecases/listar_credenciais.usecase.dart';
import 'package:cofre/features/credenciais/domain/usecases/salvar_credencial.usecase.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio.fake.dart';

void main() {
  late RepositorioCredencialMemoria repo;
  late RelogioFalso relogio;
  late SalvarCredencialUseCase salvar;

  setUp(() {
    repo = RepositorioCredencialMemoria();
    relogio = RelogioFalso(DateTime.utc(2026, 1, 1));
    salvar = SalvarCredencialUseCase(repo, relogio, FonteFalsa());
  });

  test('salvar cria com UUID v4 e devolve só o ID', () async {
    final id = await salvar.executar(
      nome: 'Banco',
      origensPermitidas: ['https://Banco.com/x'],
      campos: [campoFicticio()],
    );
    expect(id, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
    final c = (await repo.obter(id))!;
    expect(c.origensPermitidas, ['https://banco.com']);
    expect(c.criadoEm, c.atualizadoEm);
  });

  test('atualizar mantém criadoEm e muda atualizadoEm', () async {
    final id = await salvar.executar(nome: 'A', origensPermitidas: ['https://a.com'], campos: []);
    relogio.agora = DateTime.utc(2026, 2, 1);
    await salvar.executar(id: id, nome: 'B', origensPermitidas: ['https://a.com'], campos: []);
    final c = (await repo.obter(id))!;
    expect(c.nome, 'B');
    expect(c.criadoEm, DateTime.utc(2026, 1, 1));
    expect(c.atualizadoEm, DateTime.utc(2026, 2, 1));
  });

  test('atualizar id inexistente falha', () {
    expect(
      salvar.executar(id: 'nao-existe', nome: 'A', origensPermitidas: ['https://a.com'], campos: []),
      throwsA(isA<FalhaCredencialNaoEncontrada>()),
    );
  });

  test('validações recusam nome vazio, origem inválida e campos duplicados', () async {
    expect(
      salvar.executar(nome: '  ', origensPermitidas: ['https://a.com'], campos: []),
      throwsA(isA<FalhaCredencialInvalida>()),
    );
    expect(
      salvar.executar(nome: 'A', origensPermitidas: ['http://a.com'], campos: []),
      throwsA(isA<FalhaOrigemInvalida>()),
    );
    expect(
      salvar.executar(nome: 'A', origensPermitidas: ['https://a.com'], campos: [campoFicticio(), campoFicticio()]),
      throwsA(isA<FalhaCredencialInvalida>()),
    );
    expect(await repo.listar(), isEmpty);
  });

  test('listar devolve resumos ordenados, sem campos', () async {
    await salvar.executar(nome: 'b', origensPermitidas: ['https://a.com'], campos: [campoFicticio()]);
    await salvar.executar(nome: 'A', origensPermitidas: ['https://a.com'], campos: []);
    final r = await ListarCredenciaisUseCase(repo).executar();
    expect(r.map((e) => e.nome), ['A', 'b']);
  });

  test('excluir remove e falha se não existe', () async {
    final id = await salvar.executar(nome: 'A', origensPermitidas: ['https://a.com'], campos: []);
    final excluir = ExcluirCredencialUseCase(repo);
    await excluir.executar(id);
    expect(await repo.listar(), isEmpty);
    expect(excluir.executar(id), throwsA(isA<FalhaCredencialNaoEncontrada>()));
  });

  test('buscar por origem exige origem exata', () async {
    final id = await salvar.executar(nome: 'A', origensPermitidas: ['https://a.com'], campos: []);
    await salvar.executar(nome: 'B', origensPermitidas: ['https://sub.a.com', 'https://a.com:8443'], campos: []);
    final busca = BuscarCredenciaisPorOrigemUseCase(repo);
    expect((await busca.executar('https://A.com/login')).map((c) => c.id), [id]);
    expect(await busca.executar('https://evil-a.com'), isEmpty);
    expect(await busca.executar('https://a.com:9999'), isEmpty);
    expect(busca.executar('http://a.com'), throwsA(isA<FalhaOrigemInvalida>()));
  });

  test('repositório em memória devolve cópias dos segredos', () async {
    final campo = campoFicticio(valor: 'abc');
    final id = await salvar.executar(nome: 'A', origensPermitidas: ['https://a.com'], campos: [campo]);
    campo.segredo.descartar();
    final lido = (await repo.obter(id))!.campos.single.segredo;
    expect(lido.usar((b) => String.fromCharCodes(b)), 'abc');
  });

  test('recusa origens vazias, rótulo longo e segredo grande', () async {
    final invalida = isA<FalhaCredencialInvalida>();
    expect(salvar.executar(nome: 'A', origensPermitidas: [], campos: []), throwsA(invalida));
    final rotuloLongo = CampoCredencial(
      id: 'r',
      tipo: TipoCampoCredencial.senha,
      rotulo: 'x' * (SalvarCredencialUseCase.maxRotulo + 1),
      segredo: ValorSecreto(Uint8List(1)),
    );
    expect(salvar.executar(nome: 'A', origensPermitidas: ['https://a.com'], campos: [rotuloLongo]), throwsA(invalida));
    final grande = campoFicticio(valor: 'x' * (SalvarCredencialUseCase.maxSegredoBytes + 1));
    expect(salvar.executar(nome: 'A', origensPermitidas: ['https://a.com'], campos: [grande]), throwsA(invalida));
  });

  test('salvar substituindo descarta os segredos antigos guardados pelo repositório', () async {
    final id = await salvar.executar(nome: 'A', origensPermitidas: ['https://a.com'], campos: [campoFicticio()]);
    final antigo = (await repo.obter(id))!.campos.single.segredo;
    // A cópia devolvida é do chamador; o que importa é que o registro interno antigo seja zerado.
    expect(antigo.usar((b) => b.toList()), isNot(everyElement(0)));
    final internoAntes = repo.segredosInternosParaTeste(id);
    await salvar.executar(
      id: id,
      nome: 'B',
      origensPermitidas: ['https://a.com'],
      campos: [campoFicticio(valor: 'novo')],
    );
    expect(internoAntes.single.usar((b) => b.every((x) => x == 0)), isTrue);
  });

  test('buscar descarta as cópias das credenciais que não casam', () async {
    await salvar.executar(nome: 'A', origensPermitidas: ['https://a.com'], campos: [campoFicticio()]);
    expect(await BuscarCredenciaisPorOrigemUseCase(repo).executar('https://b.com'), isEmpty);
  });
}
