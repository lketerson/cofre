import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/cofre.theme.dart';
import '../../../../core/design_system/componentes.widget.dart';
import '../../../../core/design_system/icones.theme.dart';
import '../../../../core/design_system/orbe.widget.dart';
import '../../../../core/qr_transport/leitor_qr_dev.util.dart';
import '../controllers/leitor_qr.cubit.dart';

/// Leitura de QR provisória de dev (ADR-029): câmera real mais campo de depuração (texto base64url).
/// Mostra só a contagem de leituras; o texto lido nunca é exibido, guardado nem logado.
class LeitorQrDevPage extends StatefulWidget {
  const LeitorQrDevPage({super.key, required this.leitor});

  final LeitorQrDev leitor;

  @override
  State<LeitorQrDevPage> createState() => _LeitorQrDevPageState();
}

class _LeitorQrDevPageState extends State<LeitorQrDevPage> {
  final _campo = TextEditingController();

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  void _injetar() {
    widget.leitor.injetar(_campo.text);
    _campo.clear();
  }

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
                          widget.leitor.construirPrevisao(),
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
            SizedBox(height: medidas.area),
            Text('DEPURAÇÃO', style: context.textos.labelSmall),
            SizedBox(height: medidas.titulo),
            TextField(
              key: const Key('campo-qr-dev'),
              controller: _campo,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Texto base64url do QR-Code'),
            ),
            SizedBox(height: medidas.lista),
            FilledButton(key: const Key('botao-injetar-qr'), onPressed: _injetar, child: const Text('Injetar')),
          ],
        ),
      ),
    );
  }
}
