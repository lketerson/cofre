/// Autenticação do usuário (biometria ou credencial do aparelho). O adaptador do fornecedor chega com a
/// chave do banco (ADR-024); até lá só esta interface existe.
abstract interface class AutenticacaoBiometricaInterface {
  /// `true` se o usuário foi autenticado; `false` se recusou ou cancelou. Falhas técnicas lançam [FalhaApp].
  Future<bool> autenticar();
}
