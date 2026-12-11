import 'dart:typed_data';

/// QR estático do receptor (ADR-027, passo 1). Só dados públicos.
final class PedidoTransferencia {
  const PedidoTransferencia({
    required this.idTransferencia,
    required this.chavePublicaReceptor,
    required this.formatosSuportados,
    required this.expiraEmMs,
  });

  final Uint8List idTransferencia;
  final Uint8List chavePublicaReceptor;
  final List<String> formatosSuportados;

  /// Milissegundos Unix (UTC).
  final int expiraEmMs;
}

/// QR estático do emissor (ADR-027, passo 2). O nonce é público: sozinho não abre nada.
final class RespostaTransferencia {
  const RespostaTransferencia({required this.idTransferencia, required this.nonceEmissor});

  final Uint8List idTransferencia;
  final Uint8List nonceEmissor;
}
