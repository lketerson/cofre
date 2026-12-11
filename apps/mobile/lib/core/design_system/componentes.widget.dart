import 'package:material_ui/material_ui.dart';

import 'cofre.theme.dart';

/// Tom semântico de pílulas e avisos (tokens --good, --warn, --crit, --info).
enum TomCofre { neutro, sucesso, alerta, critico, info }

extension on BuildContext {
  Color corDoTom(TomCofre tom) => switch (tom) {
    TomCofre.neutro => cores.texto2,
    TomCofre.sucesso => cores.sucesso,
    TomCofre.alerta => cores.alerta,
    TomCofre.critico => cores.critico,
    TomCofre.info => cores.info,
  };
}

/// `.pill`: estado curto com ícone (ex.: "Câmera ativa", "Expira em 1:42").
class PilulaStatus extends StatelessWidget {
  const PilulaStatus({super.key, required this.texto, this.icone, this.tom = TomCofre.neutro});

  final String texto;
  final IconData? icone;
  final TomCofre tom;

  @override
  Widget build(BuildContext context) {
    final cor = context.corDoTom(tom);
    final icone = this.icone;
    return Container(
      constraints: const BoxConstraints(minHeight: 28),
      padding: EdgeInsets.fromLTRB(icone == null ? 10 : 8, 2, 10, 2),
      decoration: BoxDecoration(
        color: context.cores.superficie,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tom == TomCofre.neutro ? context.cores.borda : cor.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          if (icone != null) Icon(icone, size: 14, color: cor),
          Flexible(
            child: Text(
              texto,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textos.bodySmall?.copyWith(color: cor, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

/// `.banner`: aviso com borda fina na cor do tom (sem faixa lateral).
class AvisoBanner extends StatelessWidget {
  const AvisoBanner({super.key, required this.icone, required this.titulo, this.texto, this.tom = TomCofre.info});

  final IconData icone;
  final String titulo;
  final String? texto;
  final TomCofre tom;

  @override
  Widget build(BuildContext context) {
    final cor = context.corDoTom(tom);
    final texto = this.texto;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: context.medidas.margem, vertical: context.medidas.lista),
      decoration: BoxDecoration(
        color: Color.alphaBlend(cor.withValues(alpha: 0.08), context.cores.superficie),
        borderRadius: BorderRadius.circular(context.medidas.raioMedio),
        border: Border.all(color: cor.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: context.medidas.lista,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icone, size: 20, color: cor),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  titulo,
                  style: context.textos.labelMedium?.copyWith(color: cor, fontWeight: FontWeight.w600),
                ),
                if (texto != null) Text(texto, style: context.textos.bodyMedium?.copyWith(fontSize: 14)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// `.dados`: rótulo de 96 px à esquerda e valor à direita.
class LinhaDados extends StatelessWidget {
  const LinhaDados({super.key, required this.rotulo, required this.valor});

  final String rotulo;
  final Widget valor;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 96,
        child: Text(rotulo, style: context.textos.bodyMedium?.copyWith(fontSize: 14, color: context.cores.texto2)),
      ),
      Expanded(
        child: DefaultTextStyle.merge(style: const TextStyle(fontSize: 14), child: valor),
      ),
    ],
  );
}

/// `.mira`: quatro cantos sobre a câmera, na cor da tinta (branco sobre o vídeo).
class MiraCamera extends StatelessWidget {
  const MiraCamera({super.key, this.recuo = 24});

  final double recuo;

  @override
  Widget build(BuildContext context) {
    final tinta = context.cores.fundoQr.withValues(alpha: 0.9);
    const lado = 34.0;
    const raio = Radius.circular(12);
    final linha = BorderSide(color: tinta, width: 3);
    Widget canto({
      double? top,
      double? left,
      double? right,
      double? bottom,
      required BoxBorder borda,
      required BorderRadius r,
    }) => Positioned(
      top: top,
      left: left,
      right: right,
      bottom: bottom,
      child: Container(
        width: lado,
        height: lado,
        decoration: BoxDecoration(border: borda, borderRadius: r),
      ),
    );
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Stack(
          children: [
            canto(
              top: recuo,
              left: recuo,
              borda: Border(top: linha, left: linha),
              r: const BorderRadius.only(topLeft: raio),
            ),
            canto(
              top: recuo,
              right: recuo,
              borda: Border(top: linha, right: linha),
              r: const BorderRadius.only(topRight: raio),
            ),
            canto(
              bottom: recuo,
              left: recuo,
              borda: Border(bottom: linha, left: linha),
              r: const BorderRadius.only(bottomLeft: raio),
            ),
            canto(
              bottom: recuo,
              right: recuo,
              borda: Border(bottom: linha, right: linha),
              r: const BorderRadius.only(bottomRight: raio),
            ),
          ],
        ),
      ),
    );
  }
}

/// `.centro`: estado vazio/erro centralizado com orbe ou ícone, título 24 e apoio 15.
class EstadoCentral extends StatelessWidget {
  const EstadoCentral({super.key, required this.topo, required this.titulo, this.texto, this.acao});

  final Widget topo;
  final String titulo;
  final String? texto;
  final Widget? acao;

  @override
  Widget build(BuildContext context) {
    final texto = this.texto;
    final acao = this.acao;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(context.medidas.area),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: context.medidas.titulo,
          children: [
            topo,
            SizedBox(height: context.medidas.titulo),
            Text(titulo, textAlign: TextAlign.center, style: context.textos.headlineSmall),
            if (texto != null)
              Text(
                texto,
                textAlign: TextAlign.center,
                style: context.textos.bodyMedium?.copyWith(color: context.cores.texto2),
              ),
            if (acao != null)
              Padding(
                padding: EdgeInsets.only(top: context.medidas.lista),
                child: acao,
              ),
          ],
        ),
      ),
    );
  }
}

/// `.rodape`: ações fixas no pé da tela, com borda de cima.
class RodapeAcoes extends StatelessWidget {
  const RodapeAcoes({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.cores.fundo,
      border: Border(top: BorderSide(color: context.cores.borda)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          context.medidas.margem,
          context.medidas.lista,
          context.medidas.margem,
          context.medidas.secao,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: context.medidas.titulo,
          children: children,
        ),
      ),
    ),
  );
}
