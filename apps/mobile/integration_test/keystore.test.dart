import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:cofre/core/storage/flutter_secure_storage.adapter.dart';

/// Valida o Keystore no aparelho real: grava, lê, sobrescreve e apaga dado fictício.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('keystore: gravar, ler, apagar', (_) async {
    final armazenamento = ArmazenamentoSeguroFlutter();
    const chave = 'teste.keystore.ficticio';
    final valor = Uint8List.fromList(List<int>.generate(32, (i) => i));

    await armazenamento.excluir(chave);
    expect(await armazenamento.ler(chave), isNull);
    await armazenamento.gravar(chave, valor);
    expect(await armazenamento.ler(chave), valor);
    final novo = Uint8List.fromList([9, 9, 9]);
    await armazenamento.gravar(chave, novo);
    expect(await armazenamento.ler(chave), novo);
    await armazenamento.excluir(chave);
    expect(await armazenamento.ler(chave), isNull);
  });
}
