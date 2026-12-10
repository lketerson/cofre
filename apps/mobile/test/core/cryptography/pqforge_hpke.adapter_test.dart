import 'dart:typed_data';

import 'package:cofre/core/cryptography/pqforge_hpke.adapter.dart';
import 'package:cofre/core/cryptography/servico_criptografia.interface.dart';
import 'package:cofre/core/cryptography/valor_secreto.util.dart';
import 'package:cofre/core/errors/app.exception.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../vetores.dart';

Uint8List _hex(Object? s) {
  final t = s! as String;
  return Uint8List.fromList([for (var i = 0; i < t.length; i += 2) int.parse(t.substring(i, i + 2), radix: 16)]);
}

void main() {
  const servico = PqforgeHpkeAdapter();
  final v = lerVetores('hpke-rfc9180');
  final destinatario = ParChavesHpke(chavePublica: _hex(v['pkRm']), chavePrivada: ValorSecreto(_hex(v['skRm'])));
  final enc = _hex(v['enc']);
  final info = _hex(v['info']);
  final cifrados = (v['encryptions']! as List).cast<Map<String, Object?>>();

  test('vetor oficial RFC 9180 (X25519/HKDF-SHA256/AES-256-GCM): abre a seq 0', () async {
    final e = cifrados.first;
    final pt = await servico.abrir(
      destinatario: destinatario,
      chaveEncapsulada: enc,
      info: info,
      aad: _hex(e['aad']),
      textoCifrado: _hex(e['ct']),
    );
    expect(pt, _hex(e['pt']));
  });

  test('vetor oficial: aad errado ou ct adulterado falham com ExcecaoCriptografia', () async {
    final e = cifrados.first;
    final ct = _hex(e['ct']);
    Future<Uint8List> abrir(Uint8List aad, Uint8List texto) =>
        servico.abrir(destinatario: destinatario, chaveEncapsulada: enc, info: info, aad: aad, textoCifrado: texto);
    await expectLater(abrir(_hex(cifrados[1]['aad']), ct), throwsA(isA<ExcecaoCriptografia>()));
    await expectLater(abrir(_hex(e['aad']), ct..[0] ^= 1), throwsA(isA<ExcecaoCriptografia>()));
  });

  test('ida e volta: selar e abrir; info diferente falha', () async {
    final par = await servico.gerarParChaves();
    final claro = Uint8List.fromList([1, 2, 3, 4]);
    final aad = Uint8List.fromList([9]);
    final env = await servico.selar(
      chavePublicaDestinatario: par.chavePublica,
      info: info,
      aad: aad,
      textoClaro: claro,
    );
    expect(
      await servico.abrir(
        destinatario: par,
        chaveEncapsulada: env.chaveEncapsulada,
        info: info,
        aad: aad,
        textoCifrado: env.textoCifrado,
      ),
      claro,
    );
    await expectLater(
      servico.abrir(
        destinatario: par,
        chaveEncapsulada: env.chaveEncapsulada,
        info: Uint8List(1),
        aad: aad,
        textoCifrado: env.textoCifrado,
      ),
      throwsA(isA<ExcecaoCriptografia>()),
    );
  });

  test('toString do par de chaves não vaza segredo', () {
    expect(destinatario.toString(), isNot(contains('497b')));
  });
}
