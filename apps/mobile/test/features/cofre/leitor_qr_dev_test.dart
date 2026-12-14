import 'dart:async';

import 'package:cofre/core/qr_transport/leitor_qr.interface.dart';
import 'package:cofre/core/qr_transport/leitor_qr_dev.util.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _LeitorReal implements LeitorQrInterface {
  final controle = StreamController<String>.broadcast();
  bool iniciado = false;
  bool liberado = false;
  bool falhar = false;

  @override
  Stream<String> get leituras => controle.stream;
  @override
  Future<void> iniciar() async {
    if (falhar) throw StateError('sem câmera');
    iniciado = true;
  }

  @override
  Future<void> parar() async => iniciado = false;
  @override
  Widget construirPrevisao() => const SizedBox();
  @override
  Future<void> liberar() async => liberado = true;
}

void main() {
  test('injetar entrega o texto aparado ao consumidor da stream', () async {
    final dev = LeitorQrDev(_LeitorReal());
    final recebidos = <String>[];
    final sub = dev.leituras.listen(recebidos.add);
    dev.injetar('  abc  ');
    await Future<void>.delayed(Duration.zero);
    expect(recebidos, ['abc']);
    await sub.cancel();
    await dev.liberar();
  });
}
