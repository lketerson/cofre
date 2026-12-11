import 'dart:async';

import 'package:cofre/core/qr_transport/leitor_qr.interface.dart';
import 'package:cofre/core/qr_transport/leitor_qr_dev.util.dart';
import 'package:cofre/features/cofre/presentation/controllers/leitor_qr.cubit.dart';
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
  test('leitura real e injetada chegam ao cubit só como contagem, sem o texto', () async {
    final real = _LeitorReal();
    final dev = LeitorQrDev(real);
    final cubit = LeitorQrCubit(dev);
    await cubit.iniciar();
    expect(real.iniciado, isTrue);

    real.controle.add('texto-ficticio-1');
    dev.injetar('  texto-ficticio-2  ');
    dev.injetar('   ');
    await Future<void>.delayed(Duration.zero);

    expect(cubit.state.leituras, 2);
    expect(cubit.state.toString(), isNot(contains('texto-ficticio')));
    expect(cubit.state.props, [2, false]);

    await cubit.close();
    expect(real.iniciado, isFalse);
    await dev.liberar();
    expect(real.liberado, isTrue);
  });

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

  test('falha da câmera vira cameraFalhou e a injeção continua funcionando', () async {
    final real = _LeitorReal()..falhar = true;
    final dev = LeitorQrDev(real);
    final cubit = LeitorQrCubit(dev);
    await cubit.iniciar();
    expect(cubit.state.cameraFalhou, isTrue);
    dev.injetar('x');
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.leituras, 1);
    await cubit.close();
    await dev.liberar();
  });
}
