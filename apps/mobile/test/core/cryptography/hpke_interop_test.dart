import 'dart:typed_data';

import 'package:cofre/core/cryptography/pqforge_hpke.adapter.dart';
import 'package:cofre/core/cryptography/servico_criptografia.interface.dart';
import 'package:cofre/core/cryptography/valor_secreto.util.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../vetores.dart';

Uint8List _hex(Object? s) {
  final t = s! as String;
  return Uint8List.fromList([for (var i = 0; i < t.length; i += 2) int.parse(t.substring(i, i + 2), radix: 16)]);
}

void main() {
  const servico = PqforgeHpkeAdapter();
  // hpke-interop.json: selado pelo TS; hpke-interop-dart.json: selado pelo Dart (o TS o abre no teste dele).
  final casos = [
    for (final arquivo in ['hpke-interop', 'hpke-interop-dart'])
      ...(lerVetores(arquivo)['casos']! as List).cast<Map<String, Object?>>(),
  ];

  test('os arquivos trazem casos', () => expect(casos, isNotEmpty));

  for (final c in casos) {
    final destinatario = ParChavesHpke(
      chavePublica: _hex(c['chavePublica']),
      chavePrivada: ValorSecreto(_hex(c['chavePrivada'])),
    );

    test('abre selagem do TS: ${c['nome']}', () async {
      final pt = await servico.abrir(
        destinatario: destinatario,
        chaveEncapsulada: _hex(c['enc']),
        info: _hex(c['info']),
        aad: _hex(c['aad']),
        textoCifrado: _hex(c['ct']),
      );
      expect(pt, _hex(c['pt']));
    });

    // O TS abrirá este envelope no teste dele; aqui só garantimos que o Dart sela e reabre com as mesmas chaves.
    test('Dart sela para a chave pública do caso e reabre: ${c['nome']}', () async {
      final env = await servico.selar(
        chavePublicaDestinatario: _hex(c['chavePublica']),
        info: _hex(c['info']),
        aad: _hex(c['aad']),
        textoClaro: _hex(c['pt']),
      );
      final pt = await servico.abrir(
        destinatario: destinatario,
        chaveEncapsulada: env.chaveEncapsulada,
        info: _hex(c['info']),
        aad: _hex(c['aad']),
        textoCifrado: env.textoCifrado,
      );
      expect(pt, _hex(c['pt']));
    });
  }
}
