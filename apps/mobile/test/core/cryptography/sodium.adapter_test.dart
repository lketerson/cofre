import 'dart:typed_data';

import 'package:cofre/core/cryptography/sodium.adapter.dart';
import 'package:cofre/core/cryptography/valor_secreto.util.dart';
import 'package:cofre/core/errors/app.exception.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _hex(String h) =>
    Uint8List.fromList([for (var i = 0; i < h.length; i += 2) int.parse(h.substring(i, i + 2), radix: 16)]);

String _paraHex(Uint8List b) => b.map((e) => e.toRadixString(16).padLeft(2, '0')).join();

void main() {
  late CriptografiaBackupSodium cripto;
  setUpAll(() async => cripto = await CriptografiaBackupSodium.criar());

  // libsodium fixa paralelismo 1 e não expõe segredo/dados associados, então o vetor do RFC 9106 (p=4, com
  // segredo e AD) não é alcançável por ele. Estes vetores vêm de outra implementação (Argon2id do OpenSSL, via
  // `crypto.argon2Sync` do Node 24), com os mesmos parâmetros (p=1): confere o adapter contra um código independente.
  group('Argon2id (vetores de implementação independente)', () {
    final senha = Uint8List.fromList('senha-ficticia-de-teste'.codeUnits);
    final salt = _hex('000102030405060708090a0b0c0d0e0f');

    for (final (mem, iter, esperado) in [
      (32768, 2, '8ba4966e561980105c957a5f840704fc3fac2659afeebd8d2c508947d5e4fa1f'),
      (65536, 3, '342f707cda4aaa7da8390dee426939181950a39309a2a9c3f2ccc32d5f6ab7b8'),
    ]) {
      test('m=$mem KiB, t=$iter', () async {
        final chave = await cripto.derivarChave(senha: senha, salt: salt, memKiB: mem, iteracoes: iter);
        expect(chave.usar(_paraHex), esperado);
      });
    }
  });

  // draft-irtf-cfrg-xchacha-03, apêndice A.3.1.
  group('XChaCha20-Poly1305 (vetor do draft-irtf-cfrg-xchacha-03)', () {
    final chave = ValorSecreto(_hex('808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9f'));
    final nonce = _hex('404142434445464748494a4b4c4d4e4f5051525354555657');
    final ad = _hex('50515253c0c1c2c3c4c5c6c7');
    final claro = Uint8List.fromList(
      "Ladies and Gentlemen of the class of '99: If I could offer you only one tip for the future, sunscreen would be it."
          .codeUnits,
    );
    const cifrado =
        'bd6d179d3e83d43b9576579493c0e939572a1700252bfaccbed2902c21396cbb731c7f1b0b4aa6440bf3a82f4eda7e39ae64c6708c54c216cb96b72e1213b4522f8c9ba40db5d945b11b69b982c1bb9e3f3fac2bc369488f76b2383565d3fff921f9664c97637da9768812f615c68b13b52e'
        'c0875924c1c7987947deafd8780acf49';

    test('cifrar', () {
      expect(_paraHex(cripto.cifrar(chave: chave, nonce: nonce, dadosAssociados: ad, mensagem: claro)), cifrado);
    });

    test('decifrar', () {
      final r = cripto.decifrar(chave: chave, nonce: nonce, dadosAssociados: ad, cifrado: _hex(cifrado));
      expect(String.fromCharCodes(r), String.fromCharCodes(claro));
    });

    test('dado associado ou texto adulterado falha', () {
      final c = _hex(cifrado);
      expect(
        () =>
            cripto.decifrar(chave: chave, nonce: nonce, dadosAssociados: _hex('50515253c0c1c2c3c4c5c6c8'), cifrado: c),
        throwsA(isA<ExcecaoCriptografia>()),
      );
      c[3] ^= 1;
      expect(
        () => cripto.decifrar(chave: chave, nonce: nonce, dadosAssociados: ad, cifrado: c),
        throwsA(isA<ExcecaoCriptografia>()),
      );
    });
  });
}
