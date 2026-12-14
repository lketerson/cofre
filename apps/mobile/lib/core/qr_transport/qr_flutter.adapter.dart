import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../design_system/cofre.theme.dart';

/// Exibe os quadros em loop como QR (adapter do qr_flutter; único arquivo que importa o pacote).
/// Os quadros já são texto; não passe segredo em claro.
class QrAnimado extends StatefulWidget {
  const QrAnimado({
    super.key,
    required this.quadros,
    this.intervalo = const Duration(milliseconds: 250),
    this.tamanho = 280,
  });

  final List<String> quadros;
  final Duration intervalo;
  final double tamanho;

  @override
  State<QrAnimado> createState() => _QrAnimadoState();
}

class _QrAnimadoState extends State<QrAnimado> {
  int _atual = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.quadros.length > 1) {
      _timer = Timer.periodic(widget.intervalo, (_) => setState(() => _atual = (_atual + 1) % widget.quadros.length));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final quadro = widget.quadros[_atual % widget.quadros.length];
    final cores = context.cores;
    return QrImageView(
      key: ValueKey(quadro),
      data: quadro,
      size: widget.tamanho,
      errorCorrectionLevel: QrErrorCorrectLevel.M,
      backgroundColor: cores.fundoQr,
      eyeStyle: QrEyeStyle(eyeShape: QrEyeShape.square, color: cores.frenteQr),
      dataModuleStyle: QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: cores.frenteQr),
      gapless: false,
    );
  }
}
