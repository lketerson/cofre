import 'package:local_auth/local_auth.dart';

import 'autenticacao_biometrica.interface.dart';

/// Biometria do aparelho via `local_auth` (pacote oficial flutter.dev). Único arquivo que importa o pacote.
/// Só biometria forte: sem fallback para PIN/senha do aparelho. Qualquer falha ou ausência vira `false`;
/// o motivo não é exposto para a UI nem vai ao log.
final class AutenticacaoBiometricaLocalAuth implements AutenticacaoBiometricaInterface {
  AutenticacaoBiometricaLocalAuth({LocalAuthentication? autenticacao})
    : _autenticacao = autenticacao ?? LocalAuthentication();

  final LocalAuthentication _autenticacao;

  @override
  Future<bool> autenticar() async {
    try {
      if (!await _autenticacao.isDeviceSupported()) return false;
      return await _autenticacao.authenticate(localizedReason: 'Desbloquear o cofre', biometricOnly: true);
    } on Object {
      return false;
    }
  }
}
