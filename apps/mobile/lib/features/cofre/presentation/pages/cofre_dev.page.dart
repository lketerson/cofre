import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/cofre.theme.dart';
import '../../../../core/design_system/componentes.widget.dart';
import '../../../../core/design_system/icones.theme.dart';
import '../../../../core/design_system/orbe.widget.dart';
import '../../../../core/navigation/app.router.interface.dart';
import '../../../../core/state/base.state.dart';
import '../../../credenciais/domain/entities/resumo_credencial.entity.dart';
import '../../../credenciais/presentation/controllers/excluir_credencial.cubit.dart';
import '../../../credenciais/presentation/controllers/listar_cofre.cubit.dart';
import '../../domain/services/acesso_cofre.service.dart';

/// Prancheta "Lista de credenciais" (#36): só metadados; segredo nunca aparece aqui.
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
          title: const Text('Credenciais'),
          actions: [
            IconButton(
              key: const Key('botao-leitor-qr'),
              tooltip: 'Ler QR',
              icon: const Icon(IconesCofre.qrCode),
              onPressed: () => roteador.empilhar<void>(const RotaLeitorQr()),
            ),
            IconButton(
              key: const Key('botao-pareamento'),
              tooltip: 'Parear / login',
              icon: const Icon(IconesCofre.link),
              onPressed: () => roteador.empilhar<void>(const RotaPareamento()),
            ),
            IconButton(
              key: const Key('botao-bloquear'),
              tooltip: 'Bloquear',
              icon: const Icon(IconesCofre.lockSimple),
              onPressed: acesso.bloquear,
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          key: const Key('botao-nova-credencial'),
          tooltip: 'Nova credencial fictícia',
          onPressed: () => _abrir(context, null),
          child: const Icon(IconesCofre.plus),
        ),
        body: BlocBuilder<ListarCofreCubit, EstadoBase<List<ResumoCredencial>>>(
          builder: (context, estado) => switch (estado) {
            EstadoInicial() || EstadoCarregando() => const Center(
              child: Orbe(variante: VarianteOrbe.trabalhando, rotulo: 'Carregando credenciais'),
            ),
            EstadoErro() => const EstadoCentral(
              topo: Icon(IconesCofre.warningCircle, size: 40),
              titulo: 'Não foi possível listar.',
              texto: 'Bloqueie e abra o cofre de novo.',
            ),
            EstadoSucesso(:final dados) when dados.isEmpty => EstadoCentral(
              topo: const Orbe(),
              titulo: 'Nenhuma credencial.',
              texto: 'Adicione a primeira para entrar nos sites pelo celular.',
              acao: FilledButton.icon(
                onPressed: () => _abrir(context, null),
                icon: const Icon(IconesCofre.key),
                label: const Text('Adicionar credencial'),
              ),
            ),
            EstadoSucesso(:final dados) => ListView(
              padding: EdgeInsets.only(
                top: context.medidas.titulo,
                bottom: context.medidas.area * 3,
              ), // folga para o FAB
              children: [
                for (final c in dados)
                  ListTile(
                    key: Key('credencial-${c.id}'),
                    minTileHeight: 60,
                    leading: Container(
                      width: 36,
                      height: 36,
                      decoration: context.decoracaoRebaixada.copyWith(
                        borderRadius: BorderRadius.circular(context.medidas.raioPequeno),
                      ),
                      child: const Icon(IconesCofre.globe, size: 18),
                    ),
                    title: Text(
                      c.nome,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textos.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
                    ),
                    subtitle: Text(
                      c.origensPermitidas.join(', '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textos.bodySmall,
                    ),
                    onTap: () => _abrir(context, c.id),
                    trailing: IconButton(
                      key: Key('excluir-${c.id}'),
                      tooltip: 'Excluir',
                      icon: const Icon(IconesCofre.trash),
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
