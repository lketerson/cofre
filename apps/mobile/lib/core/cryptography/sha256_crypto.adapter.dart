import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;

import 'sha256.interface.dart';

/// Único ponto que importa `package:crypto` (SHA-256, ADR-028).
final class Sha256Crypto implements Sha256Interface {
  const Sha256Crypto();

  @override
  Uint8List sha256(Uint8List dados) => Uint8List.fromList(crypto.sha256.convert(dados).bytes);
}
