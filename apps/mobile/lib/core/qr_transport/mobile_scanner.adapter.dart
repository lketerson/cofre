import 'package:flutter/widgets.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../design_system/cofre.theme.dart';
import 'leitor_qr.interface.dart';

/// Adapter do mobile_scanner. Único arquivo que importa o pacote.
final class MobileScannerAdapter implements LeitorQrInterface {
  MobileScannerAdapter({MobileScannerController? controlador})
    : _controlador = controlador ?? MobileScannerController(autoStart: false, formats: const [BarcodeFormat.qrCode]);

  final MobileScannerController _controlador;

  @override
  Stream<String> get leituras => _controlador.barcodes
      .expand((captura) => captura.barcodes)
      .map((b) => b.rawValue)
      .where((v) => v != null)
      .cast<String>();

  @override
  Future<void> iniciar() => _controlador.start();

  @override
  Future<void> parar() => _controlador.stop();

  @override
  Widget construirPrevisao() => MobileScanner(
    controller: _controlador,
    // a mensagem padrão do pacote é em inglês e cita o código de erro (#44)
    errorBuilder: (context, erro) => Center(
      child: Padding(
        padding: EdgeInsets.all(context.medidas.margem),
        child: Text(
          erro.errorCode == MobileScannerErrorCode.permissionDenied
              ? 'Sem permissão para a câmera. Libere nas configurações do aparelho.'
              : 'Câmera indisponível.',
          key: const Key('texto-camera-indisponivel'),
          textAlign: TextAlign.center,
        ),
      ),
    ),
  );

  @override
  Future<void> liberar() => _controlador.dispose();
}
