import '../cryptography/fonte_aleatoria.util.dart';

/// UUID v4 (RFC 9562) a partir do CSPRNG injetado; nunca de Random comum.
abstract final class GeradorUuid {
  static String v4(FonteAleatoria fonte) {
    final b = fonte.bytes(16);
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((e) => e.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }
}
