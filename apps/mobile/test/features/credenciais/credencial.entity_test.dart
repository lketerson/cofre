import 'package:cofre/features/credenciais/domain/entities/credencial.entity.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio.fake.dart';

void main() {
  test('toString de campo e credencial não vaza o segredo', () {
    final campo = campoFicticio(valor: 'SEGREDO-FICTICIO');
    final cred = Credencial(
      id: 'x',
      nome: 'Banco',
      origensPermitidas: const ['https://a.com'],
      campos: [campo],
      criadoEm: DateTime.utc(2026),
      atualizadoEm: DateTime.utc(2026),
    );
    expect(campo.toString(), isNot(contains('SEGREDO')));
    expect(cred.toString(), isNot(contains('SEGREDO')));
    expect(cred.props.toString(), isNot(contains('SEGREDO')));
  });

  test('igualdade de campo ignora o segredo', () {
    expect(campoFicticio(valor: 'a'), campoFicticio(valor: 'b'));
  });

  test('listas da credencial são imutáveis', () {
    final cred = Credencial(
      id: 'x',
      nome: 'n',
      origensPermitidas: ['https://a.com'],
      campos: [],
      criadoEm: DateTime.utc(2026),
      atualizadoEm: DateTime.utc(2026),
    );
    expect(() => cred.origensPermitidas.add('https://b.com'), throwsUnsupportedError);
  });
}
