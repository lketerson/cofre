import 'dart:io';
import 'dart:typed_data';

import 'package:cofre/core/cryptography/servico_criptografia.interface.dart';
import 'package:cofre/core/errors/app.exception.dart';
import 'package:cofre/core/http/cliente.http.interface.dart';
import 'package:cofre/core/storage/sqlite3.adapter.dart';
import 'package:cofre/features/pareamento/data/historico_login_avulso_sqlite.repository.dart';
import 'package:cofre/features/pareamento/data/relay_pareamento_http.repository.dart';
import 'package:cofre/features/pareamento/data/repositorio_pareamentos_sqlite.repository.dart';
import 'package:cofre/features/pareamento/domain/entities/parceiro_pareado.entity.dart';
import 'package:cofre/features/pareamento/domain/entities/registro_login_avulso.entity.dart';
import 'package:flutter_test/flutter_test.dart';

import '../credenciais/apoio.fake.dart';

final class _Http implements ClienteHttpInterface {
  _Http({this.resposta, this.erro});
  final Object? resposta;
  final ExcecaoApp? erro;
  RequisicaoHttp? ultima;

  @override
  Future<RespostaHttp<T>> requisitar<T>(RequisicaoHttp requisicao, {required T Function(Object?) decodificar}) async {
    ultima = requisicao;
    if (erro != null) throw erro!;
    return RespostaHttp(dados: decodificar(resposta), codigoStatus: 200);
  }
}

void main() {
  final envelope = EnvelopeSelado(
    chaveEncapsulada: Uint8List.fromList([1, 2, 3]),
    textoCifrado: Uint8List.fromList([4, 5]),
  );

  group('RelayPareamentoHttp', () {
    test('envia o token só no corpo, nunca no caminho', () async {
      final http = _Http(resposta: {'ok': true});
      await RelayPareamentoHttp(http)
          .autorizar(idSessao: 'sessao-1', tokenEscrita: 'token-ficticio', envelope: envelope);
      final r = http.ultima!;
      expect(r.metodo, MetodoHttp.post);
      expect(r.caminho, '/login/sessions/authorize');
      expect(r.caminho.contains('token-ficticio'), isFalse);
      expect(r.corpo, {
        'sessionId': 'sessao-1',
        'writerToken': 'token-ficticio',
        'encryptedEnvelope': {'encapsulatedKey': 'AQID', 'ciphertext': 'BAU'},
      });
    });

    test('resposta sem ok:true vira ExcecaoProtocolo', () async {
      final relay = RelayPareamentoHttp(_Http(resposta: {'ok': false}));
      expect(
        () => relay.autorizar(idSessao: 's', tokenEscrita: 't', envelope: envelope),
        throwsA(isA<ExcecaoProtocolo>()),
      );
    });

    test('cancelar: POST /login/sessions/cancel com o token de escrita só no corpo', () async {
      final http = _Http(resposta: {'ok': true});
      await RelayPareamentoHttp(http).cancelar(idSessao: 'sessao-1', tokenEscrita: 'token-ficticio');
      final r = http.ultima!;
      expect(r.metodo, MetodoHttp.post);
      expect(r.caminho, '/login/sessions/cancel');
      expect(r.corpo, {'sessionId': 'sessao-1', 'token': 'token-ficticio', 'papel': 'escritor'});
    });

    test('falha de rede propaga como ExcecaoApp', () async {
      final relay = RelayPareamentoHttp(_Http(erro: const ExcecaoRede(causaSegura: 'badResponse')));
      expect(() => relay.autorizar(idSessao: 's', tokenEscrita: 't', envelope: envelope), throwsA(isA<ExcecaoRede>()));
    });
  });

  group('RepositorioPareamentosSqlite', () {
    late Directory dir;
    late BancoLocalSqlite banco;
    late RepositorioPareamentosSqlite repo;
    final chave = Uint8List.fromList(List.generate(32, (i) => i + 3));

    setUp(() async {
      dir = Directory.systemTemp.createTempSync('cofre_pareamentos_');
      banco = BancoLocalSqlite.arquivo(caminho: '${dir.path}/cofre.db', exclusaoBackup: ExclusaoBackupNula());
      await banco.abrir(chave);
      repo = RepositorioPareamentosSqlite(banco);
    });
    tearDown(() async {
      await banco.fechar();
      dir.deleteSync(recursive: true);
    });

    ParceiroPareado par(String id, String chaveId) => ParceiroPareado(
      idDispositivo: id,
      chaveIdentidade: chaveId,
      nome: 'Extensão fictícia',
      pareadoEmUtc: DateTime.utc(2026, 12, 10, 12),
    );

    test('vazio, grava, lê e substitui o mesmo dispositivo', () async {
      expect(await repo.identidades(), isEmpty);
      await repo.gravar(par('d1', 'k1'));
      await repo.gravar(par('d2', 'k2'));
      expect(await repo.identidades(), {'d1': 'k1', 'd2': 'k2'});
      await repo.gravar(par('d1', 'k9'));
      expect((await repo.identidades())['d1'], 'k9');
    });

    test('persiste ao reabrir o banco', () async {
      await repo.gravar(par('d1', 'k1'));
      await banco.fechar();
      await banco.abrir(chave);
      expect(await RepositorioPareamentosSqlite(banco).identidades(), {'d1': 'k1'});
    });
  });

  group('HistoricoLoginAvulsoSqlite', () {
    late Directory dir;
    late BancoLocalSqlite banco;
    final chave = Uint8List.fromList(List.generate(32, (i) => i + 5));

    setUp(() async {
      dir = Directory.systemTemp.createTempSync('cofre_historico_');
      banco = BancoLocalSqlite.arquivo(caminho: '${dir.path}/cofre.db', exclusaoBackup: ExclusaoBackupNula());
      await banco.abrir(chave);
    });
    tearDown(() async {
      await banco.fechar();
      dir.deleteSync(recursive: true);
    });

    test('grava só origem e data, persiste e ignora repetidos na importação', () async {
      final r1 = RegistroLoginAvulso(origem: 'https://exemplo.test', emUtc: DateTime.utc(2026, 12, 1, 10));
      final r2 = RegistroLoginAvulso(origem: 'https://outro.test', emUtc: DateTime.utc(2026, 12, 2, 10));
      await HistoricoLoginAvulsoSqlite(banco).registrar(r1);
      await banco.fechar();
      await banco.abrir(chave);
      final repo = HistoricoLoginAvulsoSqlite(banco);
      await repo.importar([r1, r2]);
      expect(await repo.listar(), [r1, r2]);
      final colunas = await banco.consultar('select name from pragma_table_info(?)', ['historico_login_avulso']);
      expect([for (final c in colunas) c['name']], ['origem', 'em']);
    });
  });
}
