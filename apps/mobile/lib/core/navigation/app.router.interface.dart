/// Rotas tipadas do app; nunca carregam segredo.
sealed class RotaApp {
  const RotaApp();
}

final class RotaInicio extends RotaApp {
  const RotaInicio();
}

abstract interface class RoteadorAppInterface {
  void irPara(RotaApp rota);
  Future<T?> empilhar<T>(RotaApp rota);
  void voltar<T>([T? resultado]);
  bool podeVoltar();
}
