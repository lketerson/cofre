import '../entities/parceiro_pareado.entity.dart';

abstract interface class RepositorioPareamentosInterface {
  Future<void> gravar(ParceiroPareado parceiro);

  /// `deviceId` → chave de identidade (base64url) de cada pareamento gravado.
  Future<Map<String, String>> identidades();
}
