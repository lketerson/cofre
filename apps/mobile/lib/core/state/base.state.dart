import '../errors/app.failure.dart';

sealed class EstadoBase<T> {
  const EstadoBase();
}

final class EstadoInicial<T> extends EstadoBase<T> {
  const EstadoInicial();
}

final class EstadoCarregando<T> extends EstadoBase<T> {
  const EstadoCarregando();
}

final class EstadoSucesso<T> extends EstadoBase<T> {
  const EstadoSucesso(this.dados);
  final T dados;
}

final class EstadoErro<T> extends EstadoBase<T> {
  const EstadoErro(this.falha);
  final FalhaApp falha;
}
