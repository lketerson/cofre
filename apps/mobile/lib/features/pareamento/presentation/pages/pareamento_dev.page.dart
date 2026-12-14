import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/protocol/dominio_parecido.util.dart';
import '../../../../core/cryptography/fonte_aleatoria.util.dart';
import '../../../../core/cryptography/gerador_senha.util.dart';
import '../../../../core/design_system/cofre.theme.dart';
import '../../../../core/design_system/componentes.widget.dart';
import '../../../../core/design_system/icones.theme.dart';
import '../../../../core/design_system/orbe.widget.dart';
import '../../../../core/qr_transport/leitor_qr_dev.util.dart';
import '../controllers/pareamento_dev.cubit.dart';

/// Tela provisória de dev (ADR-029): ler QR, digitar o código de pareamento, confirmar login e
/// adicionar site (ADR-032). Senhas digitadas ficam só nos controllers, nunca no state do cubit.
/// O celular nunca mostra o código; a origem e os nomes dos campos pedidos são públicos.
class PareamentoDevPage extends StatefulWidget {
  const PareamentoDevPage({super.key, required this.leitor});

  final LeitorQrDev leitor;

  @override
  State<PareamentoDevPage> createState() => _PareamentoDevPageState();
}

class _PareamentoDevPageState extends State<PareamentoDevPage> {
  final _codigo = TextEditingController();
  final _nome = TextEditingController();
  final _usuario = TextEditingController();
  final _senha = TextEditingController();
  final _gerador = GeradorSenha(FonteAleatoriaSegura());
  bool _senhaVisivel = false;

  @override
  void dispose() {
    _codigo.dispose();
    _nome.dispose();
    _usuario.dispose();
    _senha.dispose();
    super.dispose();
  }

  void _limpar() {
    _codigo.clear();
    _nome.clear();
    _usuario.clear();
    _senha.clear();
    _senhaVisivel = false;
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PareamentoDevCubit>();
    final medidas = context.medidas;
    return Scaffold(
      appBar: AppBar(title: const Text('Parear e entrar')),
      body: BlocConsumer<PareamentoDevCubit, EstadoPareamentoDev>(
        listenWhen: (a, b) => a.fase != b.fase,
        listener: (_, e) {
          _limpar();
          if (e.fase == FasePareamentoDev.aguardandoAdicionar) {
            final host = Uri.tryParse(e.origem)?.host ?? '';
            _nome.text = host.startsWith('www.') ? host.substring(4) : host;
          }
        },
        builder: (context, e) {
          final fim = e.fase == FasePareamentoDev.concluido || e.fase == FasePareamentoDev.encerrado;
          if (fim) {
            return EstadoCentral(
              key: const Key('aviso-pareamento'),
              topo: Icon(
                e.fase == FasePareamentoDev.concluido ? IconesCofre.checkCircle : IconesCofre.x,
                size: 40,
                color: e.fase == FasePareamentoDev.concluido ? context.cores.sucesso : context.cores.texto2,
              ),
              titulo: e.aviso.isEmpty ? 'Pronto.' : e.aviso,
              acao: FilledButton(
                key: const Key('botao-recomecar'),
                onPressed: cubit.recomecar,
                child: const Text('Ler outro QR-Code'),
              ),
            );
          }
          final List<Widget> corpo;
          final List<Widget> rodape;
          switch (e.fase) {
            case FasePareamentoDev.lendo:
              corpo = [
                ClipRRect(
                  borderRadius: BorderRadius.circular(medidas.raioGrande),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: e.cameraFalhou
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
                Text('Aponte para o QR-Code no popup da extensão.', style: context.textos.bodyMedium),
              ];
              rodape = const [];
            case FasePareamentoDev.aguardandoCodigo:
              corpo = [
                Text('Digite o código da extensão', style: context.textos.headlineSmall),
                Text(
                  'O computador mostra 6 dígitos. O celular nunca mostra este código.',
                  style: context.textos.bodyMedium?.copyWith(color: context.cores.texto2),
                ),
                TextField(
                  key: const Key('campo-codigo'),
                  controller: _codigo,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 6,
                  style: context.textoMono,
                  decoration: const InputDecoration(labelText: 'Código de 6 dígitos'),
                ),
                Text(
                  'Tentativas restantes: ${e.tentativasRestantes}',
                  key: const Key('tentativas-restantes'),
                  style: context.textos.bodySmall,
                ),
              ];
              rodape = [
                FilledButton(
                  key: const Key('botao-confirmar-codigo'),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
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
              ];
            case FasePareamentoDev.ofertaAvulso:
              corpo = [
                Text('Computador não pareado', style: context.textos.headlineSmall),
                const AvisoBanner(
                  key: Key('aviso-oferta-avulso'),
                  icone: IconesCofre.warningCircle,
                  tom: TomCofre.alerta,
                  titulo: 'Este QR não vem de um computador pareado.',
                  texto: 'Só use o login avulso com o computador à sua frente. Vale para um único login.',
                ),
                Text(e.origem, key: const Key('texto-origem'), style: context.textoMono),
              ];
              rodape = [
                FilledButton(
                  key: const Key('botao-aceitar-avulso'),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                  onPressed: cubit.aceitarAvulso,
                  child: const Text('Login avulso'),
                ),
                TextButton(
                  key: const Key('botao-recusar-login'),
                  onPressed: cubit.recusarLogin,
                  child: const Text('Cancelar'),
                ),
              ];
            case FasePareamentoDev.aguardandoLogin:
              final host = Uri.tryParse(e.origem)?.host ?? '';
              final parecido = e.parecido;
              corpo = [
                if (e.avulso)
                  const AvisoBanner(
                    key: Key('aviso-avulso'),
                    icone: IconesCofre.warningCircle,
                    tom: TomCofre.critico,
                    titulo: 'Computador não pareado',
                    texto: 'Login avulso: confira o site, a conta e o usuário antes de confirmar.',
                  ),
                Text(
                  parecido != null
                      ? 'Este endereço parece falso'
                      : host.isEmpty
                      ? 'Pedido de login'
                      : 'Entrar em $host?',
                  style: context.textos.headlineSmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(e.origem, key: const Key('texto-origem'), style: context.textoMono),
                if (parecido != null) ...[
                  _AvisoDominioParecido(
                    parecido: parecido,
                    consequencia: 'A sua senha de ${parecido.salvo} não será enviada para este site.',
                  ),
                  LinhaDados(rotulo: 'Parece', valor: Text(parecido.salvo)),
                  LinhaDados(
                    rotulo: 'Na verdade',
                    valor: Text(parecido.pedido, style: context.textoMono),
                  ),
                ],
                LinhaDados(
                  rotulo: 'Campos pedidos',
                  valor: Text(e.camposPedidos.join(', '), key: const Key('texto-campos')),
                ),
                if (e.contas.length == 1)
                  LinhaDados(
                    rotulo: 'Conta',
                    valor: Text(e.contas.single.nome, key: const Key('texto-conta')),
                  ),
                if (e.avulso && e.contas.length == 1)
                  LinhaDados(
                    rotulo: 'Usuário',
                    valor: Text(e.contas.single.usuario, key: const Key('texto-usuario')),
                  ),
                if (e.contas.isEmpty && parecido == null)
                  Text(
                    'Nenhuma conta salva para este site.',
                    key: const Key('texto-sem-conta'),
                    style: context.textos.bodyMedium,
                  ),
                if (e.contas.length > 1) ...[
                  Text('Qual conta usar?', style: context.textos.titleMedium),
                  RadioGroup<String>(
                    key: const Key('lista-contas'),
                    groupValue: e.contaEscolhida,
                    onChanged: (id) => id == null ? null : cubit.escolherConta(id),
                    child: Column(
                      children: [
                        for (final c in e.contas)
                          RadioListTile<String>(
                            key: Key('conta-${c.id}'),
                            value: c.id,
                            title: Text(c.nome, maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: e.avulso ? Text(c.usuario, maxLines: 1, overflow: TextOverflow.ellipsis) : null,
                          ),
                      ],
                    ),
                  ),
                ],
              ];
              // Domínio parecido: não há o que confirmar (nenhuma conta serve), só recusar.
              rodape = parecido != null
                  ? [
                      FilledButton.icon(
                        key: const Key('botao-recusar-login'),
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                        onPressed: cubit.recusarLogin,
                        icon: const Icon(IconesCofre.x),
                        label: const Text('Recusar'),
                      ),
                    ]
                  : [
                      FilledButton.icon(
                        key: const Key('botao-confirmar-login'),
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                        onPressed: (e.contas.length > 1 && e.contaEscolhida == null) ? null : cubit.confirmarLogin,
                        icon: const Icon(IconesCofre.fingerprint),
                        label: const Text('Confirmar com biometria'),
                      ),
                      TextButton(
                        key: const Key('botao-recusar-login'),
                        onPressed: cubit.recusarLogin,
                        child: const Text('Recusar'),
                      ),
                    ];
            case FasePareamentoDev.aguardandoAdicionar:
              corpo = [
                Text('Nova credencial', style: context.textos.headlineSmall),
                LinhaDados(
                  rotulo: 'Site',
                  valor: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: medidas.interno,
                    children: [
                      Icon(IconesCofre.lockSimple, size: 16, color: context.cores.texto2),
                      Flexible(
                        child: Text(
                          e.origem,
                          key: const Key('texto-origem'),
                          style: context.textoMono,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  'Veio do navegador. Não dá para editar.',
                  key: const Key('texto-origem-travada'),
                  style: context.textos.bodySmall?.copyWith(color: context.cores.texto2),
                ),
                if (e.parecido case final parecido?)
                  _AvisoDominioParecido(
                    parecido: parecido,
                    consequencia: 'Confira o endereço antes de salvar uma conta para ele.',
                  ),
                if (e.contas.isNotEmpty)
                  Text(
                    e.contas.length == 1
                        ? 'Já existe 1 conta para este site; esta será outra.'
                        : 'Já existem ${e.contas.length} contas para este site; esta será outra.',
                    key: const Key('texto-contas-existentes'),
                    style: context.textos.bodySmall?.copyWith(color: context.cores.texto2),
                  ),
                TextField(
                  key: const Key('campo-nome'),
                  controller: _nome,
                  decoration: const InputDecoration(labelText: 'Nome'),
                ),
                TextField(
                  key: const Key('campo-usuario'),
                  controller: _usuario,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(labelText: 'Usuário'),
                ),
                TextField(
                  key: const Key('campo-senha'),
                  controller: _senha,
                  obscureText: !_senhaVisivel,
                  autocorrect: false,
                  enableSuggestions: false,
                  style: context.textoMono,
                  decoration: InputDecoration(
                    labelText: 'Senha',
                    suffixIcon: IconButton(
                      key: const Key('botao-mostrar-senha'),
                      tooltip: _senhaVisivel ? 'Ocultar senha' : 'Mostrar senha',
                      icon: Icon(_senhaVisivel ? IconesCofre.eyeSlash : IconesCofre.eye),
                      onPressed: () => setState(() => _senhaVisivel = !_senhaVisivel),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const Key('botao-gerar-senha'),
                    onPressed: () => _senha.text = _gerador.gerar(),
                    icon: const Icon(IconesCofre.arrowsClockwise),
                    label: const Text('Gerar senha'),
                  ),
                ),
              ];
              rodape = [
                FilledButton.icon(
                  key: const Key('botao-salvar-adicionar'),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                  onPressed: () {
                    final nome = _nome.text, usuario = _usuario.text, senha = _senha.text;
                    _senha.clear();
                    cubit.salvarAdicionar(nome: nome, usuario: usuario, senha: senha);
                  },
                  icon: const Icon(IconesCofre.fingerprint),
                  label: const Text('Salvar com biometria'),
                ),
                TextButton(
                  key: const Key('botao-cancelar-adicionar'),
                  onPressed: cubit.cancelarAdicionar,
                  child: const Text('Cancelar'),
                ),
              ];
            case FasePareamentoDev.concluido || FasePareamentoDev.encerrado:
              corpo = const [];
              rodape = const [];
          }
          // O rodapé fica no corpo, e não no bottomNavigationBar, para subir junto com o teclado.
          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: EdgeInsets.all(medidas.margem),
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: medidas.margem,
                      children: [
                        if (e.aviso.isNotEmpty)
                          AvisoBanner(
                            key: const Key('aviso-pareamento'),
                            icone: IconesCofre.warningCircle,
                            titulo: e.aviso,
                            tom: TomCofre.alerta,
                          ),
                        ...corpo,
                      ],
                    ),
                  ],
                ),
              ),
              if (rodape.isNotEmpty) RodapeAcoes(children: rodape),
            ],
          );
        },
      ),
    );
  }
}

/// Aviso de domínio que imita um site salvo. Só afirma a troca de letras quando o detector a identificou.
class _AvisoDominioParecido extends StatelessWidget {
  const _AvisoDominioParecido({required this.parecido, required this.consequencia});

  final DominioParecido parecido;
  final String consequencia;

  @override
  Widget build(BuildContext context) {
    final p = parecido;
    final (de, para) = (p.de, p.para);
    final imitacao = de != null && para != null
        ? '"${p.pedido}" usa "$de" no lugar de "$para" para imitar ${p.salvo}.'
        : '"${p.pedido}" é parecido com ${p.salvo}, que está no seu cofre.';
    return AvisoBanner(
      key: const Key('aviso-dominio-suspeito'),
      icone: IconesCofre.warning,
      titulo: 'Endereço suspeito',
      texto: '$imitacao $consequencia',
      tom: TomCofre.critico,
    );
  }
}
