import 'dart:convert';
import 'dart:typed_data';

import '../../../../core/cryptography/hash.interface.dart';

/// Derivações do handshake (ADR-027): `requestHash`, código de 6 dígitos e `info` do HPKE.
abstract final class ContextoHandshake {
  static const rotuloCodigo = 'cofre/migracao/v1/codigo';
  static const rotuloInfo = 'cofre/migracao/v1';

  /// BLAKE2b-256 dos bytes do QR do pedido, exatamente como lidos.
  static Uint8List hashPedido(HashInterface hash, Uint8List bytesPedido) => hash.blake2b256(bytesPedido);

  /// 6 dígitos: u32 big-endian dos 4 primeiros bytes de BLAKE2b-256(rótulo ‖ requestHash ‖ nonceEmissor), mod 10^6.
  static String codigo(HashInterface hash, Uint8List hashDoPedido, Uint8List nonceEmissor) {
    final d = hash.blake2b256(_unir([utf8.encode(rotuloCodigo), hashDoPedido, nonceEmissor]));
    final n = (d[0] << 24 | d[1] << 16 | d[2] << 8 | d[3]) % 1000000;
    return n.toString().padLeft(6, '0');
  }

  /// `info` do HPKE: rótulo ‖ requestHash ‖ nonceEmissor ‖ transferId. AAD fica sempre vazio (ADR-022).
  static Uint8List info(Uint8List hashDoPedido, Uint8List nonceEmissor, Uint8List idTransferencia) =>
      _unir([utf8.encode(rotuloInfo), hashDoPedido, nonceEmissor, idTransferencia]);

  static Uint8List _unir(List<List<int>> partes) => Uint8List.fromList([for (final p in partes) ...p]);
}
