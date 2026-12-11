import 'dart:async';
import 'dart:typed_data';

import '../../../../core/errors/app.exception.dart';
import '../../../../core/errors/app.failure.dart';
import '../../../../core/storage/banco_local.interface.dart';
import '../../../../core/storage/chave_banco.service.dart';
import '../enums/estado_acesso_cofre.enum.dart';
import 'acesso_cofre.service.dart';

/// Amarra o desbloqueio ao banco com uma biometria só: a leitura da chave no Keystore/Keychain já pede a
/// biometria (ADR-024), então ela é a autenticação; local_auth só entra quando não há chave a ler.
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
  Future<void>? _abrindo;

  /// [FalhaAutenticacao] se a biometria falhar; [FalhaCofreBloqueado] se o banco não abrir (Keystore
  /// recusou, chave errada, arquivo alheio): o cofre volta a bloqueado.
  /// Chamadas concorrentes compartilham a mesma abertura (um prompt só).
  Future<void> desbloquear() => _abrindo ??= _desbloquear().whenComplete(() => _abrindo = null);

  Future<void> _desbloquear() async {
    if (_banco.aberto) return _acesso.desbloquear();
    Uint8List? chave;
    try {
      final existe = await _chave.existe();
      await _acesso.desbloquear(
        autenticar: (padrao) async {
          // Primeira execução: gravar a chave nem sempre pede biometria (iOS), então local_auth antes.
          if (!existe && !await padrao()) return false;
          chave = await _chave.obterOuCriar();
          return true;
        },
      );
      // Acesso já estava desbloqueado (abertura anterior falhou): a leitura da chave autentica agora.
      final lida = chave ??= await _chave.obterOuCriar();
      await _banco.abrir(lida);
    } on ExcecaoArmazenamento {
      _acesso.bloquear();
      throw const FalhaCofreBloqueado();
    } finally {
      chave?.fillRange(0, chave!.length, 0);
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
