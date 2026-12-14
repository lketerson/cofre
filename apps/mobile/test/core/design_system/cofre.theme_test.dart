import 'package:cofre/core/design_system/cofre.theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final (nome, tema, cores) in [
    ('claro', TemaCofre.claro(), CoresCofre.claro),
    ('escuro', TemaCofre.escuro(), CoresCofre.escuro),
  ]) {
    test('tema $nome traz tokens e estilos de componentes', () {
      expect(tema.extension<CoresCofre>(), cores);
      expect(tema.extension<MedidasCofre>(), isNotNull);
      expect(tema.scaffoldBackgroundColor, cores.fundo);
      expect(tema.colorScheme.primary, cores.destaque);
      expect(tema.textTheme.bodyMedium?.color, cores.texto);
      expect(tema.inputDecorationTheme.fillColor, cores.superficie);
      expect(tema.textTheme.bodyMedium?.fontFamily, 'Geist');
      expect(tema.cardTheme.color, cores.superficie);
      for (final estilo in [
        tema.filledButtonTheme.style,
        tema.outlinedButtonTheme.style,
        tema.textButtonTheme.style,
        tema.elevatedButtonTheme.style,
      ]) {
        expect(estilo, isNotNull);
      }
    });
  }

  testWidgets('context.cores segue o brilho do tema ativo', (tester) async {
    late CoresCofre lidas;
    await tester.pumpWidget(
      MaterialApp(
        theme: TemaCofre.claro(),
        darkTheme: TemaCofre.escuro(),
        themeMode: ThemeMode.dark,
        home: Builder(
          builder: (context) {
            lidas = context.cores;
            return const SizedBox();
          },
        ),
      ),
    );
    expect(lidas, CoresCofre.escuro);
  });
}
