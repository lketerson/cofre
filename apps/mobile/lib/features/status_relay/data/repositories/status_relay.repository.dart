import '../../../../core/errors/app.exception.dart';
import '../../../../core/errors/app.failure.dart';
import '../../../../core/http/cliente.http.interface.dart';
import '../../domain/entities/status_relay.entity.dart';
import '../../domain/repositories/status_relay.repository.interface.dart';

class RepositorioStatusRelay implements RepositorioStatusRelayInterface {
  const RepositorioStatusRelay(this._http);

  final ClienteHttpInterface _http;

  @override
  Future<StatusRelay> obter() async {
    try {
      final resposta = await _http.requisitar(
        const RequisicaoHttp(metodo: MetodoHttp.get, caminho: '/status'),
        decodificar: (json) {
          final mapa = json! as Map<String, Object?>;
          return StatusRelay(ambiente: mapa['ambiente']! as String, versaoProtocolo: mapa['versaoProtocolo']! as int);
        },
      );
      return resposta.dados;
    } on ExcecaoRede {
      throw const FalhaConexao();
    } on ExcecaoTempoLimite {
      throw const FalhaConexao();
    } on ExcecaoApp {
      throw const FalhaDesconhecida();
    }
  }
}
