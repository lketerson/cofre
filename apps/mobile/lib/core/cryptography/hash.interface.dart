import 'dart:typed_data';

/// Hash do protocolo (ADR-027): BLAKE2b com saída de 256 bits. Só o adapter conhece o fornecedor.
abstract interface class HashInterface {
  Uint8List blake2b256(Uint8List dados);
}
