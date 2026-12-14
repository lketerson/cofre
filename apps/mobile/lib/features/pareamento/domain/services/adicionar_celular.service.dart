// ignore_for_file: prefer_initializing_formals
import '../../../../core/biometrics/autenticacao_biometrica.interface.dart';
import '../../../../core/cryptography/servico_criptografia.interface.dart';
import '../../../../core/errors/app.exception.dart';
import '../../../../core/protocol/base64_url.util.dart';
import '../../../../core/protocol/relogio.util.dart';
import '../entities/estado_pareamento.entity.dart';
import '../entities/mensagens_pareamento.entity.dart';
import 'codec_pareamento.util.dart';
import 'relay_pareamento.interface.dart';
import 'repositorio_pareamentos.interface.dart';

/// Lado do celular em "adicionar site" (ADR-032). O QR só traz a origem; a credencial nasce no celular e nunca
/// vai ao computador: a resposta selada diz apenas `status: "salvo"`. Gravar fica com quem chama ([confirmar]),
/// para que nome, usuário e senha não passem por este serviço.
final class AdicionarCelular {
  AdicionarCelular({
    required CodecPareamento codec,
    required ServicoCriptografiaInterface criptografia,
    required RelayPareamentoInterface relay,
    required RepositorioPareamentosInterface repositorio,
    required AutenticacaoBiometricaInterface biometria,
    required Relogio relogio,
    required Set<String> relaysPermitidos,
  }) : _codec = codec,
       _cripto = criptografia,
       _relay = relay,
       _repositorio = repositorio,
       _biometria = biometria,
       _relogio = relogio,
       _relays = relaysPermitidos;

  final CodecPareamento _codec;
  final ServicoCriptografiaInterface _cripto;
  final RelayPareamentoInterface _relay;
  final RepositorioPareamentosInterface _repositorio;
  final AutenticacaoBiometricaInterface _biometria;
  final Relogio _relogio;
  final Set<String> _relays;

  EstadoAdicionar _estado = const AdicionarOcioso();
  PedidoLido<PedidoAdicionar>? _lido;

  EstadoAdicionar get estado => _estado;

  Future<void> iniciar(String qr) async {
    if (_estado is! AdicionarOcioso) throw const ExcecaoProtocolo(causaSegura: 'ja_iniciado');
    _lido = _codec.lerPedidoAdicionar(qr, _agoraMs, _relays, await _repositorio.identidades());
    _estado = AguardandoConfirmacaoAdicionar(origem: _lido!.pedido.origem);
  }

  /// Uma biometria, depois [gravar] (cria a credencial), depois avisa a extensão pelo relay.
  /// `false` se a biometria foi negada (nada gravado). Expirado: lança antes de gravar.
  /// Se avisar falhar, a credencial continua salva e o estado diz `computadorAvisado: false`.
  Future<bool> confirmar(Future<void> Function() gravar) async {
    final lido = _lido;
    if (_estado is! AguardandoConfirmacaoAdicionar || lido == null) {
      throw const ExcecaoProtocolo(causaSegura: 'fora_de_ordem');
    }
    final p = lido.pedido;
    if (_agoraMs >= p.expiraEmMs) return _encerrar(MotivoAdicionarEncerrado.expirado, lancar: true);
    if (!await _biometria.autenticar()) return _encerrar(MotivoAdicionarEncerrado.biometriaNegada);
    if (_agoraMs >= p.expiraEmMs) return _encerrar(MotivoAdicionarEncerrado.expirado, lancar: true);
    _lido = null;
    await gravar();
    var avisado = true;
    try {
      final envelope = await _cripto.selar(
        chavePublicaDestinatario: CodecBase64Url.decodificar(p.chavePublicaExtensao, tamanhoMaximo: 32),
        info: _codec.infoAdicionar(p.idSessao, p.origem, lido.hash),
        textoClaro: _codec.montarRespostaAdicionar(idSessao: p.idSessao, hash: lido.hash, origem: p.origem),
      );
      await _relay.autorizar(idSessao: p.idSessao, tokenEscrita: p.tokenEscrita, envelope: envelope);
    } on Object {
      // Já está salvo no celular: o aviso ao computador é só conveniência (ADR-032).
      avisado = false;
    }
    _estado = AdicionarSalvo(computadorAvisado: avisado);
    return true;
  }

  void cancelar() {
    if (_estado is AguardandoConfirmacaoAdicionar) _encerrar(MotivoAdicionarEncerrado.cancelado);
  }

  int get _agoraMs => _relogio.agoraUtc().millisecondsSinceEpoch;

  bool _encerrar(MotivoAdicionarEncerrado motivo, {bool lancar = false}) {
    _lido = null;
    _estado = AdicionarEncerrado(motivo);
    if (lancar) throw const ExcecaoProtocolo(causaSegura: 'sessao_expirada');
    return false;
  }
}
