// ignore_for_file: prefer_initializing_formals
import 'dart:async';
import 'dart:typed_data';

import '../../../../core/cryptography/fonte_aleatoria.util.dart';
import '../../../../core/cryptography/servico_criptografia.interface.dart';
import '../../../../core/errors/app.exception.dart';
import '../../../../core/protocol/base64_url.util.dart';
import '../../../../core/protocol/relogio.util.dart';
import '../entities/estado_pareamento.entity.dart';
import '../entities/parceiro_pareado.entity.dart';
import 'codec_pareamento.util.dart';
import 'relay_pareamento.interface.dart';
import 'repositorio_pareamentos.interface.dart';

/// Lado do celular no pareamento autenticado (ADR-028, alternativa 3). O código esperado fica só aqui,
/// nunca é mostrado nem exposto em estado; o usuário o digita a partir da tela da extensão.
final class PareamentoCelular {
  PareamentoCelular({
    required CodecPareamento codec,
    required ServicoCriptografiaInterface criptografia,
    required RelayPareamentoInterface relay,
    required RepositorioPareamentosInterface repositorio,
    required FonteAleatoria aleatoria,
    required Relogio relogio,
    required Set<String> relaysPermitidos,
    required String nomeDispositivo,
  }) : _codec = codec,
       _cripto = criptografia,
       _relay = relay,
       _repositorio = repositorio,
       _aleatoria = aleatoria,
       _relogio = relogio,
       _relays = relaysPermitidos,
       _nome = nomeDispositivo;

  static const tentativasMaximas = 3;

  final CodecPareamento _codec;
  final ServicoCriptografiaInterface _cripto;
  final RelayPareamentoInterface _relay;
  final RepositorioPareamentosInterface _repositorio;
  final FonteAleatoria _aleatoria;
  final Relogio _relogio;
  final Set<String> _relays;
  final String _nome;

  final _controlador = StreamController<EstadoPareamento>.broadcast();
  EstadoPareamento _estado = const PareamentoOcioso();

  Uint8List? _codigoEsperado;
  String? _idDispositivo;
  String? _chaveIdentidade;
  int _expiraEmMs = 0;
  int _tentativas = 0;

  EstadoPareamento get estado => _estado;
  Stream<EstadoPareamento> get estados => _controlador.stream;

  /// Lê o QR, sela a resposta para a extensão e autoriza no relay. Se o relay recusar, aborta sem pedir código.
  Future<void> iniciar(String qr) async {
    if (_estado is! PareamentoOcioso) throw const ExcecaoProtocolo(causaSegura: 'ja_iniciado');
    final lido = _codec.lerPedidoPareamento(qr, _agoraMs, _relays);
    final pedido = lido.pedido;
    final idDispositivo = _aleatoria.bytes(16);
    final nonce = _aleatoria.bytes(32);
    final resposta = _codec.montarRespostaPareamento(
      idSessao: pedido.idSessao,
      hash: lido.hash,
      idDispositivo: idDispositivo,
      nomeDispositivo: _nome,
      nonceCelular: nonce,
    );
    final envelope = await _cripto.selar(
      chavePublicaDestinatario: CodecBase64Url.decodificar(pedido.chavePublicaExtensao, tamanhoMaximo: 32),
      info: _codec.infoPareamento(pedido.idSessao, lido.hash),
      textoClaro: resposta,
    );
    try {
      await _relay.autorizar(idSessao: pedido.idSessao, tokenEscrita: pedido.tokenEscrita, envelope: envelope);
    } on ExcecaoApp {
      _descartar(MotivoDescarte.relayRecusou);
      rethrow;
    }
    _codigoEsperado = Uint8List.fromList(_codec.codigo(lido.hash, idDispositivo, nonce).codeUnits);
    nonce.fillRange(0, nonce.length, 0);
    _idDispositivo = CodecBase64Url.codificar(idDispositivo);
    _chaveIdentidade = pedido.chaveIdentidadeExtensao;
    _expiraEmMs = pedido.expiraEmMs;
    _tentativas = tentativasMaximas;
    _emitir(const AguardandoCodigoDigitado(tentativasMaximas));
  }

  /// `true` se o código bateu e o pareamento foi gravado. 3 erros descartam tudo.
  Future<bool> confirmarCodigo(String digitado) async {
    if (_estado is! AguardandoCodigoDigitado) throw const ExcecaoProtocolo(causaSegura: 'fora_de_ordem');
    if (_agoraMs >= _expiraEmMs) {
      _descartar(MotivoDescarte.expirado);
      throw const ExcecaoProtocolo(causaSegura: 'sessao_expirada');
    }
    if (_iguais(digitado.codeUnits, _codigoEsperado!)) {
      await _repositorio.gravar(
        ParceiroPareado(
          idDispositivo: _idDispositivo!,
          chaveIdentidade: _chaveIdentidade!,
          nome: 'Extensão do navegador',
          pareadoEmUtc: _relogio.agoraUtc(),
        ),
      );
      _limpar();
      _emitir(const PareamentoConcluido());
      return true;
    }
    _tentativas--;
    if (_tentativas <= 0) {
      _descartar(MotivoDescarte.tentativasEsgotadas);
    } else {
      _emitir(AguardandoCodigoDigitado(_tentativas));
    }
    return false;
  }

  void cancelar() {
    if (_estado is AguardandoCodigoDigitado) _descartar(MotivoDescarte.cancelado);
  }

  Future<void> fechar() => _controlador.close();

  int get _agoraMs => _relogio.agoraUtc().millisecondsSinceEpoch;

  void _descartar(MotivoDescarte motivo) {
    _limpar();
    _emitir(PareamentoDescartado(motivo));
  }

  void _limpar() {
    _codigoEsperado?.fillRange(0, _codigoEsperado!.length, 0);
    _codigoEsperado = null;
    _idDispositivo = null;
    _chaveIdentidade = null;
  }

  void _emitir(EstadoPareamento e) {
    _estado = e;
    if (!_controlador.isClosed) _controlador.add(e);
  }

  /// Comparação sem saída antecipada: o código é curto, mas não vaza posição do primeiro erro.
  static bool _iguais(List<int> a, List<int> b) {
    var d = a.length ^ b.length;
    for (var i = 0; i < a.length && i < b.length; i++) {
      d |= a[i] ^ b[i];
    }
    return d == 0;
  }
}
