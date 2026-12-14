import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cofre/core/cryptography/criptografia_backup.interface.dart';
import 'package:cofre/core/cryptography/sodium.adapter.dart';
import 'package:cofre/core/cryptography/valor_secreto.util.dart';
import 'package:cofre/core/errors/app.failure.dart';
import 'package:cofre/features/backup/domain/entities/cabecalho_backup.entity.dart';
import 'package:cofre/features/backup/domain/services/backup.service.dart';
import 'package:cofre/features/credenciais/data/repositories/credencial_memoria.repository.dart';
import 'package:cofre/features/credenciais/domain/entities/credencial.entity.dart';
import 'package:cofre/features/credenciais/domain/enums/tipo_campo_credencial.enum.dart';
import 'package:cofre/features/pareamento/domain/entities/registro_login_avulso.entity.dart';
import 'package:cofre/features/pareamento/domain/services/historico_login_avulso.interface.dart';
import 'package:flutter_test/flutter_test.dart';

import '../credenciais/apoio.fake.dart';

const _senha = 'frase-ficticia-longa-1';

/// Falha na N-ésima chamada de salvar (1-based), como disco cheio no meio da importação.
class _RepositorioSemEspaco extends RepositorioCredencialMemoria {
  int chamadas = 0;
  int falharNa = 0;

  /// A gravação do lote falha (o repositório garante tudo-ou-nada; o rollback real é testado com SQLCipher).
  @override
  Future<void> salvarLote(List<Credencial> credenciais) async {
    if (++chamadas == falharNa) throw const FileSystemException('No space left on device', '', OSError('', 28));
    return super.salvarLote(credenciais);
  }
}

/// Conta derivações para provar que parâmetros maliciosos são recusados antes de gastar memória.
class _CriptoEspia implements CriptografiaBackupInterface {
  _CriptoEspia(this._real);
  final CriptografiaBackupInterface _real;
  int derivacoes = 0;

  @override
  Future<ValorSecreto> derivarChave({
    required Uint8List senha,
    required Uint8List salt,
    required int memKiB,
    required int iteracoes,
  }) {
    derivacoes++;
    return _real.derivarChave(senha: senha, salt: salt, memKiB: memKiB, iteracoes: iteracoes);
  }

  @override
  Uint8List cifrar({
    required ValorSecreto chave,
    required Uint8List nonce,
    required Uint8List dadosAssociados,
    required Uint8List mensagem,
  }) => _real.cifrar(chave: chave, nonce: nonce, dadosAssociados: dadosAssociados, mensagem: mensagem);

  @override
  Uint8List decifrar({
    required ValorSecreto chave,
    required Uint8List nonce,
    required Uint8List dadosAssociados,
    required Uint8List cifrado,
  }) => _real.decifrar(chave: chave, nonce: nonce, dadosAssociados: dadosAssociados, cifrado: cifrado);
}

Credencial _cred(String id, String valor, {String nome = 'Banco fictício'}) => Credencial(
  id: id,
  nome: nome,
  origensPermitidas: const ['https://exemplo.test'],
  campos: [
    campoFicticio(id: 'u', tipo: TipoCampoCredencial.usuario, valor: 'usuario-$id'),
    campoFicticio(id: 's', valor: valor),
  ],
  criadoEm: DateTime.utc(2026, 1, 2, 3),
  atualizadoEm: DateTime.utc(2026, 2, 3, 4),
);

Future<String> _segredo(RepositorioCredencialMemoria r, String id, String campo) async {
  final c = (await r.obter(id))!;
  return c.campos.firstWhere((f) => f.id == campo).segredo.usar((b) => utf8.decode(b));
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

Matcher _falha(MotivoFalhaBackup m) => throwsA(isA<FalhaBackup>().having((f) => f.motivo, 'motivo', m));

void main() {
  late CriptografiaBackupSodium sodium;
  late _CriptoEspia cripto;
  late RepositorioCredencialMemoria repo;
  late ServicoBackup servico;
  late _Historico historico;

  setUpAll(() async => sodium = await CriptografiaBackupSodium.criar());

  setUp(() async {
    cripto = _CriptoEspia(sodium);
    repo = RepositorioCredencialMemoria();
    // Parâmetros mínimos aceitos na importação, para o teste ser rápido.
    historico = _Historico();
    servico = ServicoBackup(
      repo,
      cripto,
      FonteFalsa(),
      historico: historico,
      memKiB: CabecalhoBackup.memKiBMin,
      iteracoes: CabecalhoBackup.iteracoesMin,
    );
    await repo.salvar(_cred('id-1', 'segredo-ficticio-1'));
    await repo.salvar(_cred('id-2', 'segredo-ficticio-2', nome: 'Email fictício'));
  });

  // Usa uma fonte diferente a cada chamada para nunca repetir salt/nonce entre exportações do mesmo teste.
  Future<Uint8List> exportar() => servico.exportar(_senha);

  test('GATE F2 — recuperação: exportar, apagar tudo, importar, conferir', () async {
    final arquivo = await exportar();
    await repo.excluir('id-1');
    await repo.excluir('id-2');
    expect(await repo.listarResumos(), isEmpty);

    final r = await servico.importar(arquivo, _senha);

    expect((r.importadas, r.substituidas, r.ignoradas), (2, 0, 0));
    final c = (await repo.obter('id-2'))!;
    expect(c.nome, 'Email fictício');
    expect(c.origensPermitidas, ['https://exemplo.test']);
    expect(c.criadoEm, DateTime.utc(2026, 1, 2, 3));
    expect(c.atualizadoEm, DateTime.utc(2026, 2, 3, 4));
    expect(await _segredo(repo, 'id-1', 's'), 'segredo-ficticio-1');
    expect(await _segredo(repo, 'id-2', 'u'), 'usuario-id-2');
  });

  test('o arquivo não contém nada em claro', () async {
    final texto = latin1.decode(await exportar());
    for (final s in ['segredo-ficticio', 'usuario-id', 'Banco', 'exemplo.test', 'id-1']) {
      expect(texto.contains(s), isFalse, reason: s);
    }
  });

  test('exportações do mesmo cofre diferem (salt e nonce novos)', () async {
    expect(await exportar(), isNot(await exportar()));
  });

  test('senha curta é recusada na exportação', () {
    expect(servico.exportar('curta'), _falha(MotivoFalhaBackup.senhaFraca));
  });

  test('senha errada', () async {
    final arquivo = await exportar();
    await expectLater(servico.importar(arquivo, 'outra-senha-ficticia'), _falha(MotivoFalhaBackup.autenticacao));
  });

  group('adulteração', () {
    late Uint8List arquivo;
    setUp(() async {
      arquivo = await exportar();
      cripto.derivacoes = 0; // a exportação também deriva
    });

    Uint8List com(int pos) => Uint8List.fromList(arquivo)..[pos] ^= 0x01;

    test('cada região do cabeçalho: salt, nonce e os campos autenticados', () async {
      // salt (20..35), nonce (37..60) e o corpo não mudam a validade dos parâmetros: só a AEAD pega.
      for (final pos in [20, 35, 37, 60]) {
        await expectLater(
          servico.importar(com(pos), _senha),
          _falha(MotivoFalhaBackup.autenticacao),
          reason: 'byte $pos',
        );
      }
      // magic
      await expectLater(servico.importar(com(0), _senha), _falha(MotivoFalhaBackup.arquivoInvalido));
      // memKiB 65536 -> 65537 mantém os limites mas muda a chave e o AD: autenticação falha
      await expectLater(servico.importar(com(14), _senha), _falha(MotivoFalhaBackup.autenticacao));
    });

    test('corpo (texto cifrado e tag)', () async {
      await expectLater(servico.importar(com(CabecalhoBackup.tamanho), _senha), _falha(MotivoFalhaBackup.autenticacao));
      await expectLater(servico.importar(com(arquivo.length - 1), _senha), _falha(MotivoFalhaBackup.autenticacao));
    });

    test('truncamento', () async {
      await expectLater(servico.importar(Uint8List(0), _senha), _falha(MotivoFalhaBackup.arquivoInvalido));
      await expectLater(servico.importar(arquivo.sublist(0, 30), _senha), _falha(MotivoFalhaBackup.arquivoInvalido));
      await expectLater(
        servico.importar(arquivo.sublist(0, CabecalhoBackup.tamanhoMinimoArquivo - 1), _senha),
        _falha(MotivoFalhaBackup.arquivoInvalido),
      );
      await expectLater(
        servico.importar(arquivo.sublist(0, arquivo.length - 1), _senha),
        _falha(MotivoFalhaBackup.autenticacao),
      );
      await expectLater(
        servico.importar(arquivo.sublist(0, arquivo.length - 40), _senha),
        _falha(MotivoFalhaBackup.autenticacao),
      );
    });

    test('acréscimo ao fim', () async {
      await expectLater(
        servico.importar(Uint8List.fromList([...arquivo, 0]), _senha),
        _falha(MotivoFalhaBackup.autenticacao),
      );
    });

    test('versão antiga ou desconhecida do formato, KDF e AEAD', () async {
      Uint8List com16(int v) => Uint8List.fromList(arquivo)..buffer.asByteData().setUint16(8, v);
      await expectLater(servico.importar(com16(0), _senha), _falha(MotivoFalhaBackup.formatoNaoSuportado));
      await expectLater(servico.importar(com16(2), _senha), _falha(MotivoFalhaBackup.formatoNaoSuportado));
      await expectLater(
        servico.importar(Uint8List.fromList(arquivo)..[10] = 2, _senha),
        _falha(MotivoFalhaBackup.formatoNaoSuportado),
      );
      await expectLater(
        servico.importar(Uint8List.fromList(arquivo)..[36] = 2, _senha),
        _falha(MotivoFalhaBackup.formatoNaoSuportado),
      );
    });

    test('parâmetros maliciosos são recusados antes de derivar a chave', () async {
      Uint8List com32(int pos, int v) => Uint8List.fromList(arquivo)..buffer.asByteData().setUint32(pos, v);
      final casos = [
        com32(11, 4 * 1024 * 1024), // 4 GiB de memória
        com32(11, CabecalhoBackup.memKiBMax + 1),
        com32(11, CabecalhoBackup.memKiBMin - 1),
        com32(15, 0xFFFFFFFF), // iterações
        com32(15, CabecalhoBackup.iteracoesMax + 1),
        com32(15, 1),
        Uint8List.fromList(arquivo)..[19] = 4, // paralelismo
      ];
      for (final c in casos) {
        await expectLater(servico.importar(c, _senha), _falha(MotivoFalhaBackup.parametrosInseguros));
      }
      expect(cripto.derivacoes, 0);
    });

    test('arquivo acima do teto de tamanho', () async {
      final grande = Uint8List(CabecalhoBackup.tamanhoMaximoArquivo + 1)..setAll(0, arquivo);
      await expectLater(servico.importar(grande, _senha), _falha(MotivoFalhaBackup.arquivoInvalido));
      expect(cripto.derivacoes, 0);
    });
  });

  group('conflito por UUID', () {
    late Uint8List arquivo;
    setUp(() async {
      arquivo = await exportar();
      await repo.salvar(_cred('id-1', 'valor-local-diferente'));
      await repo.excluir('id-2');
    });

    test('cancelar (padrão): nada muda', () async {
      await expectLater(servico.importar(arquivo, _senha), _falha(MotivoFalhaBackup.conflito));
      expect(await _segredo(repo, 'id-1', 's'), 'valor-local-diferente');
      expect(await repo.existe('id-2'), isFalse);
    });

    test('manter existentes: só entra o que falta', () async {
      final r = await servico.importar(arquivo, _senha, politica: PoliticaConflito.manterExistentes);
      expect((r.importadas, r.substituidas, r.ignoradas), (1, 0, 1));
      expect(await _segredo(repo, 'id-1', 's'), 'valor-local-diferente');
      expect(await repo.existe('id-2'), isTrue);
    });

    test('substituir: o arquivo vence', () async {
      final r = await servico.importar(arquivo, _senha, politica: PoliticaConflito.substituir);
      expect((r.importadas, r.substituidas, r.ignoradas), (1, 1, 0));
      expect(await _segredo(repo, 'id-1', 's'), 'segredo-ficticio-1');
    });
  });

  group('sem espaço no armazenamento: a importação é desfeita por inteiro', () {
    test('cofre vazio: nada sobra', () async {
      final arquivo = await exportar();
      final cheio = _RepositorioSemEspaco()..falharNa = 1;
      final s = ServicoBackup(
        cheio,
        sodium,
        FonteFalsa(),
        historico: _Historico(),
        memKiB: CabecalhoBackup.memKiBMin,
        iteracoes: 2,
      );
      await expectLater(s.importar(arquivo, _senha), _falha(MotivoFalhaBackup.armazenamento));
      expect(await cheio.listarResumos(), isEmpty);
    });

    test('com substituição: o estado anterior volta', () async {
      final arquivo = await exportar();
      final cheio = _RepositorioSemEspaco();
      await cheio.salvar(_cred('id-1', 'valor-local-diferente'));
      await cheio.salvar(_cred('id-3', 'outro-local'));
      cheio
        ..chamadas = 0
        ..falharNa = 1;
      final s = ServicoBackup(
        cheio,
        sodium,
        FonteFalsa(),
        historico: _Historico(),
        memKiB: CabecalhoBackup.memKiBMin,
        iteracoes: 2,
      );
      await expectLater(
        s.importar(arquivo, _senha, politica: PoliticaConflito.substituir),
        _falha(MotivoFalhaBackup.armazenamento),
      );
      expect((await cheio.listarResumos()).map((r) => r.id).toSet(), {'id-1', 'id-3'});
      expect(await _segredo(cheio, 'id-1', 's'), 'valor-local-diferente');
    });
  });

  /// Arquivo legítimo (cifrado com a senha) com o JSON dado.
  Future<Uint8List> arquivoDe(Map<String, Object?> conteudo) async {
    final cabecalho = CabecalhoBackup(
      memKiB: CabecalhoBackup.memKiBMin,
      iteracoes: 2,
      salt: Uint8List(16),
      nonce: Uint8List(24),
    );
    final bytesCab = cabecalho.codificar();
    final chave = await sodium.derivarChave(
      senha: Uint8List.fromList(_senha.codeUnits),
      salt: cabecalho.salt,
      memKiB: cabecalho.memKiB,
      iteracoes: 2,
    );
    final cifrado = sodium.cifrar(
      chave: chave,
      nonce: cabecalho.nonce,
      dadosAssociados: bytesCab,
      mensagem: Uint8List.fromList(utf8.encode(jsonEncode(conteudo))),
    );
    return Uint8List.fromList([...bytesCab, ...cifrado]);
  }

  Map<String, Object?> credencialJson(String id) => {
    'id': id,
    'nome': 'Conta fictícia',
    'origensPermitidas': ['https://a.test'],
    'criadoEm': '2026-01-01T00:00:00Z',
    'atualizadoEm': '2026-01-01T00:00:00Z',
    'campos': <Object>[
      {'id': 's', 'tipo': 'senha', 'rotulo': 'Senha', 'segredo': base64Encode(utf8.encode('segredo-ficticio'))},
    ],
  };

  test('conteúdo autenticado mas fora do esquema é recusado sem tocar no cofre', () async {
    // Nome vazio viola as regras do cadastro.
    final arquivo = await arquivoDe({
      'schemaVersion': 1,
      'credenciais': [
        {...credencialJson('x'), 'nome': ' '},
      ],
    });
    await expectLater(
      servico.importar(arquivo, _senha, politica: PoliticaConflito.substituir),
      _falha(MotivoFalhaBackup.arquivoInvalido),
    );
    expect((await repo.listarResumos()).length, 2);
  });

  group('histórico de login avulso', () {
    final registro = RegistroLoginAvulso(origem: 'https://exemplo.test', emUtc: DateTime.utc(2026, 12, 1, 9, 30));

    test('vai no backup (só site e data) e volta na importação, sem duplicar', () async {
      historico.registros.add(registro);
      final arquivo = await exportar();
      historico.registros.clear();
      await servico.importar(arquivo, _senha, politica: PoliticaConflito.manterExistentes);
      await servico.importar(arquivo, _senha, politica: PoliticaConflito.manterExistentes);
      expect(historico.registros, [registro]);
    });

    test('backup antigo, sem a chave do histórico, importa igual', () async {
      final arquivo = await arquivoDe({
        'schemaVersion': 1,
        'credenciais': [credencialJson('antigo')],
      });
      final r = await servico.importar(arquivo, _senha);
      expect(r.importadas, 1);
      expect(historico.registros, isEmpty);
    });

    test('histórico malformado recusa o arquivo sem tocar no cofre', () async {
      final arquivo = await arquivoDe({
        'schemaVersion': 1,
        'credenciais': [credencialJson('novo')],
        ServicoBackup.chaveHistorico: [
          {'origem': 'nao-e-origem', 'em': '2026-12-01T09:30:00.000Z'},
        ],
      });
      await expectLater(servico.importar(arquivo, _senha), _falha(MotivoFalhaBackup.arquivoInvalido));
      expect((await repo.listarResumos()).length, 2);
      expect(historico.registros, isEmpty);
    });
  });
}
