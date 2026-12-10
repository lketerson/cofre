import 'dart:typed_data';

/// Banco local cifrado (ADR-024) atrás de contrato: nenhum tipo do fornecedor atravessa esta interface.
/// Falhas esperadas lançam [ExcecaoArmazenamento] sem SQL, parâmetros ou chave na mensagem.
abstract interface class BancoLocalInterface {
  bool get aberto;

  /// Abre com a [chave] de 32 bytes. Falha fechado: chave errada, arquivo que não é do cofre ou
  /// ausência de SQLCipher (`cipher_version` vazio) lançam e deixam o banco fechado.
  /// A chave não é guardada; quem chamou deve zerá-la depois.
  Future<void> abrir(Uint8List chave);

  Future<void> executar(String sql, [List<Object?> parametros = const []]);

  Future<List<Map<String, Object?>>> consultar(String sql, [List<Object?> parametros = const []]);

  /// Roda [acao] numa transação serializada: confirma se terminar, desfaz se lançar.
  Future<T> transacao<T>(Future<T> Function() acao);

  /// Fecha e libera o arquivo; idempotente.
  Future<void> fechar();
}
