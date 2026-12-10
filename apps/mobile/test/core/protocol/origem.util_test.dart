import 'package:cofre/core/protocol/origem.util.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../vetores.dart';

void main() {
  final vetores = lerVetores('origem');

  for (final caso in (vetores['casos']! as List).cast<Map<String, Object?>>()) {
    final esperado = caso['idna'] == true ? null : caso['esperado'];
    test('normalizar ${caso['entrada']}', () {
      expect(NormalizadorOrigem.normalizar(caso['entrada']! as String), esperado);
    });
  }

  for (final caso in (vetores['comparacoes']! as List).cast<Map<String, Object?>>()) {
    test('mesmaOrigem ${caso['a']} x ${caso['b']}', () {
      expect(NormalizadorOrigem.mesmaOrigem(caso['a']! as String, caso['b']! as String), caso['iguais']);
    });
  }
}
