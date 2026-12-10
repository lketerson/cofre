import 'package:cofre/core/errors/app.exception.dart';
import 'package:cofre/core/http/dio.adapter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('recusa url base sem https', () {
    expect(
      () => ClienteHttpDio(urlBase: Uri.parse('http://exemplo.convex.site')),
      throwsA(isA<ExcecaoDestinoNaoPermitido>()),
    );
    expect(() => ClienteHttpDio(urlBase: Uri.parse('')), throwsA(isA<ExcecaoDestinoNaoPermitido>()));
  });

  test('aceita url base https', () {
    expect(ClienteHttpDio(urlBase: Uri.parse('https://exemplo.convex.site')), isA<ClienteHttpDio>());
  });
}
