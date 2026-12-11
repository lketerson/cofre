/// Rotas tipadas do app; nunca carregam segredo.
sealed class RotaApp {
  const RotaApp();
}

final class RotaInicio extends RotaApp {
  const RotaInicio();
}

/// Rotas só do flavor dev (ADR-029): não existem no roteador de prod.
final class RotaDesbloqueio extends RotaApp {
  const RotaDesbloqueio();
}

final class RotaCofre extends RotaApp {
  const RotaCofre();
}

final class RotaLeitorQr extends RotaApp {
  const RotaLeitorQr();
}

final class RotaPareamento extends RotaApp {
  const RotaPareamento();
}

abstract interface class RoteadorAppInterface {
  void irPara(RotaApp rota);
  Future<T?> empilhar<T>(RotaApp rota);
  void voltar<T>([T? resultado]);
  bool podeVoltar();
}
