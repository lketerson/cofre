import 'package:dio/dio.dart';

import '../errors/app.exception.dart';
import 'cliente.http.interface.dart';

class ClienteHttpDio implements ClienteHttpInterface {
  ClienteHttpDio({required Uri urlBase, Dio? dio}) : _dio = dio ?? Dio(), _urlBase = urlBase {
    if (urlBase.scheme != 'https' || urlBase.host.isEmpty) {
      throw const ExcecaoDestinoNaoPermitido(causaSegura: 'url base precisa ser https');
    }
    _dio.options
      ..baseUrl = urlBase.toString()
      ..followRedirects = false
      ..responseType = ResponseType.json;
  }

  final Dio _dio;
  final Uri _urlBase;

  @override
  Future<RespostaHttp<T>> requisitar<T>(RequisicaoHttp requisicao, {required T Function(Object?) decodificar}) async {
    final destino = _urlBase.resolve(requisicao.caminho);
    if (destino.origin != _urlBase.origin) {
      throw const ExcecaoDestinoNaoPermitido();
    }
    final Response<Object?> resposta;
    try {
      resposta = await _dio.request<Object?>(
        requisicao.caminho,
        data: requisicao.corpo,
        options: Options(
          method: requisicao.metodo.name.toUpperCase(),
          sendTimeout: requisicao.tempoLimite,
          receiveTimeout: requisicao.tempoLimite,
        ),
      );
    } on DioException catch (erro) {
      throw switch (erro.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout => ExcecaoTempoLimite(causaSegura: erro.type.name),
        _ => ExcecaoRede(causaSegura: erro.type.name),
      };
    }
    try {
      return RespostaHttp(dados: decodificar(resposta.data), codigoStatus: resposta.statusCode ?? 0);
    } catch (_) {
      throw const ExcecaoDecodificacao();
    }
  }
}
