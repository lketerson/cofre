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
  @override
  Future<bool> autenticar() async => resposta;
}

class _Armazenamento implements ArmazenamentoSeguroInterface {
  bool recusar = false;
  final mapa = <String, Uint8List>{};
  @override
  Future<Uint8List?> ler(String chave) async {
    if (recusar) throw const ExcecaoArmazenamento(causaSegura: 'keystore recusou');
    return mapa[chave] == null ? null : Uint8List.fromList(mapa[chave]!);
  }

  @override
  Future<void> gravar(String chave, Uint8List valor) async => mapa[chave] = Uint8List.fromList(valor);
  @override
  Future<void> excluir(String chave) async => mapa.remove(chave);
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
}
