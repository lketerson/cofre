// ignore_for_file: prefer_initializing_formals
import 'dart:async';

import '../../../../core/biometrics/autenticacao_biometrica.interface.dart';
import '../../../../core/cryptography/servico_criptografia.interface.dart';
import '../../../../core/errors/app.exception.dart';
import '../../../../core/protocol/base64_url.util.dart';
import '../../../../core/protocol/relogio.util.dart';
import '../entities/estado_pareamento.entity.dart';
import '../entities/mensagens_pareamento.entity.dart';
import '../entities/registro_login_avulso.entity.dart';
import 'codec_pareamento.util.dart';
import 'historico_login_avulso.interface.dart';
import 'relay_pareamento.interface.dart';
import 'repositorio_pareamentos.interface.dart';

/// Lado do celular no login por QR assinado (ADR-028). Só aceita `deviceId` pareado e assinatura válida.
/// Também faz o login avulso (ADR-030): QR sem assinatura, uso único, registrado no histórico (site e data).
/// Os campos escolhidos (credencial) passam só como argumento de [responder]; nunca ficam em estado.
final class LoginCelular {
  LoginCelular({
    required CodecPareamento codec,
    required ServicoCriptografiaInterface criptografia,
    required RelayPareamentoInterface relay,
    required RepositorioPareamentosInterface repositorio,
    required HistoricoLoginAvulsoInterface historico,
    required AutenticacaoBiometricaInterface biometria,
    required Relogio relogio,
    required Set<String> relaysPermitidos,
  }) : _codec = codec,
       _cripto = criptografia,
       _relay = relay,
       _repositorio = repositorio,
       _historico = historico,
       _biometria = biometria,
       _relogio = relogio,
       _relays = relaysPermitidos;

  final CodecPareamento _codec;
  final ServicoCriptografiaInterface _cripto;
  final RelayPareamentoInterface _relay;
  final RepositorioPareamentosInterface _repositorio;
  final HistoricoLoginAvulsoInterface _historico;
  final AutenticacaoBiometricaInterface _biometria;
  final Relogio _relogio;
  final Set<String> _relays;

  final _controlador = StreamController<EstadoLogin>.broadcast();
  EstadoLogin _estado = const LoginOcioso();
  PedidoLido<PedidoLogin>? _lido;

  EstadoLogin get estado => _estado;
  Stream<EstadoLogin> get estados => _controlador.stream;

  Future<void> iniciar(String qr) async {
    if (_estado is! LoginOcioso) throw const ExcecaoProtocolo(causaSegura: 'ja_iniciado');
    _aguardar(_codec.lerPedidoLogin(qr, _agoraMs, _relays, await _repositorio.identidades()));
  }

  /// Login avulso (ADR-030): só depois de o usuário escolher "Login avulso" na tela de aviso.
  void iniciarAvulso(String qr) {
    if (_estado is! LoginOcioso) throw const ExcecaoProtocolo(causaSegura: 'ja_iniciado');
    _aguardar(_codec.lerPedidoLoginAvulso(qr, _agoraMs, _relays));
  }

  void _aguardar(PedidoLido<PedidoLogin> lido) {
    _lido = lido;
    final p = lido.pedido;
    _emitir(
      AguardandoConfirmacaoLogin(origem: p.origem, camposPedidos: List.unmodifiable(p.camposPedidos), avulso: p.avulso),
    );
  }

  /// Exige biometria e sela só os campos pedidos. `false` se a biometria foi negada (login encerrado).
  Future<bool> responder(Map<String, String> campos) async {
    final lido = _lido;
    if (_estado is! AguardandoConfirmacaoLogin || lido == null) {
      throw const ExcecaoProtocolo(causaSegura: 'fora_de_ordem');
    }
    final p = lido.pedido;
    if (campos.isEmpty || campos.keys.any((k) => !p.camposPedidos.contains(k))) {
      throw const ExcecaoProtocolo(causaSegura: 'campos');
    }
    if (_agoraMs >= p.expiraEmMs) return _encerrar(MotivoLoginEncerrado.expirado, lancar: true);
    if (!await _biometria.autenticar()) return _encerrar(MotivoLoginEncerrado.biometriaNegada);
    if (_agoraMs >= p.expiraEmMs) return _encerrar(MotivoLoginEncerrado.expirado, lancar: true);
    final envelope = await _cripto.selar(
      chavePublicaDestinatario: CodecBase64Url.decodificar(p.chavePublicaExtensao, tamanhoMaximo: 32),
      info: p.avulso
          ? _codec.infoLoginAvulso(p.idSessao, p.origem, lido.hash)
          : _codec.infoLogin(p.idSessao, p.origem, lido.hash),
      textoClaro: _codec.montarRespostaLogin(idSessao: p.idSessao, hash: lido.hash, origem: p.origem, campos: campos),
    );
    try {
      await _relay.autorizar(idSessao: p.idSessao, tokenEscrita: p.tokenEscrita, envelope: envelope);
    } on ExcecaoApp {
      _encerrar(MotivoLoginEncerrado.relayRecusou);
      rethrow;
    }
    _lido = null;
    try {
      if (p.avulso) await _historico.registrar(RegistroLoginAvulso(origem: p.origem, emUtc: _relogio.agoraUtc()));
    } finally {
      // O login já foi entregue: falha ao gravar o histórico não o desfaz, só sobe para a tela.
      _emitir(const LoginRespondido());
    }
    return true;
  }

  void recusar() {
    final p = _lido?.pedido;
    if (_estado is! AguardandoConfirmacaoLogin || p == null) return;
    // Melhor esforço (#44): a recusa local vale mesmo se o relay não responder.
    unawaited(_relay.cancelar(idSessao: p.idSessao, tokenEscrita: p.tokenEscrita).then((_) {}, onError: (_) {}));
    _encerrar(MotivoLoginEncerrado.recusado);
  }

  Future<void> fechar() => _controlador.close();

  int get _agoraMs => _relogio.agoraUtc().millisecondsSinceEpoch;

  bool _encerrar(MotivoLoginEncerrado motivo, {bool lancar = false}) {
    _lido = null;
    _emitir(LoginEncerrado(motivo));
    if (lancar) throw const ExcecaoProtocolo(causaSegura: 'sessao_expirada');
    return false;
  }

  void _emitir(EstadoLogin e) {
    _estado = e;
    if (!_controlador.isClosed) _controlador.add(e);
  }
}
