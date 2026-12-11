import 'package:flutter/services.dart';

/// Valores vindos de `--dart-define-from-file=../../.env.<flavor>.local`.
abstract final class ConfiguracaoAmbiente {
  static const urlRelay = String.fromEnvironment('CONVEX_SITE_URL');

  /// `dev` ou `prod`, conforme `--flavor`.
  static String get flavor => appFlavor ?? 'dev';

  /// Gate das telas provisórias (ADR-029): comparação estrita; sem flavor (null) ou outro valor, não é dev.
  static bool flavorEhDev(String? flavor) => flavor == 'dev';

  static bool get ehDev => flavorEhDev(appFlavor);
}
