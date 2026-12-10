import 'dart:typed_data';

import 'valor_secreto.util.dart';

/// Par de chaves HPKE (X25519). A chave privada nunca aparece em toString nem em igualdade.
final class ParChavesHpke {
  ParChavesHpke({required this.chavePublica, required this.chavePrivada});

  final Uint8List chavePublica;
  final ValorSecreto chavePrivada;

  @override
  String toString() => 'ParChavesHpke(<redigido>)';
}

/// Resultado de [ServicoCriptografiaInterface.selar]: chave encapsulada + texto cifrado (com tag).
final class EnvelopeSelado {
  const EnvelopeSelado({required this.chaveEncapsulada, required this.textoCifrado});

  final Uint8List chaveEncapsulada;
  final Uint8List textoCifrado;
}

/// HPKE RFC 9180, modo base, DHKEM(X25519, HKDF-SHA256), HKDF-SHA256, AES-256-GCM (single-shot).
/// AAD sempre vazio: o contexto do protocolo vai inteiro no [info].
/// Falhas lançam [ExcecaoCriptografia] sem detalhes sensíveis.
abstract interface class ServicoCriptografiaInterface {
  Future<ParChavesHpke> gerarParChaves();

  Future<EnvelopeSelado> selar({
    required Uint8List chavePublicaDestinatario,
    required Uint8List info,
    required Uint8List textoClaro,
  });

  Future<Uint8List> abrir({
    required ParChavesHpke destinatario,
    required Uint8List chaveEncapsulada,
    required Uint8List info,
    required Uint8List textoCifrado,
  });
}
