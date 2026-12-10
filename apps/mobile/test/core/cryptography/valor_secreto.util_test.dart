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
}
