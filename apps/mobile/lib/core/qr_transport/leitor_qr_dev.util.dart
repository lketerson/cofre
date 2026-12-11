import 'dart:async';

import 'package:flutter/widgets.dart';

import 'leitor_qr.interface.dart';

/// Só dev (ADR-029): o leitor real mais texto injetado à mão, no mesmo [LeitorQrInterface].
/// O texto injetado entra no mesmo fluxo de [leituras] que a câmera; nada é guardado nem logado aqui.
final class LeitorQrDev implements LeitorQrInterface {
  LeitorQrDev(this._real) {
    _assinatura = _real.leituras.listen(_saida.add, onError: _saida.addError);
  }

  final LeitorQrInterface _real;
  final _saida = StreamController<String>.broadcast();
  late final StreamSubscription<String> _assinatura;

  void injetar(String texto) {
    final limpo = texto.trim();
    if (limpo.isNotEmpty && !_saida.isClosed) _saida.add(limpo);
  }

  @override
  Stream<String> get leituras => _saida.stream;

  @override
  Future<void> iniciar() => _real.iniciar();

  @override
  Future<void> parar() => _real.parar();

  @override
  Widget construirPrevisao() => _real.construirPrevisao();

  @override
  Future<void> liberar() async {
    await _assinatura.cancel();
    await _saida.close();
    await _real.liberar();
  }
}
