import 'dart:async';

import 'package:cofre/core/biometrics/autenticacao_biometrica.interface.dart';
import 'package:cofre/core/errors/app.failure.dart';
import 'package:cofre/core/protocol/relogio.util.dart';
import 'package:cofre/features/cofre/domain/enums/estado_acesso_cofre.enum.dart';
import 'package:cofre/features/cofre/domain/services/acesso_cofre.service.dart';
import 'package:flutter_test/flutter_test.dart';

class _Relogio implements Relogio {
  DateTime agora = DateTime.utc(2026, 1, 1);

  @override
  DateTime agoraUtc() => agora;

  void avancar(Duration d) => agora = agora.add(d);
}

class _Biometria implements AutenticacaoBiometricaInterface {
  bool resposta = true;
  Completer<bool>? pendente;

  @override
  Future<bool> autenticar() => pendente?.future ?? Future.value(resposta);
}

void main() {
  late _Relogio relogio;
  late _Biometria biometria;
  late ServicoAcessoCofre servico;

  setUp(() {
    relogio = _Relogio();
    biometria = _Biometria();
    servico = ServicoAcessoCofre(biometria: biometria, relogio: relogio);
  });

  tearDown(() => servico.fechar());

  test('começa bloqueado e desbloqueia com biometria', () async {
    expect(servico.estado, EstadoAcessoCofre.bloqueado);
    await servico.desbloquear();
    expect(servico.estado, EstadoAcessoCofre.desbloqueado);
  });

  test('biometria recusada mantém bloqueado e lança FalhaAutenticacao', () async {
    biometria.resposta = false;
    await expectLater(servico.desbloquear(), throwsA(isA<FalhaAutenticacao>()));
    expect(servico.estado, EstadoAcessoCofre.bloqueado);
  });

  test('bloqueado não concede nem executa', () {
    expect(servico.adquirirConcessao, throwsA(isA<FalhaCofreBloqueado>()));
    expect(() => servico.executar(() async => 1), throwsA(isA<FalhaCofreBloqueado>()));
  });

  test('bloqueia após 30s de inatividade (relógio injetado)', () async {
    await servico.desbloquear();
    relogio.avancar(const Duration(seconds: 29));
    expect(servico.estado, EstadoAcessoCofre.desbloqueado);
    relogio.avancar(const Duration(seconds: 1));
    expect(servico.estado, EstadoAcessoCofre.bloqueado);
  });

  test('atividade reinicia o prazo', () async {
    await servico.desbloquear();
    relogio.avancar(const Duration(seconds: 20));
    servico.registrarAtividade();
    relogio.avancar(const Duration(seconds: 20));
    expect(servico.estado, EstadoAcessoCofre.desbloqueado);
    relogio.avancar(const Duration(seconds: 10));
    expect(servico.estado, EstadoAcessoCofre.bloqueado);
  });

  test('o Timer bloqueia sozinho e emite no stream', () async {
    final curto = ServicoAcessoCofre(
      biometria: biometria,
      relogio: relogio,
      inatividadeMaxima: const Duration(milliseconds: 20),
    );
    addTearDown(curto.fechar);
    final estados = <EstadoAcessoCofre>[];
    curto.estados.listen(estados.add);
    await curto.desbloquear();
    relogio.avancar(const Duration(milliseconds: 20));
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(estados, [EstadoAcessoCofre.desbloqueado, EstadoAcessoCofre.bloqueado]);
  });

  test('segundo plano bloqueia e revoga concessões', () async {
    await servico.desbloquear();
    final concessao = servico.adquirirConcessao();
    expect(concessao.valida, isTrue);
    servico.aoIrParaSegundoPlano();
    expect(servico.estado, EstadoAcessoCofre.bloqueado);
    expect(concessao.valida, isFalse);
  });

  test('concessão antiga não volta a valer após novo desbloqueio', () async {
    await servico.desbloquear();
    final concessao = servico.adquirirConcessao();
    servico.bloquear();
    await servico.desbloquear();
    expect(concessao.valida, isFalse);
    expect(servico.adquirirConcessao().valida, isTrue);
  });

  test('operação em andamento é invalidada se o cofre bloqueia durante o await', () async {
    await servico.desbloquear();
    final liberar = Completer<String>();
    final futuro = servico.executar(() => liberar.future);
    final esperado = expectLater(futuro, throwsA(isA<FalhaCofreBloqueado>()));
    servico.aoIrParaSegundoPlano();
    liberar.complete('resultado');
    await esperado;
  });

  test('erro da operação após o bloqueio também vira FalhaCofreBloqueado', () async {
    await servico.desbloquear();
    final liberar = Completer<void>();
    final futuro = servico.executar(() => liberar.future);
    final esperado = expectLater(futuro, throwsA(isA<FalhaCofreBloqueado>()));
    servico.bloquear();
    liberar.completeError(StateError('x'));
    await esperado;
  });

  test('operação concluída com o cofre aberto devolve o resultado', () async {
    await servico.desbloquear();
    expect(await servico.executar(() async => 42), 42);
  });

  test('bloquear durante a biometria impede o desbloqueio', () async {
    biometria.pendente = Completer<bool>();
    final futuro = servico.desbloquear();
    final esperado = expectLater(futuro, throwsA(isA<FalhaCofreBloqueado>()));
    servico.bloquear();
    biometria.pendente!.complete(true);
    await esperado;
    expect(servico.estado, EstadoAcessoCofre.bloqueado);
  });

  test('atividade com o cofre bloqueado não desbloqueia', () {
    servico.registrarAtividade();
    expect(servico.estado, EstadoAcessoCofre.bloqueado);
  });

  test('relógio de parede que volta >30s não impede o bloqueio por inatividade', () async {
    final curto = ServicoAcessoCofre(
      biometria: biometria,
      relogio: relogio,
      inatividadeMaxima: const Duration(milliseconds: 20),
    );
    addTearDown(curto.fechar);
    await curto.desbloquear();
    relogio.avancar(const Duration(seconds: -60));
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(curto.estado, EstadoAcessoCofre.bloqueado);
  });

  test('diferença negativa de relógio bloqueia na checagem', () async {
    await servico.desbloquear();
    relogio.avancar(const Duration(seconds: -5));
    expect(servico.estado, EstadoAcessoCofre.bloqueado);
  });

  test('desbloquear com o cofre aberto não pede biometria nem invalida concessões', () async {
    await servico.desbloquear();
    final c = servico.adquirirConcessao();
    biometria.resposta = false;
    await servico.desbloquear();
    expect(c.valida, isTrue);
  });

  test('desbloquear concorrentes compartilham a mesma autenticação', () async {
    biometria.pendente = Completer<bool>();
    final a = servico.desbloquear();
    final b = servico.desbloquear();
    expect(identical(a, b), isTrue);
    biometria.pendente!.complete(true);
    await Future.wait([a, b]);
    expect(servico.estado, EstadoAcessoCofre.desbloqueado);
  });

  test('bloquear já bloqueado não invalida nada e executar descarta o resultado recusado', () async {
    servico.bloquear();
    await servico.desbloquear();
    final descartados = <int>[];
    final f = servico.executar<int>(() async {
      servico.bloquear();
      return 7;
    }, descartar: descartados.add);
    await expectLater(f, throwsA(isA<FalhaCofreBloqueado>()));
    expect(descartados, [7]);
  });
}
