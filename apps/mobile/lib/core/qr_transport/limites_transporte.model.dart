/// Limites do transporte por QR (OFFLINE_TRANSFER.md). Conferidos antes de alocar: texto do quadro, carga, total e bytes acumulados.
final class LimitesTransporte {
  const LimitesTransporte({
    this.envelopeMaximo = 1024 * 1024,
    this.quadrosMaximo = 4096,
    this.cargaMaxima = 500,
    this.prazo = const Duration(minutes: 5),
  }) : assert(envelopeMaximo > 0 && quadrosMaximo > 0 && cargaMaxima > 0);

  static const padrao = LimitesTransporte();

  /// Bytes do envelope (mensagem inteira) já cifrado.
  final int envelopeMaximo;
  final int quadrosMaximo;

  /// Bytes úteis por quadro.
  final int cargaMaxima;

  /// Tempo entre o primeiro quadro aceito e o último; medido por [Relogio] injetado.
  final Duration prazo;

  /// Teto de caracteres de um quadro `CQ1...` (cabeçalho com folga + base64url da carga).
  int get textoMaximo => 80 + (cargaMaxima * 4 + 2) ~/ 3;
}
