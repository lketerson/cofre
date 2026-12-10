import 'dart:convert';
import 'dart:typed_data';

import '../errors/app.exception.dart';

/// Base64url sem padding (RFC 4648 §5), canônico: só aceita a forma que ele mesmo produziria.
abstract final class CodecBase64Url {
  static const tamanhoMaximoPadrao = 64 * 1024;
  static final _alfabeto = RegExp(r'^[A-Za-z0-9_-]*$');

  static String codificar(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

  /// Lança [ExcecaoDecodificacao] para alfabeto, padding, bits finais não canônicos ou tamanho acima do limite.
  static Uint8List decodificar(String texto, {int tamanhoMaximo = tamanhoMaximoPadrao}) {
    if (texto.length > (tamanhoMaximo * 4 + 2) ~/ 3 || !_alfabeto.hasMatch(texto) || texto.length % 4 == 1) {
      throw const ExcecaoDecodificacao();
    }
    final Uint8List bytes;
    try {
      bytes = base64Url.decode(texto.padRight((texto.length + 3) & ~3, '='));
    } on FormatException {
      throw const ExcecaoDecodificacao();
    }
    if (bytes.length > tamanhoMaximo || codificar(bytes) != texto) throw const ExcecaoDecodificacao();
    return bytes;
  }
}
