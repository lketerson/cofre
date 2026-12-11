import 'dart:typed_data';

/// Verificação de assinatura Ed25519 (ADR-028). O app só verifica; a chave de assinatura é da extensão.
abstract interface class AssinaturaEd25519Interface {
  /// `false` para assinatura inválida, chave ou assinatura de tamanho errado; nunca lança por conteúdo.
  bool verificar({required Uint8List chavePublica, required Uint8List mensagem, required Uint8List assinatura});
}
