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
  Widget construirPrevisao() => _Previsao(_controlador);

  @override
  Future<void> liberar() => _controlador.dispose();
}

/// Prévia que (re)liga a câmera depois de montar (#44). Ao montar, o MobileScanner em debug força a parada
/// nativa sem avisar o controlador, e o sistema pode soltar a câmera enquanto a prévia está fora (biometria);
/// nos dois casos `start()` acharia que já está ligada. Só daqui dá para ligar depois dessa parada.
final class _Previsao extends StatefulWidget {
  const _Previsao(this.controlador);

  final MobileScannerController controlador;

  @override
  State<_Previsao> createState() => _PrevisaoState();
}

final class _PrevisaoState extends State<_Previsao> {
  @override
  void initState() {
    super.initState();
    // depois do quadro: a parada forçada do MobileScanner já foi enviada e vem antes desta religação
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final c = widget.controlador;
      try {
        if (c.value.isRunning) await c.stop();
        await c.start();
      } on Object {
        // já ligando por outro caminho, ou falha que o errorBuilder mostra
      }
    });
  }

  @override
  Widget build(BuildContext context) => MobileScanner(
    controller: widget.controlador,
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
          style: context.textos.bodyMedium,
        ),
      ),
    ),
  );
}
