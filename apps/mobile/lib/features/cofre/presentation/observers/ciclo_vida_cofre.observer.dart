import 'package:flutter/widgets.dart';

import '../../domain/services/ciclo_vida_cofre.interface.dart';

/// Liga o ciclo de vida do app ao cofre. Só `paused` e `hidden` bloqueiam: `inactive` também ocorre com o
/// diálogo biométrico do sistema e bloquearia o cofre no meio do próprio desbloqueio.
/// Voltar ao primeiro plano (`resumed`) conta como atividade; o cofre já estará bloqueado se passou pelo fundo.
class CicloVidaCofreObserver with WidgetsBindingObserver {
  CicloVidaCofreObserver(this._cofre);

  final CicloVidaCofreInterface _cofre;

  /// Começa a observar; par com [parar].
  void iniciar() => WidgetsBinding.instance.addObserver(this);

  void parar() => WidgetsBinding.instance.removeObserver(this);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        _cofre.aoIrParaSegundoPlano();
      case AppLifecycleState.resumed:
        _cofre.registrarAtividade();
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }
}
