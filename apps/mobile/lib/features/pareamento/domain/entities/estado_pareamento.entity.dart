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
  const AguardandoConfirmacaoLogin({required this.origem, required this.camposPedidos, this.avulso = false});
  final String origem;
  final List<String> camposPedidos;

  /// Login avulso (ADR-030): computador não pareado, a tela de confirmação é reforçada.
  final bool avulso;
}

final class LoginRespondido extends EstadoLogin {
  const LoginRespondido();
}

enum MotivoLoginEncerrado { recusado, biometriaNegada, expirado, relayRecusou }

final class LoginEncerrado extends EstadoLogin {
  const LoginEncerrado(this.motivo);
  final MotivoLoginEncerrado motivo;
}

/// Adicionar site (ADR-032). Só a origem (pública) entra em estado; nome, usuário e senha nunca.
sealed class EstadoAdicionar {
  const EstadoAdicionar();
}

final class AdicionarOcioso extends EstadoAdicionar {
  const AdicionarOcioso();
}

final class AguardandoConfirmacaoAdicionar extends EstadoAdicionar {
  const AguardandoConfirmacaoAdicionar({required this.origem});
  final String origem;
}

/// A credencial foi gravada no celular; [computadorAvisado] diz se o relay aceitou a resposta.
final class AdicionarSalvo extends EstadoAdicionar {
  const AdicionarSalvo({required this.computadorAvisado});
  final bool computadorAvisado;
}

enum MotivoAdicionarEncerrado { cancelado, biometriaNegada, expirado }

final class AdicionarEncerrado extends EstadoAdicionar {
  const AdicionarEncerrado(this.motivo);
  final MotivoAdicionarEncerrado motivo;
}
