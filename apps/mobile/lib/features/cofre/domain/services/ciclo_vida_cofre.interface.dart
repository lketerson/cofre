/// O que o ciclo de vida da UI precisa do cofre; evita acoplar a fiação ao serviço concreto.
abstract interface class CicloVidaCofreInterface {
  /// O app saiu de primeiro plano.
  void aoIrParaSegundoPlano();

  /// Houve interação do usuário.
  void registrarAtividade();
}
