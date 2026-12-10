import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:cofre/core/cryptography/hpke_nativo.adapter.dart';

String _hex(List<int> b) =>
    b.map((e) => e.toRadixString(16).padLeft(2, '0')).join();

/// Gera hpke-interop-dart.json pelo caminho real: Dart -> MethodChannel -> Kotlin/Tink (aparelho).
/// Só chaves geradas na hora e dados fictícios. A saída sai entre marcadores no log.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('gera hpke-interop-dart', (_) async {
    const hpke = HpkeNativoAdapter();
    const casos = [
      (
        'login_request',
        'cofre/login/v1|sessao-ficticia-0002',
        '{"challenge":"desafio-ficticio-42"}',
      ),
      ('pt_acentuado', 'cofre/login/v1', 'dado fictício acentuado: ação'),
      ('pt_vazio', 'cofre/teste', ''),
    ];
    final saida = <Map<String, Object?>>[];
    for (final (nome, info, pt) in casos) {
      final par = await hpke.gerarParChaves();
      final infoB = Uint8List.fromList(utf8.encode(info));
      final ptB = Uint8List.fromList(utf8.encode(pt));
      final env = await hpke.selar(
        chavePublicaDestinatario: par.chavePublica,
        info: infoB,
        textoClaro: ptB,
      );
      final aberto = await hpke.abrir(
        destinatario: par,
        chaveEncapsulada: env.chaveEncapsulada,
        info: infoB,
        textoCifrado: env.textoCifrado,
      );
      expect(aberto, ptB);
      saida.add({
        'nome': nome,
        'chavePrivada': par.chavePrivada.usar(_hex),
        'chavePublica': _hex(par.chavePublica),
        'info': _hex(infoB),
        'pt': _hex(ptB),
        'enc': _hex(env.chaveEncapsulada),
        'ct': _hex(env.textoCifrado),
      });
    }
    final json = const JsonEncoder.withIndent('  ').convert({
      'descricao': 'Selagens feitas pelo nativo do Android (Tink) pelo canal cofre/hpke, no aparelho, para o TS abrir: RFC 9180 base, kem 0x0020 / kdf 0x0001 / aead 0x0002. Chaves de teste geradas, dados fictícios. Valores em hex; o TS abre (chavePrivada, enc, ct, info; aad sempre vazio) e confere pt.',
      'suite': {'mode': 0, 'kem_id': 32, 'kdf_id': 1, 'aead_id': 2},
      'casos': saida,
    });
    // ignore: avoid_print
    print('VETORES_INICIO\n$json\nVETORES_FIM');
  });
}
