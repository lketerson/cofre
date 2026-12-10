import 'dart:typed_data';

import 'valor_secreto.util.dart';

/// Primitivas do backup (ADR-025): KDF Argon2id e AEAD XChaCha20-Poly1305. Só o adapter conhece o fornecedor.
abstract interface class CriptografiaBackupInterface {
  static const tamanhoChave = 32;
  static const tamanhoSalt = 16;
  static const tamanhoNonce = 24;
  static const tamanhoTag = 16;

  /// Argon2id (`memKiB` em KiB, `iteracoes` passes, paralelismo 1) -> chave de [tamanhoChave] bytes.
  /// Roda fora da thread da UI. A [senha] (UTF-8) é do chamador, que a zera depois.
  Future<ValorSecreto> derivarChave({
    required Uint8List senha,
    required Uint8List salt,
    required int memKiB,
    required int iteracoes,
  });

  /// Devolve `texto cifrado || tag`.
  Uint8List cifrar({
    required ValorSecreto chave,
    required Uint8List nonce,
    required Uint8List dadosAssociados,
    required Uint8List mensagem,
  });

  /// Lança [ExcecaoCriptografia] se a autenticação falhar (senha errada ou dado adulterado).
  Uint8List decifrar({
    required ValorSecreto chave,
    required Uint8List nonce,
    required Uint8List dadosAssociados,
    required Uint8List cifrado,
  });
}
