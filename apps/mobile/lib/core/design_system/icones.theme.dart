import 'package:material_ui/material_ui.dart';

/// Ícones Phosphor Regular usados pelas telas, servidos pela fonte em `assets/fonts/Phosphor-Regular.ttf`.
///
/// O pacote `phosphor_flutter` estende `IconData`, que virou `final` no Flutter atual; por isso a fonte vem
/// direto e os códigos (de `phosphor_flutter` 2.1.0) ficam aqui. Ícone novo: copie o código de lá.
abstract final class IconesCofre {
  static const _familia = 'Phosphor';

  static const arrowLeft = IconData(0xe058, fontFamily: _familia, matchTextDirection: true);
  static const arrowsClockwise = IconData(0xe094, fontFamily: _familia);
  static const cameraSlash = IconData(0xe110, fontFamily: _familia);
  static const checkCircle = IconData(0xe184, fontFamily: _familia);
  static const copy = IconData(0xe1ca, fontFamily: _familia);
  static const eye = IconData(0xe220, fontFamily: _familia);
  static const eyeSlash = IconData(0xe224, fontFamily: _familia);
  static const fingerprint = IconData(0xe23e, fontFamily: _familia);
  static const globe = IconData(0xe288, fontFamily: _familia);
  static const key = IconData(0xe2d6, fontFamily: _familia);
  static const link = IconData(0xe2e2, fontFamily: _familia);
  static const lock = IconData(0xe2fa, fontFamily: _familia);
  static const lockSimple = IconData(0xe308, fontFamily: _familia);
  static const magnifyingGlass = IconData(0xe30c, fontFamily: _familia);
  static const plus = IconData(0xe3d4, fontFamily: _familia);
  static const qrCode = IconData(0xe3e6, fontFamily: _familia);
  static const trash = IconData(0xe4a6, fontFamily: _familia);
  static const warning = IconData(0xe4e0, fontFamily: _familia);
  static const warningCircle = IconData(0xe4e2, fontFamily: _familia);
  static const x = IconData(0xe4f6, fontFamily: _familia);
}
