import 'dart:math';
import 'dart:typed_data';

import 'package:cofre/core/errors/app.exception.dart';
import 'package:cofre/core/qr_transport/codificador_fragmentos.util.dart';
import 'package:cofre/core/qr_transport/montador_fragmentos.util.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _bytes(int n) => Uint8List.fromList(List.generate(n, (i) => (i * 31 + 7) & 0xFF));

void main() {
  const id = 'a1b2c3d4';

  test('ida e volta em ordem, incluindo vazio, 1 quadro e múltiplo exato', () {
    for (final n in [0, 1, 255, 256, 257, 1000]) {
      final quadros = CodificadorFragmentos.codificar(_bytes(n), idTransferencia: id);
      final m = MontadorFragmentos();
      quadros.forEach(m.adicionar);
      expect(m.completo, isTrue, reason: '$n');
      expect(m.montar(), _bytes(n), reason: '$n');
    }
  });

  test('fora de ordem, repetidos e com perda recuperada na 2ª volta', () {
    final quadros = CodificadorFragmentos.codificar(_bytes(2000), idTransferencia: id, tamanhoCarga: 100);
    final m = MontadorFragmentos();
    final primeiraVolta = [...quadros]..removeWhere((q) => q.split('.')[2] == '3' || q.split('.')[2] == '11');
    primeiraVolta.shuffle(Random(1));
    for (final q in primeiraVolta) {
      m.adicionar(q);
    }
    expect(m.completo, isFalse);
    expect(m.adicionar(primeiraVolta.first), isFalse);
    expect(() => m.montar(), throwsA(isA<ExcecaoProtocolo>()));
    quadros.forEach(m.adicionar); // 2ª volta do QR animado
    expect(m.recebidos, 20);
    expect(m.montar(), _bytes(2000));
  });

  test('quadro corrompido (carga alterada) é recusado e não estraga o estado', () {
    final quadros = CodificadorFragmentos.codificar(_bytes(300), idTransferencia: id, tamanhoCarga: 100);
    final m = MontadorFragmentos()..adicionar(quadros[0]);
    final partes = quadros[1].split('.');
    partes[6] = partes[6].replaceFirst(partes[6][0], partes[6][0] == 'A' ? 'B' : 'A');
    expect(() => m.adicionar(partes.join('.')), throwsA(isA<ExcecaoProtocolo>()));
    expect(m.recebidos, 1);
    m
      ..adicionar(quadros[1])
      ..adicionar(quadros[2]);
    expect(m.montar(), _bytes(300));
  });

  test('mistura de transferências e metadados incoerentes são recusados', () {
    final a = CodificadorFragmentos.codificar(_bytes(300), idTransferencia: id, tamanhoCarga: 100);
    final b = CodificadorFragmentos.codificar(_bytes(300), idTransferencia: 'ffff0000', tamanhoCarga: 100);
    final c = CodificadorFragmentos.codificar(_bytes(400), idTransferencia: id, tamanhoCarga: 100);
    final m = MontadorFragmentos()..adicionar(a[0]);
    expect(() => m.adicionar(b[1]), throwsA(isA<ExcecaoProtocolo>()));
    expect(() => m.adicionar(c[1]), throwsA(isA<ExcecaoProtocolo>()));
  });

  test('lixo e limites: formato, índice fora, total absurdo, prefixo', () {
    final q = CodificadorFragmentos.codificar(_bytes(10), idTransferencia: id).single;
    for (final ruim in [
      '',
      'x',
      'CQ2.${q.substring(4)}',
      q.replaceFirst('.0.1.', '.1.1.'),
      q.replaceFirst('.0.1.', '.0.99999.'),
      '$q.x',
    ]) {
      expect(() => MontadorFragmentos().adicionar(ruim), throwsA(isA<ExcecaoProtocolo>()), reason: ruim);
    }
    expect(
      () => CodificadorFragmentos.codificar(_bytes(2000), idTransferencia: id, tamanhoCarga: 1),
      throwsA(isA<ExcecaoProtocolo>()),
    );
  });
}
