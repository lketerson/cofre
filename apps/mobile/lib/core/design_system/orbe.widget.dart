import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// Tamanhos do orbe (packages/design-system/orb.js): px, pontos e divisor do raio base.
enum TamanhoOrbe {
  pequeno(16, 46, 20),
  medio(40, 190, 52),
  grande(112, 440, 110);

  const TamanhoOrbe(this.px, this.pontos, this.divisor);
  final double px;
  final int pontos;
  final double divisor;
}

/// idle: parado. trabalhando: luz que gira. procurando: faixa de luz que varre.
enum VarianteOrbe { parado, trabalhando, procurando }

/// Ponto projetado do orbe, pronto para desenhar.
typedef PontoOrbe = ({double x, double y, double raio, double opacidade});

/// Esfera de Fibonacci: precalculada uma vez por tamanho.
final _esferas = <TamanhoOrbe, List<(double, double, double)>>{};

List<(double, double, double)> _esfera(TamanhoOrbe tamanho) => _esferas.putIfAbsent(tamanho, () {
  final n = tamanho.pontos;
  final g = math.pi * (3 - math.sqrt(5));
  return [
    for (var i = 0; i < n; i++)
      () {
        final y = 1 - i / (n - 1) * 2;
        final r = math.sqrt(1 - y * y);
        return (math.cos(g * i) * r, y, math.sin(g * i) * r);
      }(),
  ];
});

double _suave(double a, double b, double x) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

(double, double, double) _normal(double x, double y, double z) {
  final m = math.sqrt(x * x + y * y + z * z);
  return (x / m, y / m, z / m);
}

/// Projeção do orbe no instante [t] (segundos); porta fiel de orb.js.
List<PontoOrbe> projetarOrbe(TamanhoOrbe tamanho, VarianteOrbe variante, double t) {
  if (variante == VarianteOrbe.parado) t = 0.8;
  final luz = switch (variante) {
    VarianteOrbe.procurando => _normal(math.sin(1.7 * t) * 0.95, 0.15 * math.cos(1.1 * t), 0.45),
    _ => _normal(-0.55 + 0.35 * math.sin(1.3 * t), 0.6 + 0.2 * math.cos(0.9 * t), 0.6),
  };
  final giro = t * 0.55;
  const inclinacao = 0.4;
  final c = tamanho.px / 2;
  final raioEsfera = tamanho.px / 2 * 0.9;
  final base = tamanho.px / tamanho.divisor;
  final pontos = <PontoOrbe>[];
  for (final (px, py, pz) in _esfera(tamanho)) {
    final x1 = px * math.cos(giro) + pz * math.sin(giro);
    final z1 = -px * math.sin(giro) + pz * math.cos(giro);
    final y2 = py * math.cos(inclinacao) - z1 * math.sin(inclinacao);
    final z2 = py * math.sin(inclinacao) + z1 * math.cos(inclinacao);
    if (z2 < -0.2) continue;
    final d = (z2 + 1) / 2;
    final dot = x1 * luz.$1 + y2 * luz.$2 + z2 * luz.$3;
    final brilho = switch (variante) {
      VarianteOrbe.parado => 0.0,
      VarianteOrbe.trabalhando => _suave(0.5, 0.97, dot),
      VarianteOrbe.procurando => _suave(0.82, 0.97, dot),
    };
    final opacidade = (variante == VarianteOrbe.parado ? 0.05 + 0.3 * d : 0.1 + 0.42 * d) + brilho * 0.55;
    pontos.add((
      x: c + x1 * raioEsfera,
      y: c - y2 * raioEsfera,
      raio: math.max(0.35, base * (0.55 + 0.6 * d) * (1 + 0.55 * brilho)),
      opacidade: math.min(1, opacidade),
    ));
  }
  return pontos;
}

/// Orbe de pontos: o único indicador de carregamento do Cofre (nada de spinner).
/// Com animações desligadas no sistema, fica parado.
class Orbe extends StatefulWidget {
  const Orbe({super.key, this.tamanho = TamanhoOrbe.medio, this.variante = VarianteOrbe.parado, this.rotulo});

  final TamanhoOrbe tamanho;
  final VarianteOrbe variante;

  /// Texto para leitor de tela (ex.: "Carregando"). Sem rótulo, o orbe é decorativo.
  final String? rotulo;

  @override
  State<Orbe> createState() => _OrbeState();
}

class _OrbeState extends State<Orbe> with SingleTickerProviderStateMixin {
  final _tempo = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker((d) => _tempo.value = d.inMicroseconds / 1e6);

  bool get _animado =>
      widget.variante != VarianteOrbe.parado && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sincronizar();
  }

  @override
  void didUpdateWidget(Orbe antigo) {
    super.didUpdateWidget(antigo);
    _sincronizar();
  }

  void _sincronizar() {
    if (_animado && !_ticker.isActive) _ticker.start();
    if (!_animado && _ticker.isActive) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _tempo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lado = widget.tamanho.px;
    final desenho = RepaintBoundary(
      child: CustomPaint(
        size: Size.square(lado),
        painter: _PintorOrbe(
          tempo: _tempo,
          tamanho: widget.tamanho,
          variante: _animado ? widget.variante : VarianteOrbe.parado,
          cor: DefaultTextStyle.of(context).style.color ?? Theme.of(context).colorScheme.onSurface,
        ),
      ),
    );
    final rotulo = widget.rotulo;
    return rotulo == null
        ? ExcludeSemantics(child: desenho)
        : Semantics(
            label: rotulo,
            liveRegion: true,
            child: ExcludeSemantics(child: desenho),
          );
  }
}

class _PintorOrbe extends CustomPainter {
  _PintorOrbe({required this.tempo, required this.tamanho, required this.variante, required this.cor})
    : super(repaint: tempo);

  final ValueNotifier<double> tempo;
  final TamanhoOrbe tamanho;
  final VarianteOrbe variante;
  final Color cor;

  @override
  void paint(Canvas canvas, Size size) {
    final tinta = Paint()..isAntiAlias = true;
    for (final p in projetarOrbe(tamanho, variante, tempo.value)) {
      tinta.color = cor.withValues(alpha: cor.a * p.opacidade);
      canvas.drawCircle(Offset(p.x, p.y), p.raio, tinta);
    }
  }

  @override
  bool shouldRepaint(_PintorOrbe antigo) =>
      antigo.tamanho != tamanho || antigo.variante != variante || antigo.cor != cor || antigo.tempo != tempo;
}
