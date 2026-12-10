/// Erro de infraestrutura normalizado; nunca carrega payload ou stack sensível.
class ExcecaoApp implements Exception {
  const ExcecaoApp(this.codigo, {this.causaSegura});

  final String codigo;
  final String? causaSegura;

  @override
  String toString() => 'ExcecaoApp($codigo)';
}

class ExcecaoRede extends ExcecaoApp {
  const ExcecaoRede({super.causaSegura}) : super('rede');
}

class ExcecaoTempoLimite extends ExcecaoApp {
  const ExcecaoTempoLimite({super.causaSegura}) : super('tempo_limite');
}

class ExcecaoArmazenamento extends ExcecaoApp {
  const ExcecaoArmazenamento({super.causaSegura}) : super('armazenamento');
}

class ExcecaoCriptografia extends ExcecaoApp {
  const ExcecaoCriptografia({super.causaSegura}) : super('criptografia');
}

class ExcecaoProtocolo extends ExcecaoApp {
  const ExcecaoProtocolo({super.causaSegura}) : super('protocolo');
}

class ExcecaoDecodificacao extends ExcecaoApp {
  const ExcecaoDecodificacao({super.causaSegura}) : super('decodificacao');
}

class ExcecaoDestinoNaoPermitido extends ExcecaoApp {
  const ExcecaoDestinoNaoPermitido({super.causaSegura}) : super('destino_nao_permitido');
}
