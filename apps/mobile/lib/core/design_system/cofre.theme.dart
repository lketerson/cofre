import 'package:material_ui/material_ui.dart';

/// Espelho dos tokens de packages/design-system/tokens.css (tema claro e escuro).
abstract final class CoresCofre {
  static const fundoClaro = Color(0xFFF3F4F6);
  static const textoClaro = Color(0xFF111214);
  static const fundoEscuro = Color(0xFF050506);
  static const textoEscuro = Color(0xFFEDEDEE);
}

abstract final class TemaCofre {
  static ThemeData claro() => _tema(Brightness.light, CoresCofre.fundoClaro, CoresCofre.textoClaro);
  static ThemeData escuro() => _tema(Brightness.dark, CoresCofre.fundoEscuro, CoresCofre.textoEscuro);

  static ThemeData _tema(Brightness brilho, Color fundo, Color texto) => ThemeData(
    brightness: brilho,
    scaffoldBackgroundColor: fundo,
    colorScheme: ColorScheme.fromSeed(seedColor: texto, brightness: brilho, surface: fundo),
  );
}
