enum MetodoHttp { get, post }

class RequisicaoHttp {
  const RequisicaoHttp({
    required this.metodo,
    required this.caminho,
    this.corpo,
    this.tempoLimite = const Duration(seconds: 10),
  });

  final MetodoHttp metodo;

  /// Caminho relativo à URL base do relay; nunca leva token.
  final String caminho;
  final Object? corpo;
  final Duration tempoLimite;
}

class RespostaHttp<T> {
  const RespostaHttp({required this.dados, required this.codigoStatus});

  final T dados;
  final int codigoStatus;
}

abstract interface class ClienteHttpInterface {
  /// Lança [ExcecaoApp] em qualquer erro esperado (rede, destino, decodificação).
  Future<RespostaHttp<T>> requisitar<T>(RequisicaoHttp requisicao, {required T Function(Object?) decodificar});
}
