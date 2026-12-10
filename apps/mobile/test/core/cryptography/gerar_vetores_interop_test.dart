import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cofre/core/cryptography/pqforge_hpke.adapter.dart';
import 'package:flutter_test/flutter_test.dart';

String _hex(List<int> b) => b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();

Uint8List _t(String s) => Uint8List.fromList(utf8.encode(s));

void main() {
  // Regenera o arquivo (chaves de teste geradas na hora, dados fictícios): GERAR_VETORES=1 flutter test <este arquivo>
  test('gera hpke-interop-dart.json', () async {
    const servico = PqforgeHpkeAdapter();
    const entradas = [
      (
        nome: 'login_request',
        info: 'cofre/login/v1',
        aad: 'sessao-ficticia-0002',
        pt: '{"challenge":"desafio-ficticio-42"}',
      ),
      (nome: 'aad_vazio', info: 'cofre/login/v1', aad: '', pt: 'dado fictício acentuado: ação'),
      (nome: 'pt_vazio', info: 'cofre/teste', aad: 'x', pt: ''),
    ];
    final casos = <Map<String, String>>[];
    for (final e in entradas) {
      final par = await servico.gerarParChaves();
      final env = await servico.selar(
        chavePublicaDestinatario: par.chavePublica,
        info: _t(e.info),
        aad: _t(e.aad),
        textoClaro: _t(e.pt),
      );
      casos.add({
        'nome': e.nome,
        'chavePrivada': par.chavePrivada.usar(_hex),
        'chavePublica': _hex(par.chavePublica),
        'info': _hex(_t(e.info)),
        'aad': _hex(_t(e.aad)),
        'pt': _hex(_t(e.pt)),
        'enc': _hex(env.chaveEncapsulada),
        'ct': _hex(env.textoCifrado),
      });
    }
    final arquivo = {
      'descricao':
          'Selagens feitas pelo Dart (pqforge) para o TS abrir: RFC 9180 base, kem 0x0020 / kdf 0x0001 / aead 0x0002. '
          'Chaves de teste geradas, dados fictícios. Valores em hex; o TS abre (chavePrivada, enc, ct, info, aad) e confere pt.',
      'suite': {'mode': 0, 'kem_id': 32, 'kdf_id': 1, 'aead_id': 2},
      'casos': casos,
    };
    File('../../packages/protocol/vetores/hpke-interop-dart.json')
        .writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(arquivo)}\n');
  }, skip: Platform.environment['GERAR_VETORES'] == null ? 'defina GERAR_VETORES=1 para regenerar' : false);
}
