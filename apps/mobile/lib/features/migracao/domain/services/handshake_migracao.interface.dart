import 'dart:typed_data';

/// Estados do handshake (ADR-027). A UI só reage a eles; nada aqui carrega chave, nonce ou payload de QR.
/// O texto do QR a exibir vem de [HandshakeMigracaoInterface.textoQr], puxado pelo widget.
sealed class EstadoHandshake {
  const EstadoHandshake();
}

final class HandshakeOcioso extends EstadoHandshake {
  const HandshakeOcioso();
}

/// Receptor exibindo o QR do pedido, esperando o QR da resposta do emissor.
final class AguardandoResposta extends EstadoHandshake {
  const AguardandoResposta();
}

/// Emissor aguardando ler o QR do pedido.
final class AguardandoPedido extends EstadoHandshake {
  const AguardandoPedido();
}

/// Emissor exibindo o QR da resposta; o código já existe e deve ser conferido com o do receptor.
/// Receptor: leu a resposta e exibe o código, aguardando os quadros do envelope.
final class CodigoParaConferir extends EstadoHandshake {
  const CodigoParaConferir(this.codigo);

  /// 6 dígitos derivados de dados públicos; é feito para ser mostrado.
  final String codigo;
}

/// Emissor: usuário confirmou que os códigos batem. Só agora pode pedir biometria e selar.
final class CodigoConfirmado extends EstadoHandshake {
  const CodigoConfirmado();
}

/// Receptor recebendo quadros do envelope.
final class RecebendoQuadros extends EstadoHandshake {
  const RecebendoQuadros({required this.recebidos, required this.total});

  final int recebidos;
  final int total;
}

/// Emissor selou e entregou os quadros; ou receptor abriu o envelope.
final class HandshakeConcluido extends EstadoHandshake {
  const HandshakeConcluido();
}

enum MotivoEncerramento { cancelado, codigoDivergente, expirado, falhou }

/// Terminal: chaves e buffers já foram descartados.
final class HandshakeEncerrado extends EstadoHandshake {
  const HandshakeEncerrado(this.motivo);

  final MotivoEncerramento motivo;
}

/// Handshake da migração óptica (ADR-027, alternativa 3, provisória). Uma instância = uma sessão, num só papel.
/// Entradas inválidas lançam `ExcecaoProtocolo`/`ExcecaoDecodificacao` e não mudam o estado (o usuário pode reler);
/// expirar, cancelar ou falhar ao abrir o envelope encerra a sessão e descarta tudo.
abstract interface class HandshakeMigracaoInterface {
  EstadoHandshake get estado;
  Stream<EstadoHandshake> get estados;

  /// Texto do QR estático a exibir agora (pedido, no receptor; resposta, no emissor), ou `null`.
  String? get textoQr;

  // Receptor
  Future<void> iniciarComoReceptor();
  Future<void> receberResposta(String textoQr);
  void adicionarQuadro(String textoQuadro);
  Future<Uint8List> abrirEnvelope();

  // Emissor
  Future<void> iniciarComoEmissor();
  Future<void> receberPedido(String textoQr);
  void confirmarCodigo();
  Future<List<String>> selar(Uint8List textoClaro);

  /// Descarta chaves e buffers. Idempotente.
  void cancelar({MotivoEncerramento motivo = MotivoEncerramento.cancelado});
}
