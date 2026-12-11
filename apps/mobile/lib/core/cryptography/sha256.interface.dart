import 'dart:typed_data';

/// SHA-256 do fio de pareamento e login (ADR-028). Só o adapter conhece o fornecedor.
abstract interface class Sha256Interface {
  Uint8List sha256(Uint8List dados);
}
