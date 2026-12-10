import '../entities/status_relay.entity.dart';

abstract interface class RepositorioStatusRelayInterface {
  /// Lança [FalhaApp] quando o relay não responde ou responde fora do contrato.
  Future<StatusRelay> obter();
}
