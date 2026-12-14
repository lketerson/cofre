import 'dart:typed_data';

/// `pairing_request` lido do QR da extensão (ADR-028). O token de escrita nunca aparece em [toString].
final class PedidoPareamento {
  const PedidoPareamento({
    required this.idSessao,
    required this.idRelay,
    required this.chavePublicaExtensao,
    required this.chaveIdentidadeExtensao,
    required this.tokenEscrita,
    required this.expiraEmMs,
  });

  final String idSessao;
  final String idRelay;
  final String chavePublicaExtensao;
  final String chaveIdentidadeExtensao;
  final String tokenEscrita;
  final int expiraEmMs;

  @override
  String toString() => 'PedidoPareamento(<redigido>)';
}

/// `login_request` assinado, já verificado contra a identidade do pareamento, ou `login_avulso_request`
/// (ADR-030, sem assinatura): neste caso [idDispositivo] é `null` e nada autentica o computador.
final class PedidoLogin {
  const PedidoLogin({
    required this.idSessao,
    required this.idRelay,
    required this.chavePublicaExtensao,
    required this.tokenEscrita,
    required this.origem,
    required this.camposPedidos,
    required this.expiraEmMs,
    required this.idDispositivo,
  });

  final String idSessao;
  final String idRelay;
  final String chavePublicaExtensao;
  final String tokenEscrita;
  final String origem;
  final List<String> camposPedidos;
  final int expiraEmMs;
  final String? idDispositivo;

  bool get avulso => idDispositivo == null;

  @override
  String toString() => 'PedidoLogin(<redigido>)';
}

/// `add_request` assinado (ADR-032): a extensão pede para cadastrar uma credencial nova para [origem].
final class PedidoAdicionar {
  const PedidoAdicionar({
    required this.idSessao,
    required this.idRelay,
    required this.chavePublicaExtensao,
    required this.tokenEscrita,
    required this.origem,
    required this.expiraEmMs,
    required this.idDispositivo,
  });

  final String idSessao;
  final String idRelay;
  final String chavePublicaExtensao;
  final String tokenEscrita;
  final String origem;
  final int expiraEmMs;
  final String idDispositivo;

  @override
  String toString() => 'PedidoAdicionar(<redigido>)';
}

/// Pedido lido + os bytes exatos do QR + SHA-256 deles (`requestHash` nunca vem de reserialização).
final class PedidoLido<T> {
  const PedidoLido({required this.pedido, required this.bytes, required this.hash});

  final T pedido;
  final Uint8List bytes;
  final Uint8List hash;
}
