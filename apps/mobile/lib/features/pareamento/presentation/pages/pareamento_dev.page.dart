import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/cofre.theme.dart';
import '../../../../core/qr_transport/leitor_qr_dev.util.dart';
import '../controllers/pareamento_dev.cubit.dart';

/// Tela provisória de dev (ADR-029): ler QR, digitar o código de pareamento e confirmar login.
/// O celular nunca mostra o código; a origem e os nomes dos campos pedidos são públicos.
class PareamentoDevPage extends StatefulWidget {
  const PareamentoDevPage({super.key, required this.leitor});

  final LeitorQrDev leitor;

  @override
  State<PareamentoDevPage> createState() => _PareamentoDevPageState();
}

class _PareamentoDevPageState extends State<PareamentoDevPage> {
  final _qr = TextEditingController();
  final _codigo = TextEditingController();

  @override
  void dispose() {
    _qr.dispose();
    _codigo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PareamentoDevCubit>();
    return Scaffold(
      appBar: AppBar(title: const Text('Parear / login (dev)')),
      body: BlocConsumer<PareamentoDevCubit, EstadoPareamentoDev>(
        listenWhen: (a, b) => a.fase != b.fase,
        listener: (_, _) => _codigo.clear(),
        builder: (context, e) => ListView(
          padding: EdgeInsets.all(context.medidas.margem),
          children: [
            if (e.aviso.isNotEmpty) Text(e.aviso, key: const Key('aviso-pareamento')),
            SizedBox(height: context.medidas.titulo),
            ...switch (e.fase) {
              FasePareamentoDev.lendo => [
                SizedBox(
                  height: 240,
                  child: e.cameraFalhou
                      ? const Center(child: Text('Câmera indisponível (permissão?).', key: Key('camera-falhou')))
                      : widget.leitor.construirPrevisao(),
                ),
                SizedBox(height: context.medidas.margem),
                TextField(
                  key: const Key('campo-qr-dev'),
                  controller: _qr,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Depuração: texto do QR'),
                ),
                SizedBox(height: context.medidas.titulo),
                FilledButton(
                  key: const Key('botao-injetar-qr'),
                  onPressed: () {
                    widget.leitor.injetar(_qr.text);
                    _qr.clear();
                  },
                  child: const Text('Injetar'),
                ),
              ],
              FasePareamentoDev.aguardandoCodigo => [
                Text(
                  'Digite o código mostrado na extensão. Tentativas restantes: ${e.tentativasRestantes}',
                  key: const Key('tentativas-restantes'),
                ),
                SizedBox(height: context.medidas.titulo),
                TextField(
                  key: const Key('campo-codigo'),
                  controller: _codigo,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 6,
                  decoration: const InputDecoration(labelText: 'Código de 6 dígitos'),
                ),
                FilledButton(
                  key: const Key('botao-confirmar-codigo'),
                  onPressed: () {
                    final digitado = _codigo.text;
                    _codigo.clear();
                    cubit.confirmarCodigo(digitado);
                  },
                  child: const Text('Confirmar código'),
                ),
                TextButton(
                  key: const Key('botao-cancelar-pareamento'),
                  onPressed: cubit.cancelarPareamento,
                  child: const Text('Cancelar'),
                ),
              ],
              FasePareamentoDev.aguardandoLogin => [
                Text('Login em ${e.origem}', key: const Key('texto-origem')),
                Text('Campos pedidos: ${e.camposPedidos.join(', ')}', key: const Key('texto-campos')),
                if (e.contas.length > 1)
                  RadioGroup<String>(
                    key: const Key('lista-contas'),
                    groupValue: e.contaEscolhida,
                    onChanged: (id) => id == null ? null : cubit.escolherConta(id),
                    child: Column(
                      children: [
                        for (final c in e.contas)
                          RadioListTile<String>(key: Key('conta-${c.id}'), value: c.id, title: Text(c.nome)),
                      ],
                    ),
                  ),
                SizedBox(height: context.medidas.titulo),
                FilledButton(
                  key: const Key('botao-confirmar-login'),
                  onPressed: (e.contas.length > 1 && e.contaEscolhida == null) ? null : cubit.confirmarLogin,
                  child: const Text('Confirmar com biometria'),
                ),
                TextButton(
                  key: const Key('botao-recusar-login'),
                  onPressed: cubit.recusarLogin,
                  child: const Text('Recusar'),
                ),
              ],
              FasePareamentoDev.concluido || FasePareamentoDev.encerrado => [
                FilledButton(
                  key: const Key('botao-recomecar'),
                  onPressed: cubit.recomecar,
                  child: const Text('Ler outro QR'),
                ),
              ],
            },
          ],
        ),
      ),
    );
  }
}
