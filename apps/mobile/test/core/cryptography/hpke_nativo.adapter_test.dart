import 'package:cofre/core/cryptography/hpke_nativo.adapter.dart';
import 'package:cofre/core/cryptography/servico_criptografia.interface.dart';
import 'package:cofre/core/cryptography/valor_secreto.util.dart';
import 'package:cofre/core/errors/app.exception.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// A criptografia em si é testada no nativo (JVM e XCTest); aqui só o contrato do canal.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const canal = MethodChannel('cofre/hpke');
  const servico = HpkeNativoAdapter();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  MethodCall? ultima;

  void responder(Object? Function(MethodCall) f) {
    messenger.setMockMethodCallHandler(canal, (c) async {
      ultima = c;
      return f(c);
    });
  }

  tearDown(() => messenger.setMockMethodCallHandler(canal, null));

  final u8 = Uint8List.fromList([1, 2, 3]);
  final par = ParChavesHpke(chavePublica: Uint8List.fromList([9]), chavePrivada: ValorSecreto(Uint8List.fromList([7])));

  test('selar envia chavePublica/info/textoClaro (sem aad) e lê enc/ct', () async {
    responder((_) => {'enc': u8, 'ct': u8});
    final env = await servico.selar(chavePublicaDestinatario: u8, info: u8, textoClaro: u8);
    expect(ultima!.method, 'selar');
    expect((ultima!.arguments as Map).keys, unorderedEquals(['chavePublica', 'info', 'textoClaro']));
    expect(env.chaveEncapsulada, u8);
    expect(env.textoCifrado, u8);
  });

  test('abrir envia as chaves e devolve o texto claro', () async {
    responder((_) => u8);
    final pt = await servico.abrir(destinatario: par, chaveEncapsulada: u8, info: u8, textoCifrado: u8);
    expect((ultima!.arguments as Map).keys, unorderedEquals(['chavePublica', 'chavePrivada', 'enc', 'info', 'ct']));
    expect(pt, u8);
  });

  test('gerarParChaves lê o par e o segredo não aparece no toString', () async {
    responder(
      (_) => {
        'chavePublica': Uint8List.fromList([5]),
        'chavePrivada': Uint8List.fromList([6]),
      },
    );
    final p = await servico.gerarParChaves();
    expect(p.chavePublica, [5]);
    expect(p.chavePrivada.usar(Uint8List.fromList), [6]);
    expect(p.toString(), isNot(contains('6')));
  });

  test('PlatformException e resposta malformada viram ExcecaoCriptografia', () async {
    responder((_) => throw PlatformException(code: 'hpke_falhou', message: 'segredo-ficticio'));
    await expectLater(
      servico.abrir(destinatario: par, chaveEncapsulada: u8, info: u8, textoCifrado: u8),
      throwsA(isA<ExcecaoCriptografia>()),
    );
    await expectLater(
      servico.selar(chavePublicaDestinatario: u8, info: u8, textoClaro: u8),
      throwsA(isA<ExcecaoCriptografia>()),
    );
    responder((_) => {'enc': 'nao-e-bytes'});
    await expectLater(
      servico.selar(chavePublicaDestinatario: u8, info: u8, textoClaro: u8),
      throwsA(isA<ExcecaoCriptografia>()),
    );
  });
}
