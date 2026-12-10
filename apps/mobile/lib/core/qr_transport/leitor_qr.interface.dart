import 'package:flutter/widgets.dart';

/// Leitor de QR (câmera) atrás de contrato. Cada leitura é o texto cru de um QR.
abstract interface class LeitorQrInterface {
  Stream<String> get leituras;
  Future<void> iniciar();
  Future<void> parar();
  Widget construirPrevisao();
  Future<void> liberar();
}
