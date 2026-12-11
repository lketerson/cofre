/// Extensão pareada, gravada no cofre só depois que o usuário digita o código certo (ADR-028).
final class ParceiroPareado {
  const ParceiroPareado({
    required this.idDispositivo,
    required this.chaveIdentidade,
    required this.nome,
    required this.pareadoEmUtc,
  });

  /// `deviceId` (base64url, 16 B) que este celular sorteou para o pareamento.
  final String idDispositivo;

  /// Chave pública Ed25519 da extensão (base64url, 32 B).
  final String chaveIdentidade;
  final String nome;
  final DateTime pareadoEmUtc;
}
