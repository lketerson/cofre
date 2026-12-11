import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../../../../core/cryptography/fonte_aleatoria.util.dart';
import '../../../../core/cryptography/hash.interface.dart';
import '../../../../core/cryptography/servico_criptografia.interface.dart';
import '../../../../core/errors/app.exception.dart';
import '../../../../core/protocol/relogio.util.dart';
import '../../../../core/qr_transport/codificador_fragmentos.util.dart';
import '../../../../core/qr_transport/fragmento.model.dart';
import '../../../../core/qr_transport/limites_transporte.model.dart';
import '../../../../core/qr_transport/montador_fragmentos.util.dart';
import '../entities/mensagens_handshake.entity.dart';
import 'codec_handshake.util.dart';
import 'contexto_handshake.util.dart';
import 'handshake_migracao.interface.dart';

/// Registro dos `transferId` já usados neste processo; o emissor recusa repetir um pedido (replay).
final class RegistroTransferencias {
  final Set<String> _usados = {};

  bool jaUsado(String id) => _usados.contains(id);

  void marcar(String id) => _usados.add(id);
}

enum _Papel { receptor, emissor }

/// Implementação do ADR-027. Não fala com a rede: só QR, HPKE nativo e BLAKE2b.
final class HandshakeMigracao implements HandshakeMigracaoInterface {
  HandshakeMigracao({
    required ServicoCriptografiaInterface criptografia,
    required HashInterface hash,
    required FonteAleatoria fonte,
    Relogio relogio = const RelogioSistema(),
    RegistroTransferencias? registro,
    LimitesTransporte limites = LimitesTransporte.padrao,
  }) : _cripto = criptografia,
       // ignore: prefer_initializing_formals
       _hash = hash,
       // ignore: prefer_initializing_formals
       _fonte = fonte,
       // ignore: prefer_initializing_formals
       _relogio = relogio,
       _registro = registro ?? RegistroTransferencias(),
       // ignore: prefer_initializing_formals
       _limites = limites;

  /// Validade do pedido, contada do relógio do receptor.
  static const validade = Duration(minutes: 5);

  /// O emissor recusa pedido que expira mais de 7 min à frente do relógio dele.
  static const toleranciaFuturo = Duration(minutes: 7);

  final ServicoCriptografiaInterface _cripto;
  final HashInterface _hash;
  final FonteAleatoria _fonte;
  final Relogio _relogio;
  final RegistroTransferencias _registro;
  final LimitesTransporte _limites;

  final _controlador = StreamController<EstadoHandshake>.broadcast();
  EstadoHandshake _estado = const HandshakeOcioso();
  _Papel? _papel;
  Uint8List? _idTransferencia;
  Uint8List? _hashPedido;
  Uint8List? _nonce;
  Uint8List? _info;
  Uint8List? _chavePublicaReceptor;
  ParChavesHpke? _par;
  String? _textoQr;
  int _expiraEmMs = 0;
  MontadorFragmentos? _montador;

  @override
  EstadoHandshake get estado => _estado;

  @override
  Stream<EstadoHandshake> get estados => _controlador.stream;

  @override
  String? get textoQr => _textoQr;

  // ---------------------------------------------------------------- receptor

  @override
  Future<void> iniciarComoReceptor() async {
    _exigir(_papel == null && _estado is HandshakeOcioso, 'sessao_em_uso');
    _papel = _Papel.receptor;
    final par = await _cripto.gerarParChaves();
    _par = par;
    _idTransferencia = _fonte.bytes(CodecHandshake.tamanhoIdTransferencia);
    _expiraEmMs = _relogio.agoraUtc().add(validade).millisecondsSinceEpoch;
    final bytes = CodecHandshake.codificarPedido(
      PedidoTransferencia(
        idTransferencia: _idTransferencia!,
        chavePublicaReceptor: par.chavePublica,
        formatosSuportados: const [CodecHandshake.formatoQuadros],
        expiraEmMs: _expiraEmMs,
      ),
    );
    _hashPedido = ContextoHandshake.hashPedido(_hash, bytes);
    _textoQr = utf8.decode(bytes);
    _emitir(const AguardandoResposta());
  }

  @override
  Future<void> receberResposta(String textoQr) async {
    _exigirEstado<AguardandoResposta>(_Papel.receptor);
    final resposta = CodecHandshake.lerResposta(Uint8List.fromList(utf8.encode(textoQr)));
    if (!_iguais(resposta.idTransferencia, _idTransferencia!)) {
      throw const ExcecaoProtocolo(causaSegura: 'outra_sessao');
    }
    _nonce = resposta.nonceEmissor;
    _info = ContextoHandshake.info(_hashPedido!, _nonce!, _idTransferencia!);
    _textoQr = null;
    _montador = MontadorFragmentos(relogio: _relogio, limites: _limites);
    _emitir(CodigoParaConferir(ContextoHandshake.codigo(_hash, _hashPedido!, _nonce!)));
  }

  @override
  void adicionarQuadro(String textoQuadro) {
    _exigirPapel(_Papel.receptor);
    _exigir(_estado is CodigoParaConferir || _estado is RecebendoQuadros, 'estado_invalido');
    _checarPrazo();
    if (Fragmento.decodificar(textoQuadro, limites: _limites).idTransferencia != _idQuadros(_idTransferencia!)) {
      throw const ExcecaoProtocolo(causaSegura: 'outra_sessao');
    }
    final montador = _montador!;
    try {
      montador.adicionar(textoQuadro);
    } on ExcecaoProtocolo catch (e) {
      if (e.causaSegura == 'transferencia_expirada') cancelar(motivo: MotivoEncerramento.expirado);
      rethrow;
    }
    _emitir(RecebendoQuadros(recebidos: montador.recebidos, total: montador.total));
  }

  @override
  Future<Uint8List> abrirEnvelope() async {
    _exigirPapel(_Papel.receptor);
    final montador = _montador;
    _exigir(_estado is RecebendoQuadros && montador != null && montador.completo, 'envelope_incompleto');
    _checarPrazo();
    final par = _par!;
    final info = _info!;
    try {
      final bytes = montador!.montar();
      if (bytes.length <= CodecHandshake.tamanhoChavePublica) {
        throw const ExcecaoProtocolo(causaSegura: 'envelope_curto');
      }
      final claro = await _cripto.abrir(
        destinatario: par,
        chaveEncapsulada: Uint8List.sublistView(bytes, 0, CodecHandshake.tamanhoChavePublica),
        info: info,
        textoCifrado: Uint8List.sublistView(bytes, CodecHandshake.tamanhoChavePublica),
      );
      _registro.marcar(CodecHandshake.hex(_idTransferencia!));
      _encerrar(const HandshakeConcluido());
      return claro;
    } on ExcecaoApp {
      cancelar(motivo: MotivoEncerramento.falhou);
      rethrow;
    }
  }

  // ----------------------------------------------------------------- emissor

  @override
  Future<void> iniciarComoEmissor() async {
    _exigir(_papel == null && _estado is HandshakeOcioso, 'sessao_em_uso');
    _papel = _Papel.emissor;
    _emitir(const AguardandoPedido());
  }

  @override
  Future<void> receberPedido(String textoQr) async {
    _exigirEstado<AguardandoPedido>(_Papel.emissor);
    final bytes = Uint8List.fromList(utf8.encode(textoQr));
    final pedido = CodecHandshake.lerPedido(bytes);
    final agora = _relogio.agoraUtc();
    final limiteMs = agora.add(toleranciaFuturo).millisecondsSinceEpoch;
    if (pedido.expiraEmMs <= agora.millisecondsSinceEpoch) {
      cancelar(motivo: MotivoEncerramento.expirado);
      throw const ExcecaoProtocolo(causaSegura: 'pedido_expirado');
    }
    if (pedido.expiraEmMs > limiteMs) throw const ExcecaoProtocolo(causaSegura: 'pedido_muito_longo');
    final id = CodecHandshake.hex(pedido.idTransferencia);
    if (_registro.jaUsado(id)) throw const ExcecaoProtocolo(causaSegura: 'transferencia_repetida');
    _registro.marcar(id);
    _idTransferencia = pedido.idTransferencia;
    _chavePublicaReceptor = pedido.chavePublicaReceptor;
    _expiraEmMs = pedido.expiraEmMs;
    _hashPedido = ContextoHandshake.hashPedido(_hash, bytes);
    _nonce = _fonte.bytes(CodecHandshake.tamanhoNonce);
    _info = ContextoHandshake.info(_hashPedido!, _nonce!, _idTransferencia!);
    _textoQr = utf8.decode(
      CodecHandshake.codificarResposta(
        RespostaTransferencia(idTransferencia: _idTransferencia!, nonceEmissor: _nonce!),
      ),
    );
    _emitir(CodigoParaConferir(ContextoHandshake.codigo(_hash, _hashPedido!, _nonce!)));
  }

  @override
  void confirmarCodigo() {
    _exigirEstado<CodigoParaConferir>(_Papel.emissor);
    _emitir(const CodigoConfirmado());
  }

  @override
  Future<List<String>> selar(Uint8List textoClaro) async {
    _exigirEstado<CodigoConfirmado>(_Papel.emissor);
    try {
      final envelope = await _cripto.selar(
        chavePublicaDestinatario: _chavePublicaReceptor!,
        info: _info!,
        textoClaro: textoClaro,
      );
      final mensagem = Uint8List.fromList([...envelope.chaveEncapsulada, ...envelope.textoCifrado]);
      final quadros = CodificadorFragmentos.codificar(
        mensagem,
        idTransferencia: _idQuadros(_idTransferencia!),
        limites: _limites,
      );
      _encerrar(const HandshakeConcluido());
      return quadros;
    } on ExcecaoApp {
      cancelar(motivo: MotivoEncerramento.falhou);
      rethrow;
    }
  }

  // ------------------------------------------------------------------ comum

  @override
  void cancelar({MotivoEncerramento motivo = MotivoEncerramento.cancelado}) {
    if (_estado is HandshakeEncerrado || _estado is HandshakeConcluido) return;
    _encerrar(HandshakeEncerrado(motivo));
  }

  void _encerrar(EstadoHandshake terminal) {
    _par?.chavePrivada.descartar();
    _par = null;
    _nonce?.fillRange(0, _nonce!.length, 0);
    _info?.fillRange(0, _info!.length, 0);
    _nonce = _info = _hashPedido = _chavePublicaReceptor = _textoQr = _montador = null;
    _emitir(terminal);
  }

  void _emitir(EstadoHandshake e) {
    _estado = e;
    if (!_controlador.isClosed) _controlador.add(e);
  }

  void _checarPrazo() {
    if (_relogio.agoraUtc().millisecondsSinceEpoch >= _expiraEmMs) {
      cancelar(motivo: MotivoEncerramento.expirado);
      throw const ExcecaoProtocolo(causaSegura: 'sessao_expirada');
    }
  }

  /// Os quadros (ADR-026) aceitam até 16 hex: usa os 8 primeiros bytes do transferId.
  // ADR-026: id do quadro = 8 primeiros bytes do transferId (hex); quadro com outro id é recusado.
  static String _idQuadros(Uint8List id) => CodecHandshake.hex(id.sublist(0, 8));

  void _exigirPapel(_Papel p) => _exigir(_papel == p, 'papel_invalido');

  void _exigirEstado<T extends EstadoHandshake>(_Papel p) {
    _exigirPapel(p);
    _exigir(_estado is T, 'estado_invalido');
    _checarPrazoSeIniciado();
  }

  void _checarPrazoSeIniciado() {
    if (_expiraEmMs != 0) _checarPrazo();
  }

  static void _exigir(bool condicao, String causa) {
    if (!condicao) throw ExcecaoProtocolo(causaSegura: causa);
  }

  static bool _iguais(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    var d = 0;
    for (var i = 0; i < a.length; i++) {
      d |= a[i] ^ b[i];
    }
    return d == 0;
  }
}
