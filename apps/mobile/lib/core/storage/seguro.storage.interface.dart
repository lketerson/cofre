import 'dart:typed_data';

/// Keystore/Keychain atrás de contrato; lança [ExcecaoArmazenamento] em falha esperada.
abstract interface class ArmazenamentoSeguroInterface {
  Future<Uint8List?> ler(String chave);
  Future<void> gravar(String chave, Uint8List valor);
  Future<void> excluir(String chave);

  /// Sem biometria: só diz se a chave existe, sem ler o valor.
  Future<bool> contem(String chave);
}
