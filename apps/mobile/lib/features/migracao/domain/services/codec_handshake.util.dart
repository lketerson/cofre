import 'dart:convert';
import 'dart:typed_data';

import '../../../../core/errors/app.exception.dart';
import '../../../../core/protocol/base64_url.util.dart';
import '../entities/mensagens_handshake.entity.dart';

/// JSON canônico do handshake (ADR-027): ordem fixa de chaves, sem espaços, binários em base64url sem padding.
/// A leitura é estrita: versão e tipo conhecidos, campos exatos, tamanhos exatos e forma canônica
/// (o que não é reproduzível byte a byte é recusado). `requestHash` e `info` usam os bytes do QR como lidos.
abstract final class CodecHandshake {
  static const versao = 1;
  static const tipoPedido = 'vault_transfer_request';
  static const tipoResposta = 'vault_transfer_nonce';
  static const formatoQuadros = 'CQ1';
  static const tamanhoIdTransferencia = 16;
  static const tamanhoChavePublica = 32;
  static const tamanhoNonce = 32;
  static const tamanhoMaximoMensagem = 1024;

  static String hex(List<int> b) => b.map((e) => e.toRadixString(16).padLeft(2, '0')).join();

  static Uint8List codificarPedido(PedidoTransferencia p) => Uint8List.fromList(
    utf8.encode(
      '{"version":$versao,"type":"$tipoPedido",'
      '"transferId":${jsonEncode(CodecBase64Url.codificar(p.idTransferencia))},'
      '"receiverPublicKey":${jsonEncode(CodecBase64Url.codificar(p.chavePublicaReceptor))},'
      '"supportedFormats":${jsonEncode(p.formatosSuportados)},'
      '"expiresAt":${p.expiraEmMs}}',
    ),
  );

  static Uint8List codificarResposta(RespostaTransferencia r) => Uint8List.fromList(
    utf8.encode(
      '{"version":$versao,"type":"$tipoResposta",'
      '"transferId":${jsonEncode(CodecBase64Url.codificar(r.idTransferencia))},'
      '"nonceEmissor":${jsonEncode(CodecBase64Url.codificar(r.nonceEmissor))}}',
    ),
  );

  static PedidoTransferencia lerPedido(Uint8List bytes) {
    final j = _objeto(bytes, tipoPedido, const [
      'version',
      'type',
      'transferId',
      'receiverPublicKey',
      'supportedFormats',
      'expiresAt',
    ]);
    final formatos = j['supportedFormats'];
    final expira = j['expiresAt'];
    if (formatos is! List || formatos.isEmpty || formatos.length > 4 || formatos.any((f) => f is! String)) {
      throw const ExcecaoProtocolo(causaSegura: 'formatos');
    }
    if (expira is! int) throw const ExcecaoProtocolo(causaSegura: 'expiracao');
    final pedido = PedidoTransferencia(
      idTransferencia: _binario(j['transferId'], tamanhoIdTransferencia),
      chavePublicaReceptor: _binario(j['receiverPublicKey'], tamanhoChavePublica),
      formatosSuportados: formatos.cast<String>(),
      expiraEmMs: expira,
    );
    if (!pedido.formatosSuportados.contains(formatoQuadros)) {
      throw const ExcecaoProtocolo(causaSegura: 'formato_nao_suportado');
    }
    return _canonico(bytes, codificarPedido(pedido), pedido);
  }

  static RespostaTransferencia lerResposta(Uint8List bytes) {
    final j = _objeto(bytes, tipoResposta, const ['version', 'type', 'transferId', 'nonceEmissor']);
    final resposta = RespostaTransferencia(
      idTransferencia: _binario(j['transferId'], tamanhoIdTransferencia),
      nonceEmissor: _binario(j['nonceEmissor'], tamanhoNonce),
    );
    return _canonico(bytes, codificarResposta(resposta), resposta);
  }

  static Map<String, Object?> _objeto(Uint8List bytes, String tipo, List<String> chaves) {
    if (bytes.isEmpty || bytes.length > tamanhoMaximoMensagem) throw const ExcecaoProtocolo(causaSegura: 'tamanho');
    final Object? j;
    try {
      j = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw const ExcecaoDecodificacao();
    }
    if (j is! Map<String, Object?>) throw const ExcecaoProtocolo(causaSegura: 'formato');
    if (j['version'] != versao) throw const ExcecaoProtocolo(causaSegura: 'versao');
    if (j['type'] != tipo) throw const ExcecaoProtocolo(causaSegura: 'tipo');
    if (j.length != chaves.length || !chaves.every(j.containsKey)) throw const ExcecaoProtocolo(causaSegura: 'campos');
    return j;
  }

  static Uint8List _binario(Object? valor, int tamanho) {
    if (valor is! String) throw const ExcecaoProtocolo(causaSegura: 'campo_binario');
    final bytes = CodecBase64Url.decodificar(valor, tamanhoMaximo: tamanho);
    if (bytes.length != tamanho) throw const ExcecaoProtocolo(causaSegura: 'tamanho_campo');
    return bytes;
  }

  static T _canonico<T>(Uint8List lido, Uint8List esperado, T valor) {
    if (lido.length != esperado.length) throw const ExcecaoProtocolo(causaSegura: 'nao_canonico');
    for (var i = 0; i < lido.length; i++) {
      if (lido[i] != esperado[i]) throw const ExcecaoProtocolo(causaSegura: 'nao_canonico');
    }
    return valor;
  }
}
