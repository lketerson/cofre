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

final class FalhaCredencialInvalida extends FalhaApp {
  const FalhaCredencialInvalida() : super('credencial_invalida');
}

final class FalhaCredencialNaoEncontrada extends FalhaApp {
  const FalhaCredencialNaoEncontrada() : super('credencial_nao_encontrada');
}

final class FalhaDesconhecida extends FalhaApp {
  const FalhaDesconhecida() : super('desconhecida');
}

enum MotivoFalhaBackup {
  /// Senha curta demais para proteger um backup (só na exportação).
  senhaFraca,

  /// Arquivo malformado, truncado ou com conteúdo fora do esquema.
  arquivoInvalido,

  /// Versão, KDF ou AEAD desconhecidos (inclui versões antigas sem suporte).
  formatoNaoSuportado,

  /// Parâmetros do KDF fora dos limites de importação (defesa contra arquivo malicioso).
  parametrosInseguros,

  /// Senha errada ou arquivo adulterado: a AEAD não distingue os dois casos, e a UI também não deve.
  autenticacao,

  /// Há credenciais com o mesmo UUID e a política escolhida foi cancelar.
  conflito,

  /// Falha ao gravar (disco cheio etc.); a importação é desfeita por inteiro.
  armazenamento,
}

final class FalhaBackup extends FalhaApp {
  const FalhaBackup(this.motivo) : super('backup');
  final MotivoFalhaBackup motivo;
}
