import 'package:cofre/core/design_system/cofre.theme.dart';
import 'package:cofre/core/design_system/orbe.widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('projeção fica dentro do orbe, com opacidade válida', () {
    for (final tamanho in TamanhoOrbe.values) {
      for (final variante in VarianteOrbe.values) {
        for (final t in [0.0, 1.3, 7.9]) {
          final pontos = projetarOrbe(tamanho, variante, t);
          expect(pontos, isNotEmpty);
          expect(pontos.length, lessThanOrEqualTo(tamanho.pontos));
          for (final p in pontos) {
            expect(p.x, inInclusiveRange(0, tamanho.px));
            expect(p.y, inInclusiveRange(0, tamanho.px));
            expect(p.opacidade, inInclusiveRange(0, 1));
            expect(p.raio, greaterThanOrEqualTo(0.35));
          }
        }
      }
    }
  });

  test('orbe parado não depende do tempo', () {
    expect(
      projetarOrbe(TamanhoOrbe.medio, VarianteOrbe.parado, 0),
      projetarOrbe(TamanhoOrbe.medio, VarianteOrbe.parado, 42),
    );
    expect(
      projetarOrbe(TamanhoOrbe.medio, VarianteOrbe.trabalhando, 0),
      isNot(projetarOrbe(TamanhoOrbe.medio, VarianteOrbe.trabalhando, 2)),
    );
  });

  Widget app(Widget filho, {bool semAnimacao = false}) => MaterialApp(
    theme: TemaCofre.escuro(),
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: semAnimacao),
      child: Scaffold(body: Center(child: filho)),
    ),
  );

  testWidgets('com animações desligadas o orbe fica parado e assenta', (tester) async {
    await tester.pumpWidget(
      app(const Orbe(variante: VarianteOrbe.trabalhando, rotulo: 'Carregando'), semAnimacao: true),
    );
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Carregando'), findsOneWidget);
  });

  testWidgets('animado, troca para parado e assenta', (tester) async {
    await tester.pumpWidget(app(const Orbe(variante: VarianteOrbe.procurando)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(app(const Orbe()));
    await tester.pumpAndSettle();
  });
}
