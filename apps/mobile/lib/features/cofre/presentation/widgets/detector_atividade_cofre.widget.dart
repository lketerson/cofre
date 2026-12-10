import 'package:flutter/widgets.dart';

import '../../domain/services/ciclo_vida_cofre.interface.dart';

/// Registra atividade a cada toque na subárvore, sem consumir o evento.
class DetectorAtividadeCofre extends StatelessWidget {
  const DetectorAtividadeCofre({super.key, required this.cofre, required this.child});

  final CicloVidaCofreInterface cofre;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Listener(behavior: HitTestBehavior.translucent, onPointerDown: (_) => cofre.registrarAtividade(), child: child);
}
