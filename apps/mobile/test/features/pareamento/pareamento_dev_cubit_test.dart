import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cofre/core/biometrics/autenticacao_biometrica.interface.dart';
import 'package:cofre/core/cryptography/fonte_aleatoria.util.dart';
import 'package:cofre/core/design_system/cofre.theme.dart';
import 'package:cofre/core/cryptography/servico_criptografia.interface.dart';
import 'package:cofre/core/cryptography/sha256_crypto.adapter.dart';
import 'package:cofre/core/cryptography/sodium.adapter.dart';
import 'package:cofre/core/cryptography/valor_secreto.util.dart';
import 'package:cofre/core/protocol/base64_url.util.dart';
import 'package:cofre/core/protocol/relogio.util.dart';
import 'package:cofre/core/qr_transport/leitor_qr.interface.dart';
import 'package:cofre/core/qr_transport/leitor_qr_dev.util.dart';
import 'package:cofre/features/credenciais/domain/entities/campo_credencial.entity.dart';
import 'package:cofre/features/credenciais/domain/entities/credencial.entity.dart';
import 'package:cofre/features/credenciais/domain/entities/resumo_credencial.entity.dart';
import 'package:cofre/features/credenciais/domain/enums/tipo_campo_credencial.enum.dart';
import 'package:cofre/features/credenciais/domain/repositories/credencial.repository.interface.dart';
import 'package:cofre/features/credenciais/domain/usecases/salvar_credencial.usecase.dart';
import 'package:cofre/features/pareamento/domain/services/adicionar_celular.service.dart';
import 'package:cofre/features/pareamento/domain/entities/parceiro_pareado.entity.dart';
import 'package:cofre/features/pareamento/domain/entities/registro_login_avulso.entity.dart';
import 'package:cofre/features/pareamento/domain/services/codec_pareamento.util.dart';
import 'package:cofre/features/pareamento/domain/services/historico_login_avulso.interface.dart';
import 'package:cofre/features/pareamento/domain/services/login_celular.service.dart';
import 'package:cofre/features/pareamento/domain/services/pareamento_celular.service.dart';
import 'package:cofre/features/pareamento/domain/services/relay_pareamento.interface.dart';
import 'package:cofre/features/pareamento/domain/services/repositorio_pareamentos.interface.dart';
import 'package:cofre/features/pareamento/presentation/controllers/pareamento_dev.cubit.dart';
import 'package:cofre/features/pareamento/presentation/pages/pareamento_dev.page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../vetores.dart';

Uint8List _deHex(String h) =>
    Uint8List.fromList([for (var i = 0; i < h.length; i += 2) int.parse(h.substring(i, i + 2), radix: 16)]);

final class _Leitor implements LeitorQrInterface {
  final controle = StreamController<String>.broadcast();
  bool parado = false;
  int inicios = 0;
  int falhasAoIniciar = 0;
  @override
  Stream<String> get leituras => controle.stream;
  @override
  Future<void> iniciar() async {
    inicios++;
    if (falhasAoIniciar > 0) {
      falhasAoIniciar--;
      throw StateError('câmera');
    }
  }

  @override
  Future<void> parar() async => parado = true;
  @override
  Widget construirPrevisao() => const SizedBox();
  @override
  Future<void> liberar() async {}
}

final class _Hpke implements ServicoCriptografiaInterface {
  Uint8List? claro;
  @override
  Future<ParChavesHpke> gerarParChaves() => throw UnimplementedError();
  @override
  Future<EnvelopeSelado> selar({
    required Uint8List chavePublicaDestinatario,
    required Uint8List info,
    required Uint8List textoClaro,
  }) async {
    claro = textoClaro;
    return EnvelopeSelado(chaveEncapsulada: Uint8List(32), textoCifrado: textoClaro);
  }

  @override
  Future<Uint8List> abrir({
    required ParChavesHpke destinatario,
    required Uint8List chaveEncapsulada,
    required Uint8List info,
    required Uint8List textoCifrado,
  }) => throw UnimplementedError();
}

final class _Aleatoria implements FonteAleatoria {
  @override
  Uint8List bytes(int n) => Uint8List.fromList(List.filled(n, n == 16 ? 0xc3 : 0xd4));
}

final class _Relogio implements Relogio {
  @override
  DateTime agoraUtc() => DateTime.fromMillisecondsSinceEpoch(1800000000000, isUtc: true);
}

final class _Relay implements RelayPareamentoInterface {
  int chamadas = 0;
  @override
  Future<void> autorizar({
    required String idSessao,
    required String tokenEscrita,
    required EnvelopeSelado envelope,
  }) async => chamadas++;

  final cancelados = <String>[];
  @override
  Future<void> cancelar({required String idSessao, required String tokenEscrita}) async => cancelados.add(idSessao);
}

final class _Historico implements HistoricoLoginAvulsoInterface {
  final registros = <RegistroLoginAvulso>[];
  @override
  Future<void> registrar(RegistroLoginAvulso r) async => registros.add(r);
  @override
  Future<List<RegistroLoginAvulso>> listar() async => registros;
  @override
  Future<void> importar(List<RegistroLoginAvulso> rs) async => registros.addAll(rs);
}

final class _Repo implements RepositorioPareamentosInterface {
  final gravados = <ParceiroPareado>[];
  @override
  Future<void> gravar(ParceiroPareado p) async => gravados.add(p);
  @override
  Future<Map<String, String>> identidades() async => {for (final p in gravados) p.idDispositivo: p.chaveIdentidade};
}

final class _Bio implements AutenticacaoBiometricaInterface {
  bool ok = true;
  @override
  Future<bool> autenticar() async => ok;
}

final class _Credenciais implements RepositorioCredencialInterface {
  _Credenciais(this.itens);
  final List<Credencial> itens;
  @override
  Future<List<ResumoCredencial>> listarResumos() async => [
    for (final c in itens)
      ResumoCredencial(
        id: c.id,
        nome: c.nome,
        origensPermitidas: c.origensPermitidas,
        criadoEm: c.criadoEm,
        atualizadoEm: c.atualizadoEm,
      ),
  ];
  @override
  Future<Credencial?> obter(String id) async => itens.where((c) => c.id == id).firstOrNull;
  @override
  Future<ResumoCredencial?> obterResumo(String id) async => null;
  @override
  Future<void> salvar(Credencial credencial) async => itens.add(credencial);
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

Credencial _credencial(String origem, {String id = 'c1', String nome = 'Exemplo', String sufixo = ''}) => Credencial(
  id: id,
  nome: nome,
  origensPermitidas: [origem],
  campos: [
    CampoCredencial(
      id: 'u',
      tipo: TipoCampoCredencial.usuario,
      rotulo: 'Usuário',
      segredo: ValorSecreto(Uint8List.fromList(utf8.encode('usuario-ficticio$sufixo'))),
    ),
    CampoCredencial(
      id: 's',
      tipo: TipoCampoCredencial.senha,
      rotulo: 'Senha',
      segredo: ValorSecreto(Uint8List.fromList(utf8.encode('senha-ficticia$sufixo'))),
    ),
  ],
  criadoEm: DateTime.utc(2026),
  atualizadoEm: DateTime.utc(2026),
);

void main() {
  final v = lerVetores('pareamento-login');
  final ent = v['entrada']! as Map<String, Object?>;
  final par = v['pareamento']! as Map<String, Object?>;
  final log = v['login']! as Map<String, Object?>;
  final avu = v['loginAvulso']! as Map<String, Object?>;
  final relays = {ent['relayId']! as String};
  final idDispositivo = CodecBase64Url.codificar(_deHex(ent['deviceId']! as String));
  final chaveIdentidade = CodecBase64Url.codificar(_deHex((v['identidade']! as Map)['chavePublica']! as String));

  late CodecPareamento codec;
  setUpAll(() async => codec = CodecPareamento(Sha256Crypto(), await AssinaturaEd25519Sodium.criar()));

  late _Leitor leitor;
  late _Hpke hpke;
  late _Relay relay;
  late _Repo repo;
  late _Bio bio;
  late _Historico historico;
  late _Credenciais credenciais;
  late PareamentoDevCubit cubit;

  PareamentoDevCubit montar({List<Credencial>? itens}) => PareamentoDevCubit(
    leitor: leitor,
    novoPareamento: () => PareamentoCelular(
      codec: codec,
      criptografia: hpke,
      relay: relay,
      repositorio: repo,
      aleatoria: _Aleatoria(),
      relogio: _Relogio(),
      relaysPermitidos: relays,
      nomeDispositivo: ent['deviceName']! as String,
    ),
    novoLogin: () => LoginCelular(
      codec: codec,
      criptografia: hpke,
      relay: relay,
      repositorio: repo,
      historico: historico,
      biometria: bio,
      relogio: _Relogio(),
      relaysPermitidos: relays,
    ),
    novoAdicionar: () => AdicionarCelular(
      codec: codec,
      criptografia: hpke,
      relay: relay,
      repositorio: repo,
      biometria: bio,
      relogio: _Relogio(),
      relaysPermitidos: relays,
    ),
    credenciais: credenciais = _Credenciais(itens ?? [_credencial('https://exemplo.test')]),
    salvar: SalvarCredencialUseCase(credenciais, _Relogio(), _Aleatoria()),
  );

  Future<void> ler(String qr) async {
    leitor.controle.add(qr);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
  }

  setUp(() {
    leitor = _Leitor();
    hpke = _Hpke();
    relay = _Relay();
    repo = _Repo();
    bio = _Bio();
    historico = _Historico();
    cubit = montar();
  });
  tearDown(() => cubit.close());

  test('pareamento: QR → pede código; errado gasta tentativa; certo grava', () async {
    await ler(par['qr']! as String);
    expect(cubit.state.fase, FasePareamentoDev.aguardandoCodigo);
    expect(cubit.state.tentativasRestantes, 3);
    expect(relay.chamadas, 1);

    await cubit.confirmarCodigo('000000');
    expect(cubit.state.tentativasRestantes, 2);
    expect(cubit.state.aviso, 'Código incorreto.');

    await cubit.confirmarCodigo(' ${par['codigo']} ');
    expect(cubit.state.fase, FasePareamentoDev.concluido);
    expect(repo.gravados.single.idDispositivo, idDispositivo);
  });

  test('pareamento: três códigos errados encerram sem gravar', () async {
    await ler(par['qr']! as String);
    for (var i = 0; i < 3; i++) {
      await cubit.confirmarCodigo('111111');
    }
    expect(cubit.state.fase, FasePareamentoDev.encerrado);
    expect(repo.gravados, isEmpty);
  });

  test('QR que não é do Cofre: aviso, encerra e para a câmera; o texto não aparece no estado', () async {
    await ler('lixo-ficticio');
    expect(cubit.state.fase, FasePareamentoDev.encerrado);
    expect(cubit.state.aviso, 'Este QR-Code não é do Cofre.');
    expect(leitor.parado, isTrue);
    expect(cubit.state.toString(), isNot(contains('lixo-ficticio')));
    expect(relay.chamadas, 0);
  });

  test('QR do Cofre inválido: aviso fixo e volta a ler', () async {
    await ler(log['qr']! as String); // dispositivo não pareado
    expect(cubit.state.fase, FasePareamentoDev.lendo);
    expect(cubit.state.aviso, isNotEmpty);
    expect(relay.chamadas, 0);
    // Depois do erro, um QR bom ainda funciona (serviço novo por leitura).
    await ler(par['qr']! as String);
    expect(cubit.state.fase, FasePareamentoDev.aguardandoCodigo);
  });

  group('login avulso', () {
    test('o fluxo normal recusa e oferece; aceitar mostra conta e usuário; confirmar envia e registra', () async {
      await ler(avu['qr']! as String);
      expect(cubit.state.fase, FasePareamentoDev.ofertaAvulso);
      expect(cubit.state.avulso, isTrue);
      expect(relay.chamadas, 0);
      expect(bio.ok, isTrue);

      await cubit.aceitarAvulso();
      expect(cubit.state.fase, FasePareamentoDev.aguardandoLogin);
      expect(cubit.state.avulso, isTrue);
      expect(cubit.state.contas.single.usuario, 'usuario-ficticio');
      expect(cubit.state.toString(), isNot(contains('senha-ficticia')));

      await cubit.confirmarLogin();
      expect(cubit.state.fase, FasePareamentoDev.concluido);
      expect(relay.chamadas, 1);
      expect(historico.registros.single.origem, 'https://exemplo.test');
      expect(cubit.state.toString(), isNot(contains('fictici')));
    });

    test('cancelar na oferta não envia nada e cancela a sessão no relay', () async {
      await ler(avu['qr']! as String);
      cubit.recusarLogin();
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.fase, FasePareamentoDev.encerrado);
      expect(relay.chamadas, 0);
      expect(relay.cancelados, [ent['sessionIdAvulso']]);
      expect(historico.registros, isEmpty);
    });

    test('QR avulso com assinatura anexada não é do Cofre', () async {
      await ler('${avu['qr']}.${(log['qr']! as String).split('.')[1]}');
      expect(cubit.state.fase, FasePareamentoDev.encerrado);
      expect(relay.chamadas, 0);
    });

    testWidgets('tela reforçada: computador não pareado, site, conta e usuário', (tester) async {
      await tester.runAsync(() async {
        await ler(avu['qr']! as String);
        await cubit.aceitarAvulso();
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: TemaCofre.escuro(),
          home: BlocProvider.value(
            value: cubit,
            child: PareamentoDevPage(leitor: LeitorQrDev(leitor)),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const Key('aviso-avulso')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('texto-origem'))).data, 'https://exemplo.test');
      expect(tester.widget<Text>(find.byKey(const Key('texto-conta'))).data, 'Exemplo');
      expect(tester.widget<Text>(find.byKey(const Key('texto-usuario'))).data, 'usuario-ficticio');
    });
  });

  test('leituras durante um fluxo são ignoradas', () async {
    await ler(par['qr']! as String);
    await ler(par['qr']! as String);
    expect(relay.chamadas, 1);
  });

  test('login: mostra origem e campos; confirmar envia usuário e senha da credencial da origem', () async {
    await repo.gravar(
      ParceiroPareado(
        idDispositivo: idDispositivo,
        chaveIdentidade: chaveIdentidade,
        nome: 'Extensão',
        pareadoEmUtc: DateTime.utc(2026),
      ),
    );
    await ler(log['qr']! as String);
    expect(cubit.state.fase, FasePareamentoDev.aguardandoLogin);
    expect(cubit.state.origem, 'https://exemplo.test');
    expect(cubit.state.camposPedidos, ['username', 'password']);

    await cubit.confirmarLogin();
    expect(cubit.state.fase, FasePareamentoDev.concluido);
    expect(relay.chamadas, 1);
    final enviado = utf8.decode(hpke.claro!);
    expect(enviado, contains('usuario-ficticio'));
    expect(enviado, contains('senha-ficticia'));
    // Nada do que foi enviado fica no estado.
    expect(cubit.state.toString(), isNot(contains('fictici')));
  });

  testWidgets('tela de login com uma conta mostra o nome dela', (tester) async {
    await tester.runAsync(() async {
      await repo.gravar(
        ParceiroPareado(
          idDispositivo: idDispositivo,
          chaveIdentidade: chaveIdentidade,
          nome: 'Extensão',
          pareadoEmUtc: DateTime.utc(2026),
        ),
      );
      await ler(log['qr']! as String);
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: TemaCofre.escuro(),
        home: BlocProvider.value(
          value: cubit,
          child: PareamentoDevPage(leitor: LeitorQrDev(leitor)),
        ),
      ),
    );
    await tester.pump();
    expect(tester.widget<Text>(find.byKey(const Key('texto-conta'))).data, 'Exemplo');
    expect(find.byKey(const Key('lista-contas')), findsNothing);
  });

  test('login com várias contas na origem: exige escolha e envia só a escolhida', () async {
    await cubit.close();
    cubit = montar(
      itens: [
        _credencial('https://exemplo.test'),
        _credencial('https://exemplo.test', id: 'c2', nome: 'Segunda', sufixo: '-dois'),
      ],
    );
    await repo.gravar(
      ParceiroPareado(
        idDispositivo: idDispositivo,
        chaveIdentidade: chaveIdentidade,
        nome: 'Extensão',
        pareadoEmUtc: DateTime.utc(2026),
      ),
    );
    await ler(log['qr']! as String);
    expect(cubit.state.contas.map((c) => c.id), ['c1', 'c2']);
    expect(cubit.state.contaEscolhida, isNull);

    await cubit.confirmarLogin();
    expect(cubit.state.fase, FasePareamentoDev.aguardandoLogin);
    expect(relay.chamadas, 0);

    cubit.escolherConta('inexistente');
    expect(cubit.state.contaEscolhida, isNull);
    cubit.escolherConta('c2');
    await cubit.confirmarLogin();
    expect(cubit.state.fase, FasePareamentoDev.concluido);
    final enviado = utf8.decode(hpke.claro!);
    expect(enviado, contains('usuario-ficticio-dois'));
    expect(enviado, contains('senha-ficticia-dois'));
  });

  test('login sem credencial para a origem: não consulta biometria nem relay', () async {
    await cubit.close();
    cubit = montar(itens: [_credencial('https://outra.test')]);
    await repo.gravar(
      ParceiroPareado(
        idDispositivo: idDispositivo,
        chaveIdentidade: chaveIdentidade,
        nome: 'Extensão',
        pareadoEmUtc: DateTime.utc(2026),
      ),
    );
    await ler(log['qr']! as String);
    await cubit.confirmarLogin();
    expect(cubit.state.fase, FasePareamentoDev.encerrado);
    expect(relay.chamadas, 0);
  });

  test('login com biometria negada encerra sem enviar', () async {
    await repo.gravar(
      ParceiroPareado(
        idDispositivo: idDispositivo,
        chaveIdentidade: chaveIdentidade,
        nome: 'Extensão',
        pareadoEmUtc: DateTime.utc(2026),
      ),
    );
    bio.ok = false;
    await ler(log['qr']! as String);
    await cubit.confirmarLogin();
    expect(cubit.state.fase, FasePareamentoDev.encerrado);
    expect(relay.chamadas, 0);
  });

  test('login de dispositivo não pareado é recusado na leitura', () async {
    await ler(log['qr']! as String);
    expect(cubit.state.fase, FasePareamentoDev.lendo);
    expect(cubit.state.aviso, isNotEmpty);
  });

  test('recusar login e recomeçar', () async {
    await repo.gravar(
      ParceiroPareado(
        idDispositivo: idDispositivo,
        chaveIdentidade: chaveIdentidade,
        nome: 'Extensão',
        pareadoEmUtc: DateTime.utc(2026),
      ),
    );
    await ler(log['qr']! as String);
    cubit.recusarLogin();
    expect(cubit.state.fase, FasePareamentoDev.encerrado);
    expect(relay.chamadas, 0);
    cubit.recomecar();
    expect(cubit.state.fase, FasePareamentoDev.lendo);
  });

  test('recomeçar depois de a câmera falhar limpa a falha', () async {
    leitor.falhasAoIniciar = 1;
    await cubit.iniciar();
    expect(cubit.state.cameraFalhou, isTrue);
    cubit.recomecar();
    expect(cubit.state.cameraFalhou, isFalse);
  });

  group('adicionar site', () {
    final qrAdicionar = (v['adicionar']! as Map)['qr']! as String;

    Future<void> parearELer() async {
      await repo.gravar(
        ParceiroPareado(
          idDispositivo: idDispositivo,
          chaveIdentidade: chaveIdentidade,
          nome: 'Extensão',
          pareadoEmUtc: DateTime.utc(2026),
        ),
      );
      await ler(qrAdicionar);
    }

    test('QR de adicionar mostra a origem e as contas que já existem', () async {
      await parearELer();
      expect(cubit.state.fase, FasePareamentoDev.aguardandoAdicionar);
      expect(cubit.state.origem, 'https://exemplo.test');
      expect(cubit.state.contas.map((c) => c.id), ['c1']);
      expect(relay.chamadas, 0);
    });

    test('salvar grava a credencial nova e avisa o computador', () async {
      await parearELer();
      await cubit.salvarAdicionar(nome: ' Exemplo novo ', usuario: 'usuario-ficticio', senha: 'senha-ficticia');
      expect(cubit.state.fase, FasePareamentoDev.concluido);
      expect(cubit.state.aviso, contains('computador avisado'));
      expect(relay.chamadas, 1);
      expect(utf8.decode(hpke.claro!), isNot(contains('senha-ficticia')));
      final nova = credenciais.itens.last;
      expect(nova.nome, 'Exemplo novo');
      expect(nova.origensPermitidas, ['https://exemplo.test']);
      expect(nova.campos.map((c) => c.tipo), [TipoCampoCredencial.usuario, TipoCampoCredencial.senha]);
    });

    test('usuário vazio grava só a senha', () async {
      await parearELer();
      await cubit.salvarAdicionar(nome: 'Exemplo', usuario: ' ', senha: 'senha-ficticia');
      expect(credenciais.itens.last.campos.map((c) => c.tipo), [TipoCampoCredencial.senha]);
    });

    test('sem nome ou senha não salva e continua na tela', () async {
      await parearELer();
      await cubit.salvarAdicionar(nome: 'Exemplo', usuario: 'usuario-ficticio', senha: '');
      expect(cubit.state.fase, FasePareamentoDev.aguardandoAdicionar);
      expect(cubit.state.aviso, isNotEmpty);
      expect(credenciais.itens, hasLength(1));
      expect(relay.chamadas, 0);
    });

    test('biometria negada não salva nem avisa', () async {
      await parearELer();
      bio.ok = false;
      await cubit.salvarAdicionar(nome: 'Exemplo', usuario: 'usuario-ficticio', senha: 'senha-ficticia');
      expect(cubit.state.fase, FasePareamentoDev.encerrado);
      expect(credenciais.itens, hasLength(1));
      expect(relay.chamadas, 0);
    });

    test('cancelar não envia nada', () async {
      await parearELer();
      cubit.cancelarAdicionar();
      expect(cubit.state.fase, FasePareamentoDev.encerrado);
      expect(credenciais.itens, hasLength(1));
      expect(relay.chamadas, 0);
    });

    testWidgets('tela: mostra o site, gera senha e salva', (tester) async {
      await tester.runAsync(parearELer);
      await tester.pumpWidget(
        MaterialApp(
          theme: TemaCofre.escuro(),
          home: BlocProvider.value(
            value: cubit,
            child: PareamentoDevPage(leitor: LeitorQrDev(leitor)),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const Key('texto-origem')), findsOneWidget);
      expect(find.byKey(const Key('texto-contas-existentes')), findsOneWidget);
      expect(find.byKey(const Key('texto-origem-travada')), findsOneWidget);
      expect(find.byKey(const Key('aviso-dominio-suspeito')), findsNothing);

      final senha = find.descendant(of: find.byKey(const Key('campo-senha')), matching: find.byType(EditableText));
      await tester.ensureVisible(find.byKey(const Key('botao-gerar-senha')));
      await tester.tap(find.byKey(const Key('botao-gerar-senha')));
      await tester.pump();
      expect(tester.widget<EditableText>(senha).controller.text, hasLength(20));

      await tester.enterText(find.byKey(const Key('campo-nome')), 'Exemplo novo');
      await tester.ensureVisible(find.byKey(const Key('botao-salvar-adicionar')));
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('botao-salvar-adicionar')));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      expect(cubit.state.fase, FasePareamentoDev.concluido);
      expect(credenciais.itens.last.nome, 'Exemplo novo');
    });

    test('QR de adicionar de dispositivo não pareado é recusado', () async {
      await ler(qrAdicionar);
      expect(cubit.state.fase, FasePareamentoDev.lendo);
      expect(cubit.state.aviso, isNotEmpty);
    });
  });

  test('fechar o cubit para a câmera', () async {
    await cubit.close();
    expect(leitor.parado, isTrue);
  });

  group('domínio parecido', () {
    Future<void> parear() => repo.gravar(
      ParceiroPareado(
        idDispositivo: idDispositivo,
        chaveIdentidade: chaveIdentidade,
        nome: 'Extensão',
        pareadoEmUtc: DateTime.utc(2026),
      ),
    );

    test('conta da origem existe: sem aviso', () async {
      await parear();
      await ler(log['qr']! as String);
      expect(cubit.state.parecido, isNull);
    });

    test('sem conta, mas imita um site salvo: avisa no login e no adicionar', () async {
      await cubit.close();
      cubit = montar(itens: [_credencial('https://exernplo.test')]);
      await parear();
      await ler(log['qr']! as String);
      expect(cubit.state.fase, FasePareamentoDev.aguardandoLogin);
      expect(cubit.state.parecido?.salvo, 'exernplo.test');
      expect(cubit.state.parecido?.pedido, 'exemplo.test');

      cubit.recusarLogin();
      cubit.recomecar();
      await ler((v['adicionar']! as Map)['qr']! as String);
      expect(cubit.state.fase, FasePareamentoDev.aguardandoAdicionar);
      expect(cubit.state.parecido?.salvo, 'exernplo.test');
    });

    testWidgets('tela de login suspeita: aviso crítico e só o botão de recusar', (tester) async {
      await tester.runAsync(() async {
        await cubit.close();
        cubit = montar(itens: [_credencial('https://exernplo.test')]);
        await parear();
        await ler(log['qr']! as String);
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: TemaCofre.escuro(),
          home: BlocProvider.value(
            value: cubit,
            child: PareamentoDevPage(leitor: LeitorQrDev(leitor)),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Este endereço parece falso'), findsOneWidget);
      expect(find.byKey(const Key('aviso-dominio-suspeito')), findsOneWidget);
      expect(find.byKey(const Key('botao-confirmar-login')), findsNothing);
      expect(find.byKey(const Key('botao-recusar-login')), findsOneWidget);
    });

    testWidgets('tela de adicionar suspeita: aviso crítico e salvar continua', (tester) async {
      await tester.runAsync(() async {
        await cubit.close();
        cubit = montar(itens: [_credencial('https://exernplo.test')]);
        await parear();
        await ler((v['adicionar']! as Map)['qr']! as String);
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: TemaCofre.escuro(),
          home: BlocProvider.value(
            value: cubit,
            child: PareamentoDevPage(leitor: LeitorQrDev(leitor)),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const Key('aviso-dominio-suspeito')), findsOneWidget);
      expect(find.byKey(const Key('texto-origem-travada')), findsOneWidget);
      expect(find.byKey(const Key('botao-salvar-adicionar')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
