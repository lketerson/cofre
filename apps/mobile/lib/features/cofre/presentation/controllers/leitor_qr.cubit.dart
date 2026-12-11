import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/qr_transport/leitor_qr.interface.dart';

/// Só contagem: o texto de um QR (que carrega writerToken) nunca entra no estado.
final class EstadoLeitorQr extends Equatable {
  const EstadoLeitorQr({this.leituras = 0, this.cameraFalhou = false});

  final int leituras;
  final bool cameraFalhou;

  @override
  List<Object?> get props => [leituras, cameraFalhou];
}

class LeitorQrCubit extends Cubit<EstadoLeitorQr> {
  LeitorQrCubit(this._leitor) : super(const EstadoLeitorQr()) {
    // O texto lido só é contado; o pareamento (#37/#40) é quem vai consumi-lo.
    _assinatura = _leitor.leituras.listen(
      (_) => emit(EstadoLeitorQr(leituras: state.leituras + 1, cameraFalhou: state.cameraFalhou)),
    );
  }

  final LeitorQrInterface _leitor;
  late final StreamSubscription<String> _assinatura;

  Future<void> iniciar() async {
    try {
      await _leitor.iniciar();
    } on Object {
      if (!isClosed) emit(EstadoLeitorQr(leituras: state.leituras, cameraFalhou: true));
    }
  }

  @override
  Future<void> close() async {
    await _assinatura.cancel();
    try {
      await _leitor.parar();
    } on Object {
      // Câmera que nunca iniciou: nada a parar.
    }
    return super.close();
  }
}
