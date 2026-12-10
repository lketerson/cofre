import 'dart:convert';
import 'dart:typed_data';

import 'package:cofre/core/errors/app.failure.dart';
import 'package:cofre/features/credenciais/domain/services/codec_credenciais_json.util.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _cred(String id) => {
  'id': id,
  'nome': 'Conta fictícia $id',
  'origensPermitidas': ['https://exemplo.test'],
  'campos': [
    {'id': 's', 'tipo': 'senha', 'rotulo': 'Senha', 'segredo': base64Encode(utf8.encode('segredo-ficticio'))},
  ],
  'criadoEm': '2026-01-02T00:00:00Z',
  'atualizadoEm': '2026-02-03T00:00:00Z',
};

Uint8List _arquivo(List<Map<String, Object?>> creds) =>
    Uint8List.fromList(utf8.encode(jsonEncode({'schemaVersion': 1, 'credenciais': creds})));

void main() {
  test('aceita ids distintos', () {
    expect(CodecCredenciaisJson.ler(_arquivo([_cred('a'), _cred('b')])).length, 2);
  });

  test('recusa o arquivo inteiro quando um id de credencial se repete', () {
    expect(
      () => CodecCredenciaisJson.ler(_arquivo([_cred('a'), _cred('b'), _cred('a')])),
      throwsA(isA<FalhaBackup>().having((f) => f.motivo, 'motivo', MotivoFalhaBackup.arquivoInvalido)),
    );
  });
}
