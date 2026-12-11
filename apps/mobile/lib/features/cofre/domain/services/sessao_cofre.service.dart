import 'dart:async';

import '../../../../core/errors/app.exception.dart';
import '../../../../core/errors/app.failure.dart';
import '../../../../core/storage/banco_local.interface.dart';
import '../../../../core/storage/chave_banco.service.dart';
import '../enums/estado_acesso_cofre.enum.dart';
import 'acesso_cofre.service.dart';

/// Amarra o desbloqueio ao banco: biometria, depois chave do Keystore, depois banco aberto.
/// Ao bloquear (segundo plano, 30 s, manual) o banco fecha. A chave só existe em memória durante a abertura.
class SessaoCofre {
  SessaoCofre({
    required ServicoAcessoCofre acesso,
    required BancoLocalInterface banco,
    required ServicoChaveBanco chave,
  })
    // ignore: prefer_initializing_formals
    : _acesso = acesso,
       // ignore: prefer_initializing_formals
       _banco = banco,
       // ignore: prefer_initializing_formals
       _chave = chave {
    _assinatura = _acesso.estados.listen((estado) {
      if (estado == EstadoAcessoCofre.bloqueado) unawaited(_banco.fechar());
    });
  }

  final ServicoAcessoCofre _acesso;
  final BancoLocalInterface _banco;
  final ServicoChaveBanco _chave;
  late final StreamSubscription<EstadoAcessoCofre> _assinatura;

  /// [FalhaAutenticacao] se a biometria falhar; [FalhaCofreBloqueado] se o banco não abrir (Keystore
  /// recusou, chave errada, arquivo alheio): o cofre volta a bloqueado.
  Future<void> desbloquear() async {
    await _acesso.desbloquear();
    if (_banco.aberto) return;
    try {
      final chave = await _chave.obterOuCriar();
      try {
        await _banco.abrir(chave);
      } finally {
        chave.fillRange(0, chave.length, 0);
      }
    } on ExcecaoArmazenamento {
      _acesso.bloquear();
      throw const FalhaCofreBloqueado();
    }
    // Bloqueou durante a abertura: o listener já rodou antes de o banco abrir, então fecha aqui.
    if (_acesso.estado != EstadoAcessoCofre.desbloqueado) {
      await _banco.fechar();
      throw const FalhaCofreBloqueado();
    }
  }

  Future<void> liberar() async {
    await _assinatura.cancel();
    await _banco.fechar();
  }
}
