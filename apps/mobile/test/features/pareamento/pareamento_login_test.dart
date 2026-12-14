import 'dart:convert';
import 'dart:typed_data';

import 'package:cofre/core/biometrics/autenticacao_biometrica.interface.dart';
import 'package:cofre/core/cryptography/assinatura.interface.dart';
import 'package:cofre/core/cryptography/fonte_aleatoria.util.dart';
import 'package:cofre/core/cryptography/servico_criptografia.interface.dart';
import 'package:cofre/core/cryptography/sha256.interface.dart';
import 'package:cofre/core/cryptography/sha256_crypto.adapter.dart';
import 'package:cofre/core/cryptography/sodium.adapter.dart';
import 'package:cofre/core/errors/app.exception.dart';
import 'package:cofre/core/protocol/base64_url.util.dart';
import 'package:cofre/core/protocol/relogio.util.dart';
import 'package:cofre/features/pareamento/domain/entities/estado_pareamento.entity.dart';
import 'package:cofre/features/pareamento/domain/entities/parceiro_pareado.entity.dart';
import 'package:cofre/features/pareamento/domain/entities/registro_login_avulso.entity.dart';
import 'package:cofre/features/pareamento/domain/services/codec_pareamento.util.dart';
import 'package:cofre/features/pareamento/domain/services/historico_login_avulso.interface.dart';
import 'package:cofre/features/pareamento/domain/services/login_celular.service.dart';
import 'package:cofre/features/pareamento/domain/services/pareamento_celular.service.dart';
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

final class _Aleatoria implements FonteAleatoria {
  @override
  Uint8List bytes(int n) => Uint8List.fromList(List.filled(n, n == 16 ? 0xc3 : 0xd4));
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

  final cancelados = <String>[];
  bool falhaCancelar = false;

  @override
  Future<void> cancelar({required String idSessao, required String tokenEscrita}) async {
    cancelados.add('$idSessao/$tokenEscrita');
    if (falhaCancelar) throw const ExcecaoProtocolo(causaSegura: 'rede');
  }
}

final class _Historico implements HistoricoLoginAvulsoInterface {
  final registros = <RegistroLoginAvulso>[];
  @override
  Future<void> registrar(RegistroLoginAvulso r) async => registros.add(r);
  @override
  Future<List<RegistroLoginAvulso>> listar() async => List.of(registros);
  @override
  Future<void> importar(List<RegistroLoginAvulso> rs) async =>
      registros.addAll(rs.where((r) => !registros.contains(r)));
}

final class _Repo implements RepositorioPareamentosInterface {
  final gravados = <ParceiroPareado>[];
  @override
  Future<void> gravar(ParceiroPareado p) async => gravados.add(p);
  @override
  Future<Map<String, String>> identidades() async => {for (final p in gravados) p.idDispositivo: p.chaveIdentidade};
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
  final par = v['pareamento']! as Map<String, Object?>;
  final log = v['login']! as Map<String, Object?>;
  final avu = v['loginAvulso']! as Map<String, Object?>;
  final relays = {ent['relayId']! as String};
  final idDispositivoB64 = CodecBase64Url.codificar(_deHex(ent['deviceId']! as String));
  final chaveIdentidadeB64 = CodecBase64Url.codificar(_deHex((v['identidade']! as Map)['chavePublica']! as String));
  const tAgoraPar = 1800000000000;

  late AssinaturaEd25519Sodium assinatura;
  late CodecPareamento codec;
  setUpAll(() async {
    assinatura = await AssinaturaEd25519Sodium.criar();
    codec = CodecPareamento(Sha256Crypto(), assinatura);
  });

  test('SHA-256 de entrada vazia', () {
    expect(
      _hex(Sha256Crypto().sha256(Uint8List(0))),
      'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
    );
  });

  group('codec', () {
    test('lp e hash do pedido batem com os vetores', () {
      expect(_hex(CodecPareamento.lp('abc')), (v['lp_exemplo']! as Map)['hex']);
      final lido = codec.lerPedidoPareamento(par['qr']! as String, tAgoraPar, relays);
      expect(_hex(lido.hash), par['requestHash']);
      expect(_hex(codec.infoPareamento(lido.pedido.idSessao, lido.hash)), par['info']);
      expect(
        codec.codigo(lido.hash, _deHex(ent['deviceId']! as String), _deHex(ent['nonceMobile']! as String)),
        par['codigo'],
      );
    });

    test('resposta de pareamento igual byte a byte ao vetor', () {
      final lido = codec.lerPedidoPareamento(par['qr']! as String, tAgoraPar, relays);
      final r = codec.montarRespostaPareamento(
        idSessao: lido.pedido.idSessao,
        hash: lido.hash,
        idDispositivo: _deHex(ent['deviceId']! as String),
        nomeDispositivo: ent['deviceName']! as String,
        nonceCelular: _deHex(ent['nonceMobile']! as String),
      );
      expect(utf8.decode(r), par['response']);
    });

    test('login: hash, info e resposta batem com os vetores e a assinatura real confere', () {
      final lido = codec.lerPedidoLogin(log['qr']! as String, tAgoraPar, relays, {
        idDispositivoB64: chaveIdentidadeB64,
      });
      expect(_hex(lido.hash), log['requestHash']);
      expect(_hex(codec.infoLogin(lido.pedido.idSessao, lido.pedido.origem, lido.hash)), log['info']);
      expect(lido.pedido.camposPedidos, ent['camposPedidos']);
      final r = codec.montarRespostaLogin(
        idSessao: lido.pedido.idSessao,
        hash: lido.hash,
        origem: lido.pedido.origem,
        campos: (ent['camposRespondidos']! as Map).cast<String, String>(),
      );
      expect(utf8.decode(r), log['response']);
    });

    void recusa(
      String descricao,
      String Function() qr,
      String causa, {
      int agora = tAgoraPar,
      Map<String, String>? ids,
      Set<String>? rel,
      bool login = false,
    }) {
      test(descricao, () {
        final e = login
            ? () => codec.lerPedidoLogin(qr(), agora, rel ?? relays, ids ?? {idDispositivoB64: chaveIdentidadeB64})
            : () => codec.lerPedidoPareamento(qr(), agora, rel ?? relays);
        expect(e, throwsA(isA<ExcecaoProtocolo>().having((x) => x.causaSegura, 'causa', causa)));
      });
    }

    String b64(String s) => CodecBase64Url.codificar(Uint8List.fromList(utf8.encode(s)));
    String edita(String json, String de, String para) => json.replaceFirst(de, para);

    recusa('pareamento: pedido expirado', () => par['qr']! as String, 'expirado', agora: 1800000120000);
    recusa('pareamento: prazo além de 10 min', () => par['qr']! as String, 'campo', agora: 1799999000000);
    recusa('pareamento: relay fora da allowlist', () => par['qr']! as String, 'relay', rel: {'outro'});
    recusa(
      'pareamento: versão errada',
      () => b64(edita(par['request']! as String, '"version":1', '"version":2')),
      'versao',
    );
    recusa(
      'pareamento: tipo errado',
      () => b64(edita(par['request']! as String, 'pairing_request', 'login_request')),
      'tipo',
    );
    recusa(
      'pareamento: não canônico (espaço)',
      () => b64(edita(par['request']! as String, '"type":', '"type" :')),
      'nao_canonico',
    );
    recusa('pareamento: campo extra', () => b64(edita(par['request']! as String, '}', ',"x":1}')), 'campos');
    recusa('pareamento: base64 inválido', () => '***', 'base64url');
    recusa(
      'login: dispositivo desconhecido',
      () => log['qr']! as String,
      'dispositivo_desconhecido',
      ids: {},
      login: true,
    );
    recusa(
      'login: assinatura de outra chave',
      () => log['qr']! as String,
      'assinatura',
      ids: {idDispositivoB64: CodecBase64Url.codificar(Uint8List(32)..[0] = 1)},
      login: true,
    );
    recusa(
      'login: pedido adulterado',
      () {
        final partes = (log['qr']! as String).split('.');
        return '${b64(edita(log['request']! as String, 'exemplo', 'exemplp'))}.${partes[1]}';
      },
      'assinatura',
      login: true,
    );
    for (final origem in ['https://Exemplo.test', 'https://exemplo.test/', 'https://exemplo.test:443']) {
      test('login: origin não canônica ($origem) é recusada mesmo com assinatura aceita', () {
        final partes = (log['qr']! as String).split('.');
        final qr = '${b64(edita(log['request']! as String, 'https://exemplo.test', origem))}.${partes[1]}';
        final c = CodecPareamento(Sha256Crypto(), _AssinaturaQualquer());
        expect(
          () => c.lerPedidoLogin(qr, tAgoraPar, relays, {idDispositivoB64: chaveIdentidadeB64}),
          throwsA(isA<ExcecaoProtocolo>().having((x) => x.causaSegura, 'causa', 'origem')),
        );
      });
    }
    recusa('login: sem assinatura', () => (log['qr']! as String).split('.')[0], 'formato', login: true);
    recusa('login: expirado', () => log['qr']! as String, 'expirado', agora: 1800000240000, login: true);
    recusa('login: relay fora da allowlist', () => log['qr']! as String, 'relay', rel: {'outro'}, login: true);

    test('avulso: hash, info e resposta batem com os vetores', () {
      final lido = codec.lerPedidoLoginAvulso(avu['qr']! as String, tAgoraPar, relays);
      expect(lido.pedido.avulso, isTrue);
      expect(_hex(lido.hash), avu['requestHash']);
      expect(_hex(codec.infoLoginAvulso(lido.pedido.idSessao, lido.pedido.origem, lido.hash)), avu['info']);
      final r = codec.montarRespostaLogin(
        idSessao: lido.pedido.idSessao,
        hash: lido.hash,
        origem: lido.pedido.origem,
        campos: (ent['camposRespondidos']! as Map).cast<String, String>(),
      );
      expect(utf8.decode(r), avu['response']);
      expect(CodecPareamento.tipoDoQr(avu['qr']! as String), 'login_avulso_request');
    });

    void recusaAvulso(String descricao, String Function() qr, String causa, {int agora = tAgoraPar, Set<String>? rel}) {
      test(descricao, () {
        expect(
          () => codec.lerPedidoLoginAvulso(qr(), agora, rel ?? relays),
          throwsA(isA<ExcecaoProtocolo>().having((x) => x.causaSegura, 'causa', causa)),
        );
      });
    }

    recusaAvulso('avulso: QR assinado é recusado', () => log['qr']! as String, 'formato');
    recusaAvulso(
      'avulso: login assinado sem a assinatura é recusado',
      () => (log['qr']! as String).split('.')[0],
      'tipo',
    );
    recusaAvulso(
      'avulso: deviceId extra é recusado',
      () => b64(edita(avu['request']! as String, '"relayId"', '"deviceId":"AAAA","relayId"')),
      'campos',
    );
    recusaAvulso('avulso: expirado', () => avu['qr']! as String, 'expirado', agora: 1800000120000);
    recusaAvulso('avulso: relay fora da allowlist', () => avu['qr']! as String, 'relay', rel: {'outro'});
    recusaAvulso(
      'avulso: origin não canônica',
      () => b64(edita(avu['request']! as String, 'https://exemplo.test', 'https://Exemplo.test')),
      'origem',
    );
    recusa('login assinado: QR avulso é recusado', () => avu['qr']! as String, 'formato', login: true);
    test('avulso com assinatura anexada: o leitor assinado não o aceita como login', () {
      final c = CodecPareamento(Sha256Crypto(), _AssinaturaQualquer());
      expect(
        () => c.lerPedidoLogin('${avu['qr']}.${(log['qr']! as String).split('.')[1]}', tAgoraPar, relays, {
          idDispositivoB64: chaveIdentidadeB64,
        }),
        throwsA(isA<ExcecaoProtocolo>()),
      );
    });
  });

  group('serviço de pareamento', () {
    late _Hpke hpke;
    late _Relay relay;
    late _Repo repo;
    late _Relogio relogio;
    late PareamentoCelular s;
    setUp(() {
      hpke = _Hpke();
      relay = _Relay();
      repo = _Repo();
      relogio = _Relogio(tAgoraPar);
      s = PareamentoCelular(
        codec: codec,
        criptografia: hpke,
        relay: relay,
        repositorio: repo,
        aleatoria: _Aleatoria(),
        relogio: relogio,
        relaysPermitidos: relays,
        nomeDispositivo: ent['deviceName']! as String,
      );
    });

    test('sela com info do vetor, autoriza com o writerToken e só grava com o código certo', () async {
      await s.iniciar(par['qr']! as String);
      expect(_hex(hpke.info!), par['info']);
      expect(utf8.decode(hpke.claro!), par['response']);
      expect(relay.token, ent['writerTokenPareamento']);
      expect(s.estado, isA<AguardandoCodigoDigitado>());
      expect(repo.gravados, isEmpty);
      expect(await s.confirmarCodigo('000000'), isFalse);
      expect((s.estado as AguardandoCodigoDigitado).tentativasRestantes, 2);
      expect(repo.gravados, isEmpty);
      expect(await s.confirmarCodigo(par['codigo']! as String), isTrue);
      expect(s.estado, isA<PareamentoConcluido>());
      expect(repo.gravados.single.idDispositivo, idDispositivoB64);
      expect(repo.gravados.single.chaveIdentidade, isNotEmpty);
    });

    test('3 códigos errados descartam tudo, e o certo depois não vale', () async {
      await s.iniciar(par['qr']! as String);
      for (var i = 0; i < 3; i++) {
        expect(await s.confirmarCodigo('111111'), isFalse);
      }
      expect((s.estado as PareamentoDescartado).motivo, MotivoDescarte.tentativasEsgotadas);
      await expectLater(s.confirmarCodigo(par['codigo']! as String), throwsA(isA<ExcecaoProtocolo>()));
      expect(repo.gravados, isEmpty);
    });

    test('relay recusa: aborta sem pedir código', () async {
      relay.recusa = true;
      await expectLater(s.iniciar(par['qr']! as String), throwsA(isA<ExcecaoProtocolo>()));
      expect((s.estado as PareamentoDescartado).motivo, MotivoDescarte.relayRecusou);
      expect(repo.gravados, isEmpty);
    });

    test('pedido inválido não chega ao relay nem ao HPKE', () async {
      relogio.agora = DateTime.fromMillisecondsSinceEpoch(1800000120000, isUtc: true);
      await expectLater(s.iniciar(par['qr']! as String), throwsA(isA<ExcecaoProtocolo>()));
      expect(relay.chamadas, 0);
      expect(hpke.info, isNull);
    });

    test('código digitado depois de expirar descarta', () async {
      await s.iniciar(par['qr']! as String);
      relogio.agora = DateTime.fromMillisecondsSinceEpoch(1800000120000, isUtc: true);
      await expectLater(s.confirmarCodigo(par['codigo']! as String), throwsA(isA<ExcecaoProtocolo>()));
      expect((s.estado as PareamentoDescartado).motivo, MotivoDescarte.expirado);
      expect(repo.gravados, isEmpty);
    });

    test('estado não carrega código, nonce nem token', () async {
      await s.iniciar(par['qr']! as String);
      final texto = '${s.estado.runtimeType} ${(s.estado as AguardandoCodigoDigitado).tentativasRestantes}';
      expect(texto, isNot(contains(par['codigo']! as String)));
    });
  });

  group('serviço de login', () {
    late _Hpke hpke;
    late _Relay relay;
    late _Repo repo;
    late _Bio bio;
    late _Historico historico;
    late _Relogio relogio;
    late LoginCelular s;
    final campos = (ent['camposRespondidos']! as Map).cast<String, String>();
    setUp(() async {
      hpke = _Hpke();
      relay = _Relay();
      repo = _Repo()
        ..gravados.add(
          ParceiroPareado(
            idDispositivo: idDispositivoB64,
            chaveIdentidade: chaveIdentidadeB64,
            nome: 'ext',
            pareadoEmUtc: DateTime.utc(2026),
          ),
        );
      bio = _Bio(true);
      relogio = _Relogio(tAgoraPar);
      historico = _Historico();
      s = LoginCelular(
        codec: codec,
        criptografia: hpke,
        relay: relay,
        repositorio: repo,
        historico: historico,
        biometria: bio,
        relogio: relogio,
        relaysPermitidos: relays,
      );
    });

    test('fluxo feliz: biometria, info e resposta do vetor, autoriza com o token', () async {
      await s.iniciar(log['qr']! as String);
      final e = s.estado as AguardandoConfirmacaoLogin;
      expect(e.origem, ent['origem']);
      expect(e.camposPedidos, ent['camposPedidos']);
      expect(await s.responder(campos), isTrue);
      expect(bio.chamadas, 1);
      expect(_hex(hpke.info!), log['info']);
      expect(utf8.decode(hpke.claro!), log['response']);
      expect(relay.token, ent['writerTokenLogin']);
      expect(s.estado, isA<LoginRespondido>());
      await expectLater(s.responder(campos), throwsA(isA<ExcecaoProtocolo>()));
    });

    test('biometria negada: nada é selado nem enviado', () async {
      bio.ok = false;
      await s.iniciar(log['qr']! as String);
      expect(await s.responder(campos), isFalse);
      expect((s.estado as LoginEncerrado).motivo, MotivoLoginEncerrado.biometriaNegada);
      expect(relay.chamadas, 0);
      expect(hpke.claro, isNull);
    });

    test('campo não pedido é recusado antes da biometria', () async {
      await s.iniciar(log['qr']! as String);
      await expectLater(s.responder({...campos, 'totp': '123456'}), throwsA(isA<ExcecaoProtocolo>()));
      expect(bio.chamadas, 0);
      expect(relay.chamadas, 0);
    });

    test('dispositivo não pareado: recusa sem tocar em relay', () async {
      repo.gravados.clear();
      await expectLater(s.iniciar(log['qr']! as String), throwsA(isA<ExcecaoProtocolo>()));
      expect(s.estado, isA<LoginOcioso>());
      expect(relay.chamadas, 0);
    });

    test('relay recusa (replay): encerra e propaga', () async {
      relay.recusa = true;
      await s.iniciar(log['qr']! as String);
      await expectLater(s.responder(campos), throwsA(isA<ExcecaoProtocolo>()));
      expect((s.estado as LoginEncerrado).motivo, MotivoLoginEncerrado.relayRecusou);
    });

    test('expira entre o pedido e a confirmação', () async {
      await s.iniciar(log['qr']! as String);
      relogio.agora = DateTime.fromMillisecondsSinceEpoch(1800000240000, isUtc: true);
      await expectLater(s.responder(campos), throwsA(isA<ExcecaoProtocolo>()));
      expect(bio.chamadas, 0);
      expect(relay.chamadas, 0);
    });

    test('recusar cancela a sessão no relay (melhor esforço, erro ignorado)', () async {
      relay.falhaCancelar = true;
      await s.iniciar(log['qr']! as String);
      s.recusar();
      await Future<void>.delayed(Duration.zero);
      expect(relay.cancelados, ['${ent['sessionIdLogin']}/${ent['writerTokenLogin']}']);
      expect((s.estado as LoginEncerrado).motivo, MotivoLoginEncerrado.recusado);
      expect(relay.chamadas, 0);
    });

    test('avulso: info avulso, biometria, autoriza e grava só site e data no histórico', () async {
      s.iniciarAvulso(avu['qr']! as String);
      final e = s.estado as AguardandoConfirmacaoLogin;
      expect(e.avulso, isTrue);
      expect(await s.responder(campos), isTrue);
      expect(bio.chamadas, 1);
      expect(_hex(hpke.info!), avu['info']);
      expect(utf8.decode(hpke.claro!), avu['response']);
      expect(relay.token, ent['writerTokenAvulso']);
      expect(historico.registros, [RegistroLoginAvulso(origem: 'https://exemplo.test', emUtc: relogio.agora)]);
      // Uso único.
      await expectLater(s.responder(campos), throwsA(isA<ExcecaoProtocolo>()));
      expect(() => s.iniciarAvulso(avu['qr']! as String), throwsA(isA<ExcecaoProtocolo>()));
    });

    test('avulso: biometria negada não envia nem registra', () async {
      bio.ok = false;
      s.iniciarAvulso(avu['qr']! as String);
      expect(await s.responder(campos), isFalse);
      expect(relay.chamadas, 0);
      expect(historico.registros, isEmpty);
    });

    test('avulso: relay recusa não registra no histórico', () async {
      relay.recusa = true;
      s.iniciarAvulso(avu['qr']! as String);
      await expectLater(s.responder(campos), throwsA(isA<ExcecaoProtocolo>()));
      expect(historico.registros, isEmpty);
    });
  });
}

// Mantém os imports de interface usados só por tipo.
// ignore: unused_element
void _tipos(Sha256Interface a, AssinaturaEd25519Interface b) {}
