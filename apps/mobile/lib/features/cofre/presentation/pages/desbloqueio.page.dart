import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/cofre.theme.dart';
import '../../../../core/design_system/componentes.widget.dart';
import '../../../../core/design_system/icones.theme.dart';
import '../../../../core/design_system/orbe.widget.dart';
import '../../../../core/errors/app.failure.dart';
import '../../../../core/navigation/app.router.interface.dart';
import '../../../../core/state/base.state.dart';
import '../controllers/desbloqueio.cubit.dart';

/// Prancheta "Desbloqueio" (#23): orbe, título e o botão que pede a biometria.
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
          body: SingleChildScrollView(
            child: Column(
              children: [
                EstadoCentral(
                  topo: Orbe(
                    tamanho: TamanhoOrbe.grande,
                    variante: carregando ? VarianteOrbe.trabalhando : VarianteOrbe.parado,
                    rotulo: carregando ? 'Aguardando a biometria' : null,
                  ),
                  titulo: 'Cofre bloqueado',
                  texto: 'Use a biometria do celular para abrir as suas credenciais.',
                ),
                if (estado case EstadoErro<bool>(:final falha))
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: context.medidas.margem),
                    child: AvisoBanner(
                      key: const Key('erro-desbloqueio'),
                      icone: IconesCofre.warningCircle,
                      tom: TomCofre.critico,
                      titulo: _mensagem(falha),
                      texto: 'Tente de novo.',
                    ),
                  ),
              ],
            ),
          ),
          bottomNavigationBar: RodapeAcoes(
            children: [
              FilledButton.icon(
                key: const Key('botao-desbloquear'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                onPressed: carregando ? null : () => context.read<DesbloqueioCubit>().desbloquear(),
                icon: const Icon(IconesCofre.fingerprint),
                label: Text(carregando ? 'Aguardando…' : 'Desbloquear'),
              ),
            ],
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
