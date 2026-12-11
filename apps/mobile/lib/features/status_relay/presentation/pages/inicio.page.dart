import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/design_system/cofre.theme.dart';
import '../../../../core/design_system/orbe.widget.dart';
import '../../../../core/state/base.state.dart';
import '../../domain/entities/status_relay.entity.dart';
import '../controllers/status_relay.cubit.dart';

class InicioPage extends StatelessWidget {
  const InicioPage({super.key});

  @override
  Widget build(BuildContext context) {
    final tema = context.textos;
    final medidas = context.medidas;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(medidas.secao),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Parado: a tela é de produção e os testes usam pumpAndSettle.
              const Orbe(tamanho: TamanhoOrbe.grande),
              SizedBox(height: medidas.secao),
              Text('COFRE', style: tema.labelSmall),
              SizedBox(height: medidas.titulo),
              Text('Suas senhas ficam no seu celular.', style: tema.headlineSmall),
              SizedBox(height: medidas.secao),
              BlocBuilder<StatusRelayCubit, EstadoBase<StatusRelay>>(
                builder: (context, estado) => Text(style: tema.bodySmall, switch (estado) {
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
