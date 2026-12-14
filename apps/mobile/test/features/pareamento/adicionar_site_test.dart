import 'dart:convert';
import 'dart:typed_data';

import 'package:cofre/core/biometrics/autenticacao_biometrica.interface.dart';
import 'package:cofre/core/cryptography/assinatura.interface.dart';
import 'package:cofre/core/cryptography/servico_criptografia.interface.dart';
import 'package:cofre/core/cryptography/sha256_crypto.adapter.dart';
import 'package:cofre/core/cryptography/sodium.adapter.dart';
import 'package:cofre/core/errors/app.exception.dart';
import 'package:cofre/core/protocol/base64_url.util.dart';
import 'package:cofre/core/protocol/relogio.util.dart';
import 'package:cofre/features/pareamento/domain/entities/estado_pareamento.entity.dart';
import 'package:cofre/features/pareamento/domain/entities/parceiro_pareado.entity.dart';
import 'package:cofre/features/pareamento/domain/services/adicionar_celular.service.dart';
import 'package:cofre/features/pareamento/domain/services/codec_pareamento.util.dart';
import 'package:cofre/features/pareamento/domain/services/relay_pareamento.interface.dart';
import 'package:cofre/features/pareamento/domain/services/repositorio_pareamentos.interface.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../vetores.dart';

String _hex(List<int> b) => b.map((e) => e.toRadixString(16).padLeft(2, '0')).join();
Uint8List _deHex(String h) =>
    Uint8List.fromList([for (var i = 0; i < h.length; i += 2) int.parse(h.substring(i, i + 2), radix: 16)]);

final class _Hpke implements ServicoCriptografiaInterface {
  Uint8List? chave;
  Uint8List? info;
  Uint8List? claro;

  @override
  Future<ParChavesHpke> gerarParChaves() => throw UnimplementedError();

  @override
  Future<EnvelopeSelado> selar({
    required Uint8List chavePublicaDestinatario,
    required Uint8List info,
    required Uint8List textoClaro,
  }) async {
    chave = chavePublicaDestinatario;
    this.info = info;
    claro = textoClaro;
    return EnvelopeSelado(chaveEncapsulada: Uint8List(32), textoCifrado: Uint8List.fromList(textoClaro));
  }

  @override
  Future<Uint8List> abrir({
    required ParChavesHpke destinatario,
    required Uint8List chaveEncapsulada,
    required Uint8List info,
    required Uint8List textoCifrado,
  }) => throw UnimplementedError();
}

final class _AssinaturaQualquer implements AssinaturaEd25519Interface {
  @override
  bool verificar({required Uint8List chavePublica, required Uint8List mensagem, required Uint8List assinatura}) => true;
}

final class _Relogio implements Relogio {
  _Relogio(int ms) : agora = DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
  DateTime agora;
  @override
  DateTime agoraUtc() => agora;
}

final class _Relay implements RelayPareamentoInterface {
  int chamadas = 0;
  bool recusa = false;
  String? token;

  @override
  Future<void> autorizar({
    required String idSessao,
    required String tokenEscrita,
    required EnvelopeSelado envelope,
  }) async {
    chamadas++;
    token = tokenEscrita;
    if (recusa) throw const ExcecaoProtocolo(causaSegura: 'relay_recusou');
  }

  @override
  Future<void> cancelar({required String idSessao, required String tokenEscrita}) async {}
}

final class _Repo implements RepositorioPareamentosInterface {
  _Repo(this._ids);
  final Map<String, String> _ids;
  @override
  Future<void> gravar(ParceiroPareado p) async {}
  @override
  Future<Map<String, String>> identidades() async => _ids;
}

final class _Bio implements AutenticacaoBiometricaInterface {
  _Bio(this.ok);
  bool ok;
  int chamadas = 0;
  @override
  Future<bool> autenticar() async {
    chamadas++;
    return ok;
  }
}

void main() {
  final v = lerVetores('pareamento-login');
  final ent = v['entrada']! as Map<String, Object?>;
  final log = v['login']! as Map<String, Object?>;
  final add = v['adicionar']! as Map<String, Object?>;
  final relays = {ent['relayId']! as String};
  final idDispositivoB64 = CodecBase64Url.codificar(_deHex(ent['deviceId']! as String));
  final chaveIdentidadeB64 = CodecBase64Url.codificar(_deHex((v['identidade']! as Map)['chavePublica']! as String));
  final ids = {idDispositivoB64: chaveIdentidadeB64};
  const tAgora = 1800000000000;
  const tExpirado = 1800000240000;
  String b64(String s) => CodecBase64Url.codificar(Uint8List.fromList(utf8.encode(s)));

  late CodecPareamento codec;
  setUpAll(() async {
    codec = CodecPareamento(Sha256Crypto(), await AssinaturaEd25519Sodium.criar());
  });

  group('codec de adicionar', () {
    test('hash, info e resposta batem com os vetores (assinatura real)', () {
      final lido = codec.lerPedidoAdicionar(add['qr']! as String, tAgora, relays, ids);
      expect(_hex(lido.hash), add['requestHash']);
      expect(lido.pedido.origem, 'https://exemplo.test');
      expect(lido.pedido.tokenEscrita, ent['writerTokenAdicionar']);
      expect(_hex(codec.infoAdicionar(lido.pedido.idSessao, lido.pedido.origem, lido.hash)), add['info']);
      final r = codec.montarRespostaAdicionar(
        idSessao: lido.pedido.idSessao,
        hash: lido.hash,
        origem: lido.pedido.origem,
      );
      expect(utf8.decode(r), add['response']);
    });

    test('tipoDoQr roteia login, adicionar e o resto', () {
      expect(CodecPareamento.tipoDoQr(add['qr']! as String), 'add_request');
      expect(CodecPareamento.tipoDoQr(log['qr']! as String), 'login_request');
      expect(CodecPareamento.tipoDoQr('sem-ponto'), isNull);
      expect(CodecPareamento.tipoDoQr('***.***'), isNull);
    });

    void recusa(
      String nome,
      String Function() qr,
      String causa, {
      int agora = tAgora,
      Set<String>? rel,
      Map<String, String>? i,
      CodecPareamento? c,
    }) {
      test(nome, () {
        expect(
          () => (c ?? codec).lerPedidoAdicionar(qr(), agora, rel ?? relays, i ?? ids),
          throwsA(isA<ExcecaoProtocolo>().having((x) => x.causaSegura, 'causa', causa)),
        );
      });
    }

    recusa('QR de login não serve para adicionar', () => log['qr']! as String, 'tipo');
    test('QR de adicionar não serve para login', () {
      expect(
        () => codec.lerPedidoLogin(add['qr']! as String, tAgora, relays, ids),
        throwsA(isA<ExcecaoProtocolo>().having((x) => x.causaSegura, 'causa', 'tipo')),
      );
    });
    recusa('dispositivo desconhecido', () => add['qr']! as String, 'dispositivo_desconhecido', i: {});
    recusa('expirado', () => add['qr']! as String, 'expirado', agora: tExpirado);
    recusa('relay fora da allowlist', () => add['qr']! as String, 'relay', rel: {'outro'});
    recusa('pedido adulterado', () {
      final partes = (add['qr']! as String).split('.');
      return '${b64((add['request']! as String).replaceFirst('exemplo', 'exemplp'))}.${partes[1]}';
    }, 'assinatura');
    for (final origem in ['http://exemplo.test', 'https://Exemplo.test', 'https://exemplo.test/']) {
      test('origin $origem é recusada mesmo com assinatura aceita', () {
        final partes = (add['qr']! as String).split('.');
        final qr = '${b64((add['request']! as String).replaceFirst('https://exemplo.test', origem))}.${partes[1]}';
        expect(
          () => CodecPareamento(Sha256Crypto(), _AssinaturaQualquer()).lerPedidoAdicionar(qr, tAgora, relays, ids),
          throwsA(isA<ExcecaoProtocolo>().having((x) => x.causaSegura, 'causa', 'origem')),
        );
      });
    }
  });

  group('serviço de adicionar', () {
    late _Hpke hpke;
    late _Relay relay;
    late _Bio bio;
    late _Relogio relogio;
    late AdicionarCelular s;
    late int gravacoes;
    Future<void> gravar() async => gravacoes++;

    setUp(() async {
      hpke = _Hpke();
      relay = _Relay();
      bio = _Bio(true);
      relogio = _Relogio(tAgora);
      gravacoes = 0;
      s = AdicionarCelular(
        codec: codec,
        criptografia: hpke,
        relay: relay,
        repositorio: _Repo(ids),
        biometria: bio,
        relogio: relogio,
        relaysPermitidos: relays,
      );
      await s.iniciar(add['qr']! as String);
    });

    test('caminho feliz: uma biometria, grava uma vez e avisa a extensão', () async {
      expect(s.estado, isA<AguardandoConfirmacaoAdicionar>().having((e) => e.origem, 'origem', 'https://exemplo.test'));
      expect(await s.confirmar(gravar), isTrue);
      expect(bio.chamadas, 1);
      expect(gravacoes, 1);
      expect(_hex(hpke.info!), add['info']);
      expect(utf8.decode(hpke.claro!), add['response']);
      expect(_hex(hpke.chave!), ent['chavePublicaEfemeraAdicionar']);
      expect(relay.token, ent['writerTokenAdicionar']);
      expect(s.estado, isA<AdicionarSalvo>().having((e) => e.computadorAvisado, 'avisado', isTrue));
    });

    test('biometria negada: nada gravado, relay não chamado', () async {
      bio.ok = false;
      expect(await s.confirmar(gravar), isFalse);
      expect(gravacoes, 0);
      expect(relay.chamadas, 0);
      expect(
        s.estado,
        isA<AdicionarEncerrado>().having((e) => e.motivo, 'motivo', MotivoAdicionarEncerrado.biometriaNegada),
      );
    });

    test('expirado: lança antes de gravar', () async {
      relogio.agora = DateTime.fromMillisecondsSinceEpoch(tExpirado, isUtc: true);
      await expectLater(s.confirmar(gravar), throwsA(isA<ExcecaoProtocolo>()));
      expect(gravacoes, 0);
      expect(relay.chamadas, 0);
    });

    test('relay recusa: fica salvo e o computador não foi avisado', () async {
      relay.recusa = true;
      expect(await s.confirmar(gravar), isTrue);
      expect(gravacoes, 1);
      expect(s.estado, isA<AdicionarSalvo>().having((e) => e.computadorAvisado, 'avisado', isFalse));
    });

    test('cancelar: sem autorização no relay e confirmar recusa depois', () async {
      s.cancelar();
      expect(s.estado, isA<AdicionarEncerrado>().having((e) => e.motivo, 'motivo', MotivoAdicionarEncerrado.cancelado));
      await expectLater(s.confirmar(gravar), throwsA(isA<ExcecaoProtocolo>()));
      expect(relay.chamadas, 0);
      expect(gravacoes, 0);
    });

    test('segundo iniciar é recusado', () async {
      await expectLater(s.iniciar(add['qr']! as String), throwsA(isA<ExcecaoProtocolo>()));
    });
  });
}
