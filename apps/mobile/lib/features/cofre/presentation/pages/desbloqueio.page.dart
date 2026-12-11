import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/cofre.theme.dart';
import '../../../../core/errors/app.failure.dart';
import '../../../../core/navigation/app.router.interface.dart';
import '../../../../core/state/base.state.dart';
import '../controllers/desbloqueio.cubit.dart';

/// Tela provisória de dev (ADR-029): só um botão que pede a biometria.
class DesbloqueioPage extends StatelessWidget {
  const DesbloqueioPage({super.key, required this.roteador});

  final RoteadorAppInterface roteador;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<DesbloqueioCubit, EstadoBase<bool>>(
      listener: (context, estado) {
        if (estado is EstadoSucesso<bool>) roteador.irPara(const RotaCofre());
      },
      builder: (context, estado) {
        final carregando = estado is EstadoCarregando<bool>;
        return Scaffold(
          appBar: AppBar(title: const Text('Cofre (dev)')),
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Cofre bloqueado'),
                SizedBox(height: context.medidas.margem),
                FilledButton(
                  key: const Key('botao-desbloquear'),
                  onPressed: carregando ? null : () => context.read<DesbloqueioCubit>().desbloquear(),
                  child: Text(carregando ? 'Aguardando…' : 'Desbloquear'),
                ),
                if (estado case EstadoErro<bool>(:final falha))
                  Padding(
                    padding: EdgeInsets.only(top: context.medidas.margem),
                    child: Text(_mensagem(falha), key: const Key('erro-desbloqueio')),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  static String _mensagem(FalhaApp falha) => switch (falha) {
    FalhaAutenticacao() => 'Biometria não confirmada.',
    FalhaCofreBloqueado() => 'Não foi possível abrir o cofre.',
    _ => 'Erro inesperado.',
  };
}
