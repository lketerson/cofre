import 'package:cofre/core/errors/app.exception.dart';
import 'package:cofre/core/protocol/base64_url.util.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../vetores.dart';

List<int> _hex(String hex) => [for (var i = 0; i < hex.length; i += 2) int.parse(hex.substring(i, i + 2), radix: 16)];

void main() {
  final vetores = lerVetores('base64url');

  for (final caso in (vetores['codificar']! as List).cast<Map<String, Object?>>()) {
    test('ida e volta ${caso['texto']}', () {
      final bytes = _hex(caso['hex']! as String);
      expect(CodecBase64Url.codificar(bytes), caso['texto']);
      expect(CodecBase64Url.decodificar(caso['texto']! as String), bytes);
    });
  }

  for (final texto in (vetores['recusar']! as List).cast<String>()) {
    test('recusa ${texto.replaceAll('\n', r'\n')}', () {
      expect(() => CodecBase64Url.decodificar(texto), throwsA(isA<ExcecaoDecodificacao>()));
    });
  }

  test('recusa acima do limite de tamanho', () {
    final texto = CodecBase64Url.codificar(List.filled(17, 1));
    expect(CodecBase64Url.decodificar(texto, tamanhoMaximo: 17), hasLength(17));
    expect(() => CodecBase64Url.decodificar(texto, tamanhoMaximo: 16), throwsA(isA<ExcecaoDecodificacao>()));
  });
}
