import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/navigation/app.router.interface.dart';
import '../../../../core/state/base.state.dart';
import '../../../credenciais/domain/entities/resumo_credencial.entity.dart';
import '../../../credenciais/presentation/controllers/excluir_credencial.cubit.dart';
import '../../../credenciais/presentation/controllers/listar_cofre.cubit.dart';
import '../../domain/services/acesso_cofre.service.dart';

/// Lista provisória de dev (ADR-029): só metadados; segredo nunca aparece aqui.
class CofreDevPage extends StatelessWidget {
  const CofreDevPage({super.key, required this.acesso, required this.roteador, required this.abrirFormulario});

  final ServicoAcessoCofre acesso;
  final RoteadorAppInterface roteador;

  /// Abre o formulário (criar se [id] for nulo) e devolve se algo foi salvo.
  final Future<bool?> Function(BuildContext context, String? id) abrirFormulario;

  Future<void> _abrir(BuildContext context, String? id) async {
    final salvou = await abrirFormulario(context, id);
    if (salvou == true && context.mounted) await context.read<ListarCofreCubit>().carregar();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ExcluirCredencialCubit, EstadoBase<String>>(
      listener: (context, estado) {
        if (estado is EstadoSucesso<String>) context.read<ListarCofreCubit>().carregar();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Cofre (dev)'),
          actions: [
            IconButton(
              key: const Key('botao-leitor-qr'),
              tooltip: 'Ler QR',
              icon: const Icon(Icons.qr_code_scanner),
              onPressed: () => roteador.empilhar<void>(const RotaLeitorQr()),
            ),
            IconButton(
              key: const Key('botao-pareamento'),
              tooltip: 'Parear / login',
              icon: const Icon(Icons.link),
              onPressed: () => roteador.empilhar<void>(const RotaPareamento()),
            ),
            IconButton(
              key: const Key('botao-bloquear'),
              tooltip: 'Bloquear',
              icon: const Icon(Icons.lock),
              onPressed: acesso.bloquear,
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          key: const Key('botao-nova-credencial'),
          tooltip: 'Nova credencial fictícia',
          onPressed: () => _abrir(context, null),
          child: const Icon(Icons.add),
        ),
        body: BlocBuilder<ListarCofreCubit, EstadoBase<List<ResumoCredencial>>>(
          builder: (context, estado) => switch (estado) {
            EstadoInicial() || EstadoCarregando() => const Center(child: CircularProgressIndicator()),
            EstadoErro() => const Center(child: Text('Não foi possível listar.')),
            EstadoSucesso(:final dados) when dados.isEmpty => const Center(child: Text('Nenhuma credencial.')),
            EstadoSucesso(:final dados) => ListView(
              children: [
                for (final c in dados)
                  ListTile(
                    key: Key('credencial-${c.id}'),
                    title: Text(c.nome),
                    subtitle: Text(c.origensPermitidas.join(', ')),
                    onTap: () => _abrir(context, c.id),
                    trailing: IconButton(
                      key: Key('excluir-${c.id}'),
                      tooltip: 'Excluir',
                      icon: const Icon(Icons.delete),
                      onPressed: () => context.read<ExcluirCredencialCubit>().excluir(c.id),
                    ),
                  ),
              ],
            ),
          },
        ),
      ),
    );
  }
}
