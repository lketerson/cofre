/// Falha de domínio; a UI traduz o código.
sealed class FalhaApp implements Exception {
  const FalhaApp(this.codigo);
  final String codigo;
}

final class FalhaConexao extends FalhaApp {
  const FalhaConexao() : super('conexao');
}

final class FalhaDesconhecida extends FalhaApp {
  const FalhaDesconhecida() : super('desconhecida');
}
