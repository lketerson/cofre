import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/state/base.state.dart';
import '../../domain/entities/status_relay.entity.dart';
import '../controllers/status_relay.cubit.dart';

class InicioPage extends StatelessWidget {
  const InicioPage({super.key});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('COFRE', style: tema.labelSmall?.copyWith(letterSpacing: 1.2)),
              const SizedBox(height: 8),
              Text('Suas senhas ficam no seu celular.', style: tema.headlineSmall),
              const SizedBox(height: 24),
              BlocBuilder<StatusRelayCubit, EstadoBase<StatusRelay>>(
                builder: (context, estado) => Text(switch (estado) {
                  EstadoInicial() || EstadoCarregando() => 'Relay: carregando…',
                  EstadoSucesso(:final dados) => 'Relay: ${dados.ambiente} (protocolo ${dados.versaoProtocolo})',
                  EstadoErro() => 'Relay indisponível no momento.',
                }, key: const Key('status-relay')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
