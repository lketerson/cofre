import 'dart:async';
import 'dart:typed_data';

import 'package:cofre/core/biometrics/autenticacao_biometrica.interface.dart';
import 'package:cofre/core/errors/app.exception.dart';
import 'package:cofre/core/errors/app.failure.dart';
import 'package:cofre/core/protocol/relogio.util.dart';
import 'package:cofre/core/storage/chave_banco.service.dart';
import 'package:cofre/core/storage/seguro.storage.interface.dart';
import 'package:cofre/core/storage/sqlite3.adapter.dart';
import 'package:cofre/features/cofre/domain/enums/estado_acesso_cofre.enum.dart';
import 'package:cofre/features/cofre/domain/services/acesso_cofre.service.dart';
import 'package:cofre/features/cofre/domain/services/sessao_cofre.service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../credenciais/apoio.fake.dart';

class _Relogio implements Relogio {
  @override
  DateTime agoraUtc() => DateTime.utc(2026, 1, 1);
}

class _Biometria implements AutenticacaoBiometricaInterface {
  bool resposta = true;
  int chamadas = 0;
  @override
  Future<bool> autenticar() async {
    chamadas++;
    return resposta;
  }
}

class _Armazenamento implements ArmazenamentoSeguroInterface {
  bool recusar = false;
  final mapa = <String, Uint8List>{};
  int leituras = 0;
  Completer<void>? portao;
  @override
  Future<Uint8List?> ler(String chave) async {
    leituras++;
    await Future<void>.delayed(Duration.zero);
    await portao?.future;
    if (recusar) throw const ExcecaoArmazenamento(causaSegura: 'keystore recusou');
    return mapa[chave] == null ? null : Uint8List.fromList(mapa[chave]!);
  }

  @override
  Future<void> gravar(String chave, Uint8List valor) async => mapa[chave] = Uint8List.fromList(valor);
  @override
  Future<void> excluir(String chave) async => mapa.remove(chave);
  @override
  Future<bool> contem(String chave) async => mapa.containsKey(chave);
}

void main() {
  late _Biometria biometria;
  late _Armazenamento armazenamento;
  late BancoLocalSqlite banco;
  late ServicoAcessoCofre acesso;
  late SessaoCofre sessao;

  setUp(() {
    biometria = _Biometria();
    armazenamento = _Armazenamento();
    banco = BancoLocalSqlite.memoria();
    acesso = ServicoAcessoCofre(biometria: biometria, relogio: _Relogio());
    sessao = SessaoCofre(
      acesso: acesso,
      banco: banco,
      chave: ServicoChaveBanco(armazenamento: armazenamento, fonte: FonteFalsa()),
    );
  });

  tearDown(() async {
    await sessao.liberar();
    await acesso.fechar();
  });

  test('desbloquear abre o banco; bloquear fecha', () async {
    await sessao.desbloquear();
    expect(banco.aberto, isTrue);
    expect(acesso.estado, EstadoAcessoCofre.desbloqueado);
    acesso.bloquear();
    await Future<void>.delayed(Duration.zero);
    expect(banco.aberto, isFalse);
  });

  test('biometria recusada: FalhaAutenticacao e banco fechado', () async {
    biometria.resposta = false;
    await expectLater(sessao.desbloquear(), throwsA(isA<FalhaAutenticacao>()));
    expect(banco.aberto, isFalse);
    expect(armazenamento.mapa, isEmpty);
  });

  test('Keystore recusa a chave: cofre volta a bloqueado com FalhaCofreBloqueado', () async {
    armazenamento.recusar = true;
    await expectLater(sessao.desbloquear(), throwsA(isA<FalhaCofreBloqueado>()));
    expect(acesso.estado, EstadoAcessoCofre.bloqueado);
    expect(banco.aberto, isFalse);
  });

  test('primeira execução: local_auth uma vez e a chave é criada', () async {
    await sessao.desbloquear();
    expect(biometria.chamadas, 1);
    expect(armazenamento.mapa, hasLength(1));
  });

  test('chave existente: a leitura do Keystore é a única biometria, a cada desbloqueio', () async {
    await sessao.desbloquear();
    biometria.chamadas = 0;
    armazenamento.leituras = 0;
    for (var i = 0; i < 2; i++) {
      acesso.bloquear();
      await Future<void>.delayed(Duration.zero);
      await sessao.desbloquear();
      expect(banco.aberto, isTrue);
    }
    expect(biometria.chamadas, 0);
    expect(armazenamento.leituras, 2);
  });

  test('chave existente e Keystore recusa (cancelou): bloqueado', () async {
    await sessao.desbloquear();
    acesso.bloquear();
    await Future<void>.delayed(Duration.zero);
    armazenamento.recusar = true;
    await expectLater(sessao.desbloquear(), throwsA(isA<FalhaCofreBloqueado>()));
    expect(acesso.estado, EstadoAcessoCofre.bloqueado);
    expect(banco.aberto, isFalse);
    expect(armazenamento.mapa, hasLength(1));
  });

  test('chamadas concorrentes: uma leitura só', () async {
    await sessao.desbloquear();
    acesso.bloquear();
    await Future<void>.delayed(Duration.zero);
    armazenamento.leituras = 0;
    await Future.wait([sessao.desbloquear(), sessao.desbloquear()]);
    expect(armazenamento.leituras, 1);
    expect(banco.aberto, isTrue);
  });

  test('bloqueou durante o prompt: continua bloqueado e banco fechado', () async {
    await sessao.desbloquear();
    acesso.bloquear();
    await Future<void>.delayed(Duration.zero);
    armazenamento.leituras = 0;
    armazenamento.portao = Completer<void>();
    final pedido = sessao.desbloquear();
    while (armazenamento.leituras == 0) {
      await Future<void>.delayed(Duration.zero);
    }
    acesso.bloquear();
    armazenamento.portao!.complete();
    await expectLater(pedido, throwsA(isA<FalhaCofreBloqueado>()));
    expect(acesso.estado, EstadoAcessoCofre.bloqueado);
    expect(banco.aberto, isFalse);
  });
}
