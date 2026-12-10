/// CRC-32 (IEEE 802.3). Detecta erro de leitura do QR; não é autenticação.
abstract final class Crc32 {
  static final List<int> _tabela = List.generate(256, (n) {
    var c = n;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
    }
    return c;
  });

  static int calcular(List<int> bytes) {
    var c = 0xFFFFFFFF;
    for (final b in bytes) {
      c = _tabela[(c ^ b) & 0xFF] ^ (c >> 8);
    }
    return (c ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  }
}
