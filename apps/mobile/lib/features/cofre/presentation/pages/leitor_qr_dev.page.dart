import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/cofre.theme.dart';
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
    return Scaffold(
      appBar: AppBar(title: const Text('Ler QR (dev)')),
      body: BlocBuilder<LeitorQrCubit, EstadoLeitorQr>(
        builder: (context, estado) => ListView(
          padding: EdgeInsets.all(context.medidas.margem),
          children: [
            SizedBox(
              height: 280,
              child: estado.cameraFalhou
                  ? const Center(child: Text('Câmera indisponível (permissão?).', key: Key('camera-falhou')))
                  : widget.leitor.construirPrevisao(),
            ),
            SizedBox(height: context.medidas.margem),
            Text('QRs lidos: ${estado.leituras}', key: const Key('contagem-leituras')),
            SizedBox(height: context.medidas.margem),
            TextField(
              key: const Key('campo-qr-dev'),
              controller: _campo,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Depuração: texto base64url do QR'),
            ),
            SizedBox(height: context.medidas.titulo),
            FilledButton(key: const Key('botao-injetar-qr'), onPressed: _injetar, child: const Text('Injetar')),
          ],
        ),
      ),
    );
  }
}
