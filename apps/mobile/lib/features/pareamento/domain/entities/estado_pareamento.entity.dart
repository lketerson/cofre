/// Estados que a UI de pareamento observa. Nenhum carrega código, nonce, token ou chave.
sealed class EstadoPareamento {
  const EstadoPareamento();
}

final class PareamentoOcioso extends EstadoPareamento {
  const PareamentoOcioso();
}

final class AguardandoCodigoDigitado extends EstadoPareamento {
  const AguardandoCodigoDigitado(this.tentativasRestantes);
  final int tentativasRestantes;
}

final class PareamentoConcluido extends EstadoPareamento {
  const PareamentoConcluido();
}

enum MotivoDescarte { tentativasEsgotadas, expirado, relayRecusou, cancelado }

final class PareamentoDescartado extends EstadoPareamento {
  const PareamentoDescartado(this.motivo);
  final MotivoDescarte motivo;
}

/// Estados do login pelo celular. Os campos escolhidos só passam como argumento de `responder`.
sealed class EstadoLogin {
  const EstadoLogin();
}

final class LoginOcioso extends EstadoLogin {
  const LoginOcioso();
}

final class AguardandoConfirmacaoLogin extends EstadoLogin {
  const AguardandoConfirmacaoLogin({required this.origem, required this.camposPedidos});
  final String origem;
  final List<String> camposPedidos;
}

final class LoginRespondido extends EstadoLogin {
  const LoginRespondido();
}

enum MotivoLoginEncerrado { recusado, biometriaNegada, expirado, relayRecusou }

final class LoginEncerrado extends EstadoLogin {
  const LoginEncerrado(this.motivo);
  final MotivoLoginEncerrado motivo;
}
