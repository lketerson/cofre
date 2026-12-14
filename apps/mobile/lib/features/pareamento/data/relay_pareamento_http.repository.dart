import '../../../../core/errors/app.exception.dart';
import '../../../../core/cryptography/servico_criptografia.interface.dart';
import '../../../../core/http/cliente.http.interface.dart';
import '../../../../core/protocol/base64_url.util.dart';
import '../domain/services/relay_pareamento.interface.dart';

/// Autoriza a sessão no relay (`POST /login/sessions/authorize`). O `writerToken` vai só no corpo, nunca na URL.
/// Resposta fora de 2xx chega como [ExcecaoApp] (o cliente HTTP a converte); o serviço aborta o pareamento.
final class RelayPareamentoHttp implements RelayPareamentoInterface {
  RelayPareamentoHttp(ClienteHttpInterface http) : _http = http;

  final ClienteHttpInterface _http;

  @override
  Future<void> autorizar({
    required String idSessao,
    required String tokenEscrita,
    required EnvelopeSelado envelope,
  }) async {
    final resposta = await _http.requisitar<bool>(
      RequisicaoHttp(
        metodo: MetodoHttp.post,
        caminho: '/login/sessions/authorize',
        corpo: {
          'sessionId': idSessao,
          'writerToken': tokenEscrita,
          'encryptedEnvelope': {
            'encapsulatedKey': CodecBase64Url.codificar(envelope.chaveEncapsulada),
            'ciphertext': CodecBase64Url.codificar(envelope.textoCifrado),
          },
        },
      ),
      decodificar: (d) => d is Map && d['ok'] == true,
    );
    if (!resposta.dados) throw const ExcecaoProtocolo(causaSegura: 'relay_recusou');
  }

  @override
  Future<void> cancelar({required String idSessao, required String tokenEscrita}) async {
    await _http.requisitar<bool>(
      RequisicaoHttp(
        metodo: MetodoHttp.post,
        caminho: '/login/sessions/cancel',
        corpo: {'sessionId': idSessao, 'token': tokenEscrita, 'papel': 'escritor'},
      ),
      decodificar: (d) => d is Map && d['ok'] == true,
    );
  }
}
