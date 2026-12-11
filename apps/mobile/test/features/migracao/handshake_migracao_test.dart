import 'dart:convert';
import 'dart:typed_data';

import 'package:cofre/core/cryptography/fonte_aleatoria.util.dart';
import 'package:cofre/core/cryptography/servico_criptografia.interface.dart';
import 'package:cofre/core/cryptography/sodium.adapter.dart';
import 'package:cofre/core/cryptography/valor_secreto.util.dart';
import 'package:cofre/core/errors/app.exception.dart';
import 'package:cofre/core/http/cliente.http.interface.dart';
import 'package:cofre/core/protocol/relogio.util.dart';
import 'package:cofre/core/qr_transport/codificador_fragmentos.util.dart';
import 'package:cofre/features/migracao/domain/entities/mensagens_handshake.entity.dart';
import 'package:cofre/features/migracao/domain/services/codec_handshake.util.dart';
import 'package:cofre/features/migracao/domain/services/contexto_handshake.util.dart';
import 'package:cofre/features/migracao/domain/services/handshake_migracao.interface.dart';
import 'package:cofre/features/migracao/domain/services/handshake_migracao.service.dart';
import 'package:flutter_test/flutter_test.dart';

/// HPKE de mentira: sem cifra, mas amarra o texto ao `info` e à chave pública, como o HPKE de verdade.
final class _HpkeFalso implements ServicoCriptografiaInterface {
  int _n = 0;

  @override
  Future<ParChavesHpke> gerarParChaves() async {
    final pub = Uint8List.fromList(List.filled(32, ++_n));
    return ParChavesHpke(chavePublica: pub, chavePrivada: ValorSecreto(Uint8List.fromList(pub)));
  }

  @override
  Future<EnvelopeSelado> selar({
    required Uint8List chavePublicaDestinatario,
    required Uint8List info,
    required Uint8List textoClaro,
  }) async => EnvelopeSelado(
    chaveEncapsulada: Uint8List.fromList(chavePublicaDestinatario),
    textoCifrado: Uint8List.fromList([...textoClaro, ...info]),
  );

  @override
  Future<Uint8List> abrir({
    required ParChavesHpke destinatario,
    required Uint8List chaveEncapsulada,
    required Uint8List info,
    required Uint8List textoCifrado,
  }) async {
    final fim = textoCifrado.length - info.length;
    final infoOk =
        fim >= 0 &&
        utf8.decode(textoCifrado.sublist(fim), allowMalformed: true) == utf8.decode(info, allowMalformed: true);
    if (!infoOk || chaveEncapsulada.toString() != destinatario.chavePublica.toString()) {
      throw const ExcecaoCriptografia(causaSegura: 'hpke');
    }
    return Uint8List.fromList(textoCifrado.sublist(0, fim));
  }
}

final class _FonteFixa implements FonteAleatoria {
  _FonteFixa(this._semente);
  int _semente;

  @override
  Uint8List bytes(int quantidade) {
    final r = Uint8List.fromList(List.generate(quantidade, (i) => (_semente + i) & 0xff));
    _semente += 7;
    return r;
  }
}

final class _Relogio implements Relogio {
  _Relogio(this.agora);
  DateTime agora;

  @override
  DateTime agoraUtc() => agora;
}

final class _HttpProibido implements ClienteHttpInterface {
  int chamadas = 0;

  @override
  Future<RespostaHttp<T>> requisitar<T>(RequisicaoHttp requisicao, {required T Function(Object?) decodificar}) {
    chamadas++;
    throw StateError('rede proibida durante a migração óptica');
  }
}

Uint8List _hex(String h) =>
    Uint8List.fromList([for (var i = 0; i < h.length; i += 2) int.parse(h.substring(i, i + 2), radix: 16)]);

void main() {
  late HashBlake2bSodium hash;
  late _Relogio relogio;
  late _HttpProibido http;

  setUpAll(() async => hash = await HashBlake2bSodium.criar());
  setUp(() {
    relogio = _Relogio(DateTime.utc(2026, 12, 10, 12));
    http = _HttpProibido();
  });

  HandshakeMigracao nova(int semente, {RegistroTransferencias? registro}) => HandshakeMigracao(
    criptografia: _HpkeFalso(),
    hash: hash,
    fonte: _FonteFixa(semente),
    relogio: relogio,
    registro: registro,
  );

  Future<(HandshakeMigracao, HandshakeMigracao)> ateCodigo({RegistroTransferencias? registro}) async {
    final receptor = nova(1);
    final emissor = nova(100, registro: registro);
    await receptor.iniciarComoReceptor();
    await emissor.iniciarComoEmissor();
    await emissor.receberPedido(receptor.textoQr!);
    await receptor.receberResposta(emissor.textoQr!);
    return (receptor, emissor);
  }

  group('BLAKE2b-256', () {
    test('vetor conhecido da entrada vazia', () {
      expect(hash.blake2b256(Uint8List(0)), _hex('0e5751c026e543b2e8ab2eb06099daa1d1e5df47778f7787faab45cdf12fe3a8'));
    });
  });

  group('código de confirmação', () {
    test('vetores fixos (regressão; hash validado pelo vetor acima)', () {
      final h = Uint8List.fromList(List.generate(32, (i) => i));
      final n = Uint8List.fromList(List.generate(32, (i) => 255 - i));
      final c = ContextoHandshake.codigo(hash, h, n);
      expect(c, matches(RegExp(r'^\d{6}$')));
      expect(ContextoHandshake.codigo(hash, h, n), c);
      n[0] ^= 1;
      expect(ContextoHandshake.codigo(hash, h, n), isNot(c));
    });

    test('mesmo código nos dois lados, e preserva zeros à esquerda', () async {
      final (r, e) = await ateCodigo();
      final cr = (r.estado as CodigoParaConferir).codigo;
      final ce = (e.estado as CodigoParaConferir).codigo;
      expect(cr, ce);
      expect(cr, hasLength(6));
    });
  });

  group('pedido e resposta inválidos', () {
    late String pedido;
    setUp(() async {
      final r = nova(1);
      await r.iniciarComoReceptor();
      pedido = r.textoQr!;
    });

    Future<void> recusa(String texto, [String? causa]) async {
      final e = nova(100);
      await e.iniciarComoEmissor();
      await expectLater(
        e.receberPedido(texto),
        throwsA(isA<ExcecaoApp>().having((x) => x.causaSegura, 'causa', causa ?? anything)),
      );
      expect(e.estado, isA<AguardandoPedido>());
    }

    test('lixo, tamanho, versão, tipo, campo extra e forma não canônica', () async {
      await recusa('nao é json');
      await recusa('x' * 2000, 'tamanho');
      await recusa(pedido.replaceFirst('"version":1', '"version":2'), 'versao');
      await recusa(pedido.replaceFirst('vault_transfer_request', 'outro'), 'tipo');
      await recusa(pedido.replaceFirst('}', ',"extra":1}'), 'campos');
      await recusa(pedido.replaceFirst('"version":1,', '"version": 1,'), 'nao_canonico');
      await recusa(pedido.replaceFirst('["CQ1"]', '["CQ9"]'), 'formato_nao_suportado');
    });

    test('chave de tamanho errado', () async {
      final j = jsonDecode(pedido) as Map<String, Object?>;
      j['receiverPublicKey'] = 'AAAA';
      await recusa(jsonEncode(j));
    });

    test('resposta com campos inválidos', () async {
      final r = nova(1);
      await r.iniciarComoReceptor();
      for (final ruim in [
        '{}',
        '[]',
        '{"version":1,"type":"vault_transfer_nonce","transferId":"AA","nonceEmissor":"AA"}',
      ]) {
        await expectLater(r.receberResposta(ruim), throwsA(isA<ExcecaoApp>()));
      }
      expect(r.estado, isA<AguardandoResposta>());
    });
  });

  group('prazo', () {
    test('emissor recusa pedido expirado e encerra', () async {
      final r = nova(1);
      await r.iniciarComoReceptor();
      relogio.agora = relogio.agora.add(const Duration(minutes: 6));
      final e = nova(100);
      await e.iniciarComoEmissor();
      await expectLater(e.receberPedido(r.textoQr!), throwsA(isA<ExcecaoProtocolo>()));
      expect((e.estado as HandshakeEncerrado).motivo, MotivoEncerramento.expirado);
    });

    test('emissor recusa pedido com prazo além de 7 min do relógio dele', () async {
      final r = nova(1);
      await r.iniciarComoReceptor();
      relogio.agora = relogio.agora.subtract(const Duration(minutes: 3));
      final e = nova(100);
      await e.iniciarComoEmissor();
      await expectLater(
        e.receberPedido(r.textoQr!),
        throwsA(isA<ExcecaoProtocolo>().having((x) => x.causaSegura, 'causa', 'pedido_muito_longo')),
      );
    });

    test('sessão expira por relógio próprio e descarta tudo', () async {
      final (r, e) = await ateCodigo();
      e.confirmarCodigo();
      final quadros = await e.selar(Uint8List.fromList([1, 2, 3]));
      relogio.agora = relogio.agora.add(const Duration(minutes: 6));
      expect(() => r.adicionarQuadro(quadros.first), throwsA(isA<ExcecaoProtocolo>()));
      expect((r.estado as HandshakeEncerrado).motivo, MotivoEncerramento.expirado);
    });
  });

  group('fluxo completo', () {
    test('sem rede, com confirmação do código antes de selar', () async {
      final (r, e) = await ateCodigo();
      await expectLater(e.selar(Uint8List(1)), throwsA(isA<ExcecaoProtocolo>()), reason: 'sem confirmar o código');
      e.confirmarCodigo();
      final claro = Uint8List.fromList(utf8.encode('{"credenciais":[]}'));
      final quadros = await e.selar(claro);
      expect(e.estado, isA<HandshakeConcluido>());
      for (final q in quadros) {
        r.adicionarQuadro(q);
      }
      expect(r.estado, isA<RecebendoQuadros>());
      expect(await r.abrirEnvelope(), claro);
      expect(r.estado, isA<HandshakeConcluido>());
      expect(r.textoQr, isNull);
      expect(http.chamadas, 0);
    });

    test('muitos quadros (carga grande) chegam em ordem inversa', () async {
      final (r, e) = await ateCodigo();
      e.confirmarCodigo();
      final claro = Uint8List.fromList(List.generate(20000, (i) => i & 0xff));
      final quadros = await e.selar(claro);
      expect(quadros.length, greaterThan(10));
      for (final q in quadros.reversed) {
        r.adicionarQuadro(q);
      }
      expect(await r.abrirEnvelope(), claro);
    });

    test('estados chegam pelo stream, sem segredo neles', () async {
      final r = nova(1);
      final vistos = <EstadoHandshake>[];
      final sub = r.estados.listen(vistos.add);
      await r.iniciarComoReceptor();
      r.cancelar();
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();
      expect(vistos.map((s) => s.runtimeType), [AguardandoResposta, HandshakeEncerrado]);
    });
  });

  group('adversário', () {
    test('código divergente: cancelar descarta chaves e nada mais funciona', () async {
      final (r, e) = await ateCodigo();
      e.cancelar(motivo: MotivoEncerramento.codigoDivergente);
      expect((e.estado as HandshakeEncerrado).motivo, MotivoEncerramento.codigoDivergente);
      expect(e.textoQr, isNull);
      expect(e.confirmarCodigo, throwsA(isA<ExcecaoProtocolo>()));
      r.cancelar();
      await expectLater(r.abrirEnvelope(), throwsA(isA<ExcecaoProtocolo>()));
    });

    test('info errado: envelope selado para outro contexto não abre', () async {
      final (r, e) = await ateCodigo();
      e.confirmarCodigo();
      final quadros = await e.selar(Uint8List.fromList([9, 9, 9]));
      // Outra sessão completa, com chave e nonce próprios, mas a mesma chave pública esperada pelo receptor 'r'.
      final r2 = nova(70);
      await r2.iniciarComoReceptor();
      final e2 = nova(50);
      await e2.iniciarComoEmissor();
      await e2.receberPedido(r2.textoQr!);
      await r2.receberResposta(e2.textoQr!);
      e2.confirmarCodigo();
      final quadros2 = await e2.selar(Uint8List.fromList([1]));
      for (final q in quadros2) {
        expect(() => r.adicionarQuadro(q), throwsA(isA<ExcecaoProtocolo>()), reason: 'id de outra transferência');
      }
      expect(r.estado, isA<CodigoParaConferir>());
      for (final q in quadros) {
        r.adicionarQuadro(q);
      }
      expect(await r.abrirEnvelope(), [9, 9, 9]);
    });

    test('envelope com info trocado falha ao abrir e encerra a sessão', () async {
      final (r, e) = await ateCodigo();
      e.confirmarCodigo();
      final quadros = await e.selar(Uint8List.fromList([5]));
      // Reconstrói o envelope com texto cifrado amarrado a outro info.
      final cripto = _HpkeFalso();
      final par = await cripto.gerarParChaves();
      final errado = await cripto.selar(
        chavePublicaDestinatario: par.chavePublica,
        info: Uint8List.fromList([1, 2, 3]),
        textoClaro: Uint8List.fromList([5]),
      );
      expect(quadros, isNotEmpty);
      final idHex = RegExp(r'^CQ1\.([0-9a-f]+)\.').firstMatch(quadros.first)!.group(1)!;
      final quadrosErrados = CodificadorFragmentos.codificar(
        Uint8List.fromList([...errado.chaveEncapsulada, ...errado.textoCifrado]),
        idTransferencia: idHex,
      );
      for (final q in quadrosErrados) {
        r.adicionarQuadro(q);
      }
      await expectLater(r.abrirEnvelope(), throwsA(isA<ExcecaoCriptografia>()));
      expect((r.estado as HandshakeEncerrado).motivo, MotivoEncerramento.falhou);
    });

    test('replay: pedido repetido e reuso depois de concluir', () async {
      final registro = RegistroTransferencias();
      final (r, e) = await ateCodigo(registro: registro);
      final pedido = r.textoQr;
      final resposta = e.textoQr!;
      expect(pedido, isNull, reason: 'receptor já passou do pedido');
      e.confirmarCodigo();
      final quadros = await e.selar(Uint8List.fromList([1]));
      for (final q in quadros) {
        r.adicionarQuadro(q);
      }
      await r.abrirEnvelope();
      expect(() => r.adicionarQuadro(quadros.first), throwsA(isA<ExcecaoProtocolo>()));
      await expectLater(r.receberResposta(resposta), throwsA(isA<ExcecaoProtocolo>()));
      await expectLater(r.abrirEnvelope(), throwsA(isA<ExcecaoProtocolo>()));

      // Mesmo pedido de novo, noutro emissor do mesmo processo: recusado.
      final r3 = nova(60);
      await r3.iniciarComoReceptor();
      final e3 = nova(100, registro: registro);
      await e3.iniciarComoEmissor();
      await e3.receberPedido(r3.textoQr!);
      final e4 = nova(101, registro: registro);
      await e4.iniciarComoEmissor();
      await expectLater(
        e4.receberPedido(r3.textoQr!),
        throwsA(isA<ExcecaoProtocolo>().having((x) => x.causaSegura, 'causa', 'transferencia_repetida')),
      );
    });

    test('resposta de outra sessão é recusada', () async {
      final (_, e) = await ateCodigo();
      final r2 = nova(40);
      await r2.iniciarComoReceptor();
      await expectLater(
        r2.receberResposta(e.textoQr!),
        throwsA(isA<ExcecaoProtocolo>().having((x) => x.causaSegura, 'causa', 'outra_sessao')),
      );
      expect(r2.estado, isA<AguardandoResposta>());
    });

    test('papel errado e uso fora de ordem', () async {
      final r = nova(1);
      await expectLater(r.receberPedido('{}'), throwsA(isA<ExcecaoProtocolo>()));
      await r.iniciarComoReceptor();
      await expectLater(r.iniciarComoEmissor(), throwsA(isA<ExcecaoProtocolo>()));
      expect(r.confirmarCodigo, throwsA(isA<ExcecaoProtocolo>()));
      await expectLater(r.abrirEnvelope(), throwsA(isA<ExcecaoProtocolo>()));
    });
  });

  test('codec: ida e volta e forma canônica', () {
    final pedido = CodecHandshake.lerPedido(
      CodecHandshake.codificarPedido(
        PedidoTransferencia(
          idTransferencia: Uint8List(16),
          chavePublicaReceptor: Uint8List(32),
          formatosSuportados: const ['CQ1'],
          expiraEmMs: 1790000000000,
        ),
      ),
    );
    expect(pedido.formatosSuportados, ['CQ1']);
    expect(pedido.expiraEmMs, 1790000000000);
  });
}
