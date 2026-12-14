import '../../../../core/cryptography/servico_criptografia.interface.dart';

/// Porta do relay (sessão opaca de `loginSessions`): o celular só autoriza, com o `writerToken` do QR.
/// Recusa do relay (já autorizada, expirada, token errado) lança `ExcecaoApp`.
abstract interface class RelayPareamentoInterface {
  Future<void> autorizar({required String idSessao, required String tokenEscrita, required EnvelopeSelado envelope});

  /// Cancela a sessão no relay quando o usuário recusa (#44): a extensão para de esperar.
  Future<void> cancelar({required String idSessao, required String tokenEscrita});
}
