import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/cofre.theme.dart';
import '../../../../core/design_system/componentes.widget.dart';
import '../../../../core/design_system/icones.theme.dart';
import '../../../../core/design_system/orbe.widget.dart';
import '../../../../core/qr_transport/leitor_qr_dev.util.dart';
import '../controllers/leitor_qr.cubit.dart';

/// Leitura de QR provisória de dev (ADR-029): só a câmera real.
/// Mostra só a contagem de leituras; o texto lido nunca é exibido, guardado nem logado.
class LeitorQrDevPage extends StatelessWidget {
  const LeitorQrDevPage({super.key, required this.leitor});

  final LeitorQrDev leitor;

  @override
  Widget build(BuildContext context) {
    final medidas = context.medidas;
    return Scaffold(
      appBar: AppBar(title: const Text('Ler QR-Code')),
      body: BlocBuilder<LeitorQrCubit, EstadoLeitorQr>(
        builder: (context, estado) => ListView(
          padding: EdgeInsets.all(medidas.margem),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(medidas.raioGrande),
              child: AspectRatio(
                aspectRatio: 1,
                child: estado.cameraFalhou
                    ? DecoratedBox(
                        decoration: context.decoracaoRebaixada,
                        child: const EstadoCentral(
                          key: Key('camera-falhou'),
                          topo: Icon(IconesCofre.cameraSlash, size: 40),
                          titulo: 'Câmera indisponível.',
                          texto: 'Libere a câmera para o Cofre nas configurações do celular.',
                        ),
                      )
                    : Stack(
                        fit: StackFit.expand,
                        children: [
                          leitor.construirPrevisao(),
                          const MiraCamera(),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: medidas.margem,
                            child: const Center(
                              child: Orbe(
                                tamanho: TamanhoOrbe.pequeno,
                                variante: VarianteOrbe.procurando,
                                rotulo: 'Procurando QR-Code',
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            SizedBox(height: medidas.margem),
            Text('Aponte para o QR-Code no popup da extensão.', style: context.textos.bodyMedium),
            SizedBox(height: medidas.titulo),
            Text(
              'QR-Codes lidos: ${estado.leituras}',
              key: const Key('contagem-leituras'),
              style: context.textos.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
