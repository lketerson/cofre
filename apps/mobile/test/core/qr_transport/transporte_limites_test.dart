import 'dart:math';
import 'dart:typed_data';

import 'package:cofre/core/errors/app.exception.dart';
import 'package:cofre/core/protocol/relogio.util.dart';
import 'package:cofre/core/qr_transport/codificador_fragmentos.util.dart';
import 'package:cofre/core/qr_transport/limites_transporte.model.dart';
import 'package:cofre/core/qr_transport/montador_fragmentos.util.dart';
import 'package:flutter_test/flutter_test.dart';

class _RelogioFalso implements Relogio {
  DateTime agora = DateTime.utc(2026, 12, 10, 12);
  @override
  DateTime agoraUtc() => agora;
}

Uint8List _bytes(int n, [int semente = 7]) => Uint8List.fromList(List.generate(n, (i) => (i * 31 + semente) & 0xFF));

String _causa(void Function() f) {
  try {
    f();
  } on ExcecaoProtocolo catch (e) {
    return e.causaSegura ?? '';
  }
  return 'nenhuma';
}

void main() {
  const id = 'a1b2c3d4';

  test('quadro conflitante (mesmo índice, carga diferente) e total inconsistente', () {
    final a = CodificadorFragmentos.codificar(_bytes(300), idTransferencia: id, tamanhoCarga: 100);
    final outro = CodificadorFragmentos.codificar(_bytes(300, 9), idTransferencia: id, tamanhoCarga: 100);
    final m = MontadorFragmentos()..adicionar(a[0]);
    expect(_causa(() => m.adicionar(outro[0])), isNot('nenhuma'));
    final total4 = CodificadorFragmentos.codificar(_bytes(400), idTransferencia: id, tamanhoCarga: 100);
    expect(_causa(() => m.adicionar(total4[1])), isNot('nenhuma'));
    expect(m.recebidos, 1);
  });

  test('versão desconhecida tem causa própria', () {
    final q = CodificadorFragmentos.codificar(_bytes(10), idTransferencia: id).single;
    expect(_causa(() => MontadorFragmentos().adicionar('CQ2${q.substring(3)}')), 'fragmento_versao');
    expect(_causa(() => MontadorFragmentos().adicionar('XX1.a')), 'fragmento_formato');
  });

  test('limites checados antes de alocar: envelope, quadros, carga, texto', () {
    expect(
      _causa(() => CodificadorFragmentos.codificar(Uint8List(1024 * 1024 + 1), idTransferencia: id)),
      'mensagem_grande',
    );
    const apertado = LimitesTransporte(envelopeMaximo: 1000, quadrosMaximo: 4, cargaMaxima: 100);
    expect(
      _causa(() => CodificadorFragmentos.codificar(_bytes(500), idTransferencia: id, limites: apertado)),
      'mensagem_grande',
    );
    expect(
      () => CodificadorFragmentos.codificar(_bytes(10), idTransferencia: id, tamanhoCarga: 501),
      throwsArgumentError,
    );
    // total declarado acima do limite do receptor é recusado sem alocar
    final q = CodificadorFragmentos.codificar(_bytes(10), idTransferencia: id).single;
    expect(_causa(() => MontadorFragmentos().adicionar(q.replaceFirst('.0.1.', '.0.4097.'))), 'fragmento_campos');
    expect(_causa(() => MontadorFragmentos().adicionar('CQ1.${'a' * 5000}')), 'fragmento_grande');
    // bytes acumulados passam do envelope do receptor
    const pequeno = LimitesTransporte(envelopeMaximo: 150, cargaMaxima: 100);
    final quadros = CodificadorFragmentos.codificar(_bytes(300), idTransferencia: id, tamanhoCarga: 100);
    final m = MontadorFragmentos(limites: pequeno)..adicionar(quadros[0]);
    expect(_causa(() => m.adicionar(quadros[1])), 'envelope_grande');
  });

  test('expiração: prazo de 5 min conta do primeiro quadro, pelo relógio injetado', () {
    final relogio = _RelogioFalso();
    final quadros = CodificadorFragmentos.codificar(_bytes(300), idTransferencia: id, tamanhoCarga: 100);
    final m = MontadorFragmentos(relogio: relogio)..adicionar(quadros[0]);
    relogio.agora = relogio.agora.add(const Duration(minutes: 5));
    expect(m.adicionar(quadros[1]), isTrue); // no limite ainda vale
    relogio.agora = relogio.agora.add(const Duration(seconds: 1));
    expect(m.expirado, isTrue);
    expect(_causa(() => m.adicionar(quadros[2])), 'transferencia_expirada');
  });

  test('fuzz do parser: só ExcecaoProtocolo, nunca outro erro', () {
    final r = Random(42);
    final base = CodificadorFragmentos.codificar(_bytes(300), idTransferencia: id, tamanhoCarga: 100);
    const alfabeto = 'CQ1.0123456789abcdefABCDEF-_=xyz ';
    for (var i = 0; i < 3000; i++) {
      String texto;
      if (i.isEven) {
        texto = String.fromCharCodes(
          List.generate(r.nextInt(120), (_) => alfabeto.codeUnitAt(r.nextInt(alfabeto.length))),
        );
      } else {
        final cs = base[r.nextInt(base.length)].codeUnits.toList();
        for (var k = 0; k <= r.nextInt(3); k++) {
          cs[r.nextInt(cs.length)] = alfabeto.codeUnitAt(r.nextInt(alfabeto.length));
        }
        texto = String.fromCharCodes(cs);
      }
      try {
        MontadorFragmentos().adicionar(texto);
      } on ExcecaoProtocolo {
        // esperado
      }
    }
  });

  // Canal com perda: cada volta da animação reenvia todos os quadros; cada um some com 30%.
  for (final creds in [1, 100, 1000]) {
    test('canal com perda recupera envelope de $creds credencial(is) fictícia(s)', () {
      final envelope = _bytes(creds * 300 + 64, creds); // ~300 B por credencial, já cifrado
      final quadros = CodificadorFragmentos.codificar(envelope, idTransferencia: id);
      expect(quadros.length, lessThanOrEqualTo(4096));
      final r = Random(creds);
      final m = MontadorFragmentos();
      var voltas = 0;
      while (!m.completo && voltas < 40) {
        voltas++;
        final volta = [...quadros]..shuffle(r);
        for (final q in volta) {
          if (r.nextDouble() < 0.3) continue;
          m.adicionar(q);
          if (r.nextDouble() < 0.1) m.adicionar(q); // duplicata
        }
      }
      expect(m.completo, isTrue);
      expect(m.montar(), envelope);
    });
  }
}
