import 'dart:convert';
import 'dart:typed_data';

import '../../../../core/cryptography/assinatura.interface.dart';
import '../../../../core/cryptography/sha256.interface.dart';
import '../../../../core/errors/app.exception.dart';
import '../../../../core/protocol/base64_url.util.dart';
import '../../../../core/protocol/origem.util.dart';
import '../entities/mensagens_pareamento.entity.dart';

/// Fio v1 do pareamento e do login (ADR-028), lado do celular. Binários em base64url; JSON com as chaves
/// na ordem do ADR, sem espaços; só a forma canônica é aceita. Causas de recusa são códigos curtos, sem payload.
final class CodecPareamento {
  const CodecPareamento(this._sha256, this._assinatura);

  static const versao = 1;
  static const tamanhoMaximoPedido = 4096;
  static const prazoMaximoMs = 10 * 60 * 1000;
  static const _dominioPareamento = 'cofre/pareamento/v1';
  static const _dominioCodigo = 'cofre/pareamento/v1/codigo';
  static const _dominioLogin = 'cofre/login/v1';
  static const _dominioLoginAvulso = 'cofre/login-avulso/v1';
  static const _dominioAssinatura = 'cofre/login/v1/assinatura';
  static const _dominioAdicionar = 'cofre/adicionar/v1';
  static const _dominioAssinaturaAdicionar = 'cofre/adicionar/v1/assinatura';

  static const _chavesPedidoPareamento = [
    'version',
    'type',
    'sessionId',
    'relayId',
    'extensionPublicKey',
    'extensionIdentityKey',
    'writerToken',
    'expiresAt',
  ];
  static const _chavesPedidoLogin = [
    'version',
    'type',
    'sessionId',
    'relayId',
    'extensionPublicKey',
    'writerToken',
    'origin',
    'requestedFields',
    'expiresAt',
    'deviceId',
  ];

  /// Login avulso (ADR-030): as chaves do login assinado sem `deviceId`.
  static const _chavesPedidoLoginAvulso = [
    'version',
    'type',
    'sessionId',
    'relayId',
    'extensionPublicKey',
    'writerToken',
    'origin',
    'requestedFields',
    'expiresAt',
  ];
  static const _chavesPedidoAdicionar = [
    'version',
    'type',
    'sessionId',
    'relayId',
    'extensionPublicKey',
    'writerToken',
    'origin',
    'expiresAt',
    'deviceId',
  ];

  final Sha256Interface _sha256;
  final AssinaturaEd25519Interface _assinatura;

  /// `lp(x)`: comprimento em 2 bytes big-endian + bytes UTF-8.
  static Uint8List lp(String x) {
    final b = utf8.encode(x);
    if (b.length > 0xffff) throw const ExcecaoProtocolo(causaSegura: 'lp_grande');
    return Uint8List.fromList([b.length >> 8, b.length & 0xff, ...b]);
  }

  static Uint8List _juntar(List<List<int>> partes) => Uint8List.fromList([for (final p in partes) ...p]);

  Uint8List hashPedido(Uint8List bytesDoPedido) => _sha256.sha256(bytesDoPedido);

  Uint8List infoPareamento(String idSessao, Uint8List hash) =>
      _juntar([utf8.encode(_dominioPareamento), lp(idSessao), hash]);

  Uint8List infoLogin(String idSessao, String origem, Uint8List hash) =>
      _juntar([utf8.encode(_dominioLogin), lp(idSessao), lp(origem), hash]);

  /// Domínio próprio: a resposta selada para um login avulso não abre como login assinado, nem o contrário.
  Uint8List infoLoginAvulso(String idSessao, String origem, Uint8List hash) =>
      _juntar([utf8.encode(_dominioLoginAvulso), lp(idSessao), lp(origem), hash]);

  Uint8List infoAdicionar(String idSessao, String origem, Uint8List hash) =>
      _juntar([utf8.encode(_dominioAdicionar), lp(idSessao), lp(origem), hash]);

  /// 6 dígitos: u32 big-endian dos 4 primeiros bytes de SHA-256(domínio ‖ hash ‖ deviceId ‖ nonce) mod 10^6.
  String codigo(Uint8List hash, Uint8List idDispositivo, Uint8List nonceCelular) {
    final h = _sha256.sha256(_juntar([utf8.encode(_dominioCodigo), hash, idDispositivo, nonceCelular]));
    final n = ByteData.sublistView(h).getUint32(0, Endian.big);
    return (n % 1000000).toString().padLeft(6, '0');
  }

  /// QR de pareamento = base64url(request). `relaysPermitidos` é a allowlist do app.
  PedidoLido<PedidoPareamento> lerPedidoPareamento(String qr, int agoraMs, Set<String> relaysPermitidos) {
    final bytes = _decodificar(qr, tamanhoMaximoPedido);
    final r = _lerJson(bytes, _chavesPedidoPareamento, 'pairing_request');
    final pedido = PedidoPareamento(
      idSessao: _texto(r['sessionId']),
      idRelay: _texto(r['relayId']),
      chavePublicaExtensao: _binario(r['extensionPublicKey'], 32),
      chaveIdentidadeExtensao: _binario(r['extensionIdentityKey'], 32),
      tokenEscrita: _texto(r['writerToken']),
      expiraEmMs: _prazo(r['expiresAt'], agoraMs),
    );
    if (!relaysPermitidos.contains(pedido.idRelay)) throw const ExcecaoProtocolo(causaSegura: 'relay');
    return PedidoLido(pedido: pedido, bytes: bytes, hash: hashPedido(bytes));
  }

  Uint8List montarRespostaPareamento({
    required String idSessao,
    required Uint8List hash,
    required Uint8List idDispositivo,
    required String nomeDispositivo,
    required Uint8List nonceCelular,
  }) => _json({
    'version': versao,
    'type': 'pairing_response',
    'sessionId': idSessao,
    'requestHash': CodecBase64Url.codificar(hash),
    'deviceId': CodecBase64Url.codificar(idDispositivo),
    'deviceName': nomeDispositivo,
    'nonceMobile': CodecBase64Url.codificar(nonceCelular),
  });

  /// QR de login = base64url(request) "." base64url(assinatura). [identidades]: deviceId → chave de identidade
  /// (base64url) dos pareamentos gravados. Ordem: formato, dispositivo conhecido, assinatura, prazo, relay, origem.
  PedidoLido<PedidoLogin> lerPedidoLogin(
    String qr,
    int agoraMs,
    Set<String> relaysPermitidos,
    Map<String, String> identidades,
  ) {
    final (r, bytes) = _lerAssinado(qr, _chavesPedidoLogin, 'login_request', _dominioAssinatura, identidades);
    return _pedidoLogin(r, bytes, agoraMs, relaysPermitidos, _texto(r['deviceId']));
  }

  /// QR de login avulso (ADR-030) = base64url(request), sem assinatura e sem `deviceId`. Não autentica o
  /// computador: quem chama oferece o modo avulso, mostra a tela reforçada e pede biometria.
  /// QR com "." (assinado) é recusado aqui; o assinado sem a assinatura tem outro `type` e também cai.
  PedidoLido<PedidoLogin> lerPedidoLoginAvulso(String qr, int agoraMs, Set<String> relaysPermitidos) {
    if (qr.contains('.')) throw const ExcecaoProtocolo(causaSegura: 'formato');
    final bytes = _decodificar(qr, tamanhoMaximoPedido);
    final r = _lerJson(bytes, _chavesPedidoLoginAvulso, 'login_avulso_request');
    return _pedidoLogin(r, bytes, agoraMs, relaysPermitidos, null);
  }

  PedidoLido<PedidoLogin> _pedidoLogin(
    Map<String, Object?> r,
    Uint8List bytes,
    int agoraMs,
    Set<String> relaysPermitidos,
    String? idDispositivo,
  ) {
    final campos = r['requestedFields'];
    if (campos is! List || campos.isEmpty || campos.length > 8) throw const ExcecaoProtocolo(causaSegura: 'campo');
    final pedido = PedidoLogin(
      idSessao: _texto(r['sessionId']),
      idRelay: _texto(r['relayId']),
      chavePublicaExtensao: _binario(r['extensionPublicKey'], 32),
      tokenEscrita: _texto(r['writerToken']),
      origem: _origem(r['origin']),
      camposPedidos: [for (final c in campos) _texto(c, 32)],
      expiraEmMs: _prazo(r['expiresAt'], agoraMs),
      idDispositivo: idDispositivo,
    );
    if (!relaysPermitidos.contains(pedido.idRelay)) throw const ExcecaoProtocolo(causaSegura: 'relay');
    return PedidoLido(pedido: pedido, bytes: bytes, hash: hashPedido(bytes));
  }

  /// QR de adicionar site (ADR-032): mesmo formato assinado do login, com outro domínio de assinatura.
  PedidoLido<PedidoAdicionar> lerPedidoAdicionar(
    String qr,
    int agoraMs,
    Set<String> relaysPermitidos,
    Map<String, String> identidades,
  ) {
    final (r, bytes) = _lerAssinado(
      qr,
      _chavesPedidoAdicionar,
      'add_request',
      _dominioAssinaturaAdicionar,
      identidades,
    );
    final pedido = PedidoAdicionar(
      idSessao: _texto(r['sessionId']),
      idRelay: _texto(r['relayId']),
      chavePublicaExtensao: _binario(r['extensionPublicKey'], 32),
      tokenEscrita: _texto(r['writerToken']),
      origem: _origem(r['origin']),
      expiraEmMs: _prazo(r['expiresAt'], agoraMs),
      idDispositivo: _texto(r['deviceId']),
    );
    if (!relaysPermitidos.contains(pedido.idRelay)) throw const ExcecaoProtocolo(causaSegura: 'relay');
    return PedidoLido(pedido: pedido, bytes: bytes, hash: hashPedido(bytes));
  }

  /// Tipo declarado no QR (o request, antes do "." se assinado) sem validar nada: só para rotear.
  /// `null` quando não é um QR do Cofre.
  static String? tipoDoQr(String qr) {
    final partes = qr.split('.');
    if (partes.length > 2) return null;
    try {
      final o = jsonDecode(utf8.decode(CodecBase64Url.decodificar(partes[0], tamanhoMaximo: tamanhoMaximoPedido)));
      return o is Map && o['type'] is String ? o['type'] as String : null;
    } on Object {
      return null;
    }
  }

  (Map<String, Object?>, Uint8List) _lerAssinado(
    String qr,
    List<String> chaves,
    String tipo,
    String dominio,
    Map<String, String> identidades,
  ) {
    final partes = qr.split('.');
    if (partes.length != 2) throw const ExcecaoProtocolo(causaSegura: 'formato');
    final bytes = _decodificar(partes[0], tamanhoMaximoPedido);
    final assinatura = _decodificar(partes[1], 64);
    final r = _lerJson(bytes, chaves, tipo);
    final identidade = identidades[_binario(r['deviceId'], 16)];
    if (identidade == null) throw const ExcecaoProtocolo(causaSegura: 'dispositivo_desconhecido');
    if (!_assinatura.verificar(
      chavePublica: _decodificar(identidade, 32),
      mensagem: _juntar([utf8.encode(dominio), bytes]),
      assinatura: assinatura,
    )) {
      throw const ExcecaoProtocolo(causaSegura: 'assinatura');
    }
    return (r, bytes);
  }

  static String _origem(Object? v) {
    final origem = _texto(v, 253);
    if (NormalizadorOrigem.normalizar(origem) != origem) throw const ExcecaoProtocolo(causaSegura: 'origem');
    return origem;
  }

  Uint8List montarRespostaLogin({
    required String idSessao,
    required Uint8List hash,
    required String origem,
    required Map<String, String> campos,
  }) => _json({
    'version': versao,
    'type': 'login_response',
    'sessionId': idSessao,
    'requestHash': CodecBase64Url.codificar(hash),
    'origin': origem,
    'fields': campos,
  });

  Uint8List montarRespostaAdicionar({required String idSessao, required Uint8List hash, required String origem}) =>
      _json({
        'version': versao,
        'type': 'add_response',
        'sessionId': idSessao,
        'requestHash': CodecBase64Url.codificar(hash),
        'origin': origem,
        'status': 'salvo',
      });

  // --- leitura estrita ---

  static Uint8List _json(Map<String, Object?> mapa) => Uint8List.fromList(utf8.encode(jsonEncode(mapa)));

  static Uint8List _decodificar(String texto, int max) {
    try {
      return CodecBase64Url.decodificar(texto, tamanhoMaximo: max);
    } on ExcecaoDecodificacao {
      throw const ExcecaoProtocolo(causaSegura: 'base64url');
    }
  }

  static Map<String, Object?> _lerJson(Uint8List bytes, List<String> chaves, String tipo) {
    if (bytes.length > tamanhoMaximoPedido) throw const ExcecaoProtocolo(causaSegura: 'grande');
    final String texto;
    final Object? o;
    try {
      texto = utf8.decode(bytes);
      o = jsonDecode(texto);
    } on FormatException {
      throw const ExcecaoProtocolo(causaSegura: 'json');
    }
    if (o is! Map<String, Object?>) throw const ExcecaoProtocolo(causaSegura: 'json');
    if (o['version'] != versao) throw const ExcecaoProtocolo(causaSegura: 'versao');
    if (o['type'] != tipo) throw const ExcecaoProtocolo(causaSegura: 'tipo');
    if (o.keys.join(',') != chaves.join(',')) throw const ExcecaoProtocolo(causaSegura: 'campos');
    if (jsonEncode(o) != texto) throw const ExcecaoProtocolo(causaSegura: 'nao_canonico');
    return o;
  }

  static String _texto(Object? v, [int max = 256]) {
    if (v is! String || v.isEmpty || v.length > max) throw const ExcecaoProtocolo(causaSegura: 'campo');
    return v;
  }

  static String _binario(Object? v, int tamanho) {
    final s = _texto(v, 128);
    if (_decodificar(s, tamanho).length != tamanho) throw const ExcecaoProtocolo(causaSegura: 'campo');
    return s;
  }

  static int _prazo(Object? v, int agoraMs) {
    if (v is! int) throw const ExcecaoProtocolo(causaSegura: 'campo');
    if (v <= agoraMs) throw const ExcecaoProtocolo(causaSegura: 'expirado');
    if (v > agoraMs + prazoMaximoMs) throw const ExcecaoProtocolo(causaSegura: 'campo');
    return v;
  }
}
