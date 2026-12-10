/// Falha de domínio; a UI traduz o código.
sealed class FalhaApp implements Exception {
  const FalhaApp(this.codigo);
  final String codigo;

  @override
  String toString() => 'FalhaApp($codigo)';
}

final class FalhaConexao extends FalhaApp {
  const FalhaConexao() : super('conexao');
}

final class FalhaCofreBloqueado extends FalhaApp {
  const FalhaCofreBloqueado() : super('cofre_bloqueado');
}

final class FalhaOrigemInvalida extends FalhaApp {
  const FalhaOrigemInvalida() : super('origem_invalida');
}

final class FalhaSessaoExpirada extends FalhaApp {
  const FalhaSessaoExpirada() : super('sessao_expirada');
}

final class FalhaAutenticacao extends FalhaApp {
  const FalhaAutenticacao() : super('autenticacao');
}

final class FalhaTransferencia extends FalhaApp {
  const FalhaTransferencia() : super('transferencia');
}

final class FalhaDesconhecida extends FalhaApp {
  const FalhaDesconhecida() : super('desconhecida');
}
