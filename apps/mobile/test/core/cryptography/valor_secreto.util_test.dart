import 'dart:typed_data';

import 'package:cofre/core/cryptography/fonte_aleatoria.util.dart';
import 'package:cofre/core/cryptography/valor_secreto.util.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ValorSecreto nunca expõe os bytes no toString', () {
    final segredo = ValorSecreto(Uint8List.fromList([1, 2, 3]));
    expect(segredo.toString(), isNot(contains('1')));
    expect(segredo.usar((b) => b.toList()), [1, 2, 3]);
  });

  test('ValorSecreto copia a entrada e descarta a própria cópia', () {
    final original = Uint8List.fromList([9, 9]);
    final segredo = ValorSecreto(original)..descartar();
    expect(original, [9, 9]);
    expect(segredo.usar((b) => b.toList()), [0, 0]);
  });

  test('FonteAleatoriaSegura entrega a quantidade pedida', () {
    final fonte = FonteAleatoriaSegura();
    expect(fonte.bytes(32), hasLength(32));
    expect(fonte.bytes(32), isNot(fonte.bytes(32)));
  });

  test('usar entrega uma cópia: mexer nela não altera o valor e ela é zerada ao final', () {
    final segredo = ValorSecreto(Uint8List.fromList([1, 2, 3]));
    late Uint8List guardada;
    segredo.usar((b) {
      guardada = b;
      b[0] = 9;
    });
    expect(guardada, [0, 0, 0]);
    expect(segredo.usar((b) => b.toList()), [1, 2, 3]);
  });

  test('usar com ação assíncrona só zera a cópia depois de concluir', () async {
    final segredo = ValorSecreto(Uint8List.fromList([4, 5]));
    final lido = await segredo.usar((b) async {
      await Future<void>.delayed(Duration.zero);
      return b.toList();
    });
    expect(lido, [4, 5]);
  });
}
