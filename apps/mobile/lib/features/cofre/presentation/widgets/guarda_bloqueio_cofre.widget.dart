import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../../core/navigation/app.router.interface.dart';
import '../../domain/enums/estado_acesso_cofre.enum.dart';
import '../../domain/services/acesso_cofre.service.dart';
import '../observers/ciclo_vida_cofre.observer.dart';
import 'detector_atividade_cofre.widget.dart';

/// Liga o app ao bloqueio: ciclo de vida, toques como atividade e volta à tela de desbloqueio
/// sempre que o cofre bloqueia (segundo plano, 30 s sem uso ou manual).
class GuardaBloqueioCofre extends StatefulWidget {
  const GuardaBloqueioCofre({super.key, required this.acesso, required this.roteador, required this.child});

  final ServicoAcessoCofre acesso;
  final RoteadorAppInterface roteador;
  final Widget child;

  @override
  State<GuardaBloqueioCofre> createState() => _GuardaBloqueioCofreState();
}

class _GuardaBloqueioCofreState extends State<GuardaBloqueioCofre> {
  late final CicloVidaCofreObserver _observer;
  late final StreamSubscription<EstadoAcessoCofre> _assinatura;

  @override
  void initState() {
    super.initState();
    _observer = CicloVidaCofreObserver(widget.acesso)..iniciar();
    _assinatura = widget.acesso.estados.listen((estado) {
      if (estado == EstadoAcessoCofre.bloqueado) widget.roteador.irPara(const RotaDesbloqueio());
    });
  }

  @override
  void dispose() {
    _observer.parar();
    unawaited(_assinatura.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DetectorAtividadeCofre(cofre: widget.acesso, child: widget.child);
}
