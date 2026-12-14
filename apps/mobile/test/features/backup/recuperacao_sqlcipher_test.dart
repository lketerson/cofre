import 'dart:io';
import 'dart:typed_data';

import 'package:cofre/core/cryptography/sodium.adapter.dart';
import 'package:cofre/core/storage/sqlite3.adapter.dart';
import 'package:cofre/features/backup/domain/entities/cabecalho_backup.entity.dart';
import 'package:cofre/features/backup/domain/services/backup.service.dart';
import 'package:cofre/features/credenciais/data/repositories/credencial_sqlite.repository.dart';
import 'package:cofre/features/credenciais/domain/entities/credencial.entity.dart';
import 'package:cofre/features/pareamento/data/historico_login_avulso_sqlite.repository.dart';
import 'package:cofre/features/pareamento/domain/entities/registro_login_avulso.entity.dart';
import 'package:flutter_test/flutter_test.dart';

import '../credenciais/apoio.fake.dart';

const _senha = 'frase-ficticia-longa-1';

Credencial _cred(String id) => Credencial(
  id: id,
  nome: 'Conta fictícia $id',
  origensPermitidas: const ['https://exemplo.test'],
  campos: [campoFicticio(id: 's', valor: 'segredo-ficticio-$id')],
  criadoEm: DateTime.utc(2026, 1, 2),
  atualizadoEm: DateTime.utc(2026, 2, 3),
);

/// Gate F2 de ponta a ponta: cofre em SQLCipher, exporta, perde o aparelho (banco e chave), importa num
/// banco novo com outra chave e confere.
void main() {
  test('GATE F2 — recuperação com SQLCipher: exportar, apagar o banco, importar em banco novo', () async {
    final dir = Directory.systemTemp.createTempSync('cofre_recuperacao_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final sodium = await CriptografiaBackupSodium.criar();

    Future<(BancoLocalSqlite, RepositorioCredencialSqlite, ServicoBackup, HistoricoLoginAvulsoSqlite)> abrir(
      String nome,
      int semente,
    ) async {
      final banco = BancoLocalSqlite.arquivo(caminho: '${dir.path}/$nome', exclusaoBackup: ExclusaoBackupNula());
      await banco.abrir(Uint8List.fromList(List.generate(32, (i) => i + semente)));
      final repo = RepositorioCredencialSqlite(banco);
      final historico = HistoricoLoginAvulsoSqlite(banco);
      final servico = ServicoBackup(
        repo,
        sodium,
        FonteFalsa(),
        historico: historico,
        memKiB: CabecalhoBackup.memKiBMin,
        iteracoes: CabecalhoBackup.iteracoesMin,
      );
      return (banco, repo, servico, historico);
    }

    final (antigo, repoAntigo, servicoAntigo, historicoAntigo) = await abrir('antigo.db', 1);
    final avulso = RegistroLoginAvulso(origem: 'https://exemplo.test', emUtc: DateTime.utc(2026, 12, 1, 9));
    await historicoAntigo.registrar(avulso);
    final originais = [_cred('1'), _cred('2')];
    for (final c in originais) {
      await repoAntigo.salvar(c);
    }
    final arquivo = await servicoAntigo.exportar(_senha);
    await antigo.fechar();
    File('${dir.path}/antigo.db').deleteSync();

    final (novo, repoNovo, servicoNovo, historicoNovo) = await abrir('novo.db', 100);
    addTearDown(novo.fechar);
    final r = await servicoNovo.importar(arquivo, _senha);

    expect((r.importadas, r.substituidas, r.ignoradas), (2, 0, 0));
    for (final o in originais) {
      final lida = (await repoNovo.obter(o.id))!;
      expect(lida, o);
      expect(lida.campos.single.segredo.usar(String.fromCharCodes), 'segredo-ficticio-${o.id}');
    }
    expect(await historicoNovo.listar(), [avulso]);
  });
}
