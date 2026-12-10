import 'package:cofre/core/errors/app.exception.dart';
import 'package:cofre/core/storage/flutter_secure_storage.adapter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Falso extends Mock implements FlutterSecureStorage {}

void main() {
  late _Falso falso;
  late ArmazenamentoSeguroFlutter adaptador;

  setUp(() {
    falso = _Falso();
    adaptador = ArmazenamentoSeguroFlutter(armazenamento: falso);
  });

  test('grava como base64url e lê de volta os mesmos bytes', () async {
    String? guardado;
    when(
      () => falso.write(
        key: 'k',
        value: any(named: 'value'),
      ),
    ).thenAnswer((i) async {
      guardado = i.namedArguments[#value] as String;
    });
    when(() => falso.read(key: 'k')).thenAnswer((_) async => guardado);

    await adaptador.gravar('k', Uint8List.fromList([0xfb, 0xff, 1, 2]));

    expect(guardado, '-_8BAg');
    expect(await adaptador.ler('k'), [0xfb, 0xff, 1, 2]);
  });

  test('ler chave ausente devolve null', () async {
    when(() => falso.read(key: 'x')).thenAnswer((_) async => null);
    expect(await adaptador.ler('x'), isNull);
  });

  test('excluir delega à chave', () async {
    when(() => falso.delete(key: 'k')).thenAnswer((_) async {});
    await adaptador.excluir('k');
    verify(() => falso.delete(key: 'k')).called(1);
  });

  test('falhas da plataforma e valor corrompido viram ExcecaoArmazenamento sem vazar a chave', () async {
    when(() => falso.read(key: 'segredo')).thenThrow(PlatformException(code: 'x', message: 'segredo'));
    when(
      () => falso.write(
        key: 'segredo',
        value: any(named: 'value'),
      ),
    ).thenThrow(PlatformException(code: 'x'));
    when(() => falso.delete(key: 'segredo')).thenThrow(PlatformException(code: 'x'));
    when(() => falso.read(key: 'ruim')).thenAnswer((_) async => '!!!');

    final falhas = [
      adaptador.ler('segredo'),
      adaptador.gravar('segredo', Uint8List(1)),
      adaptador.excluir('segredo'),
      adaptador.ler('ruim'),
    ];
    for (final f in falhas) {
      await expectLater(
        f,
        throwsA(isA<ExcecaoArmazenamento>().having((e) => e.toString(), 'toString', isNot(contains('segredo')))),
      );
    }
  });
}
