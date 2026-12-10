// Alvo de evidência em aparelho da F2 (#28). Sem UI: só roda classes de produção e imprime linhas
// `EVIDENCIA_F2 ...` no logcat. Compilar com `-t lib/evidencia.main.dart`. Dados 100% fictícios.
// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import 'core/cryptography/criptografia_backup.interface.dart';
import 'core/cryptography/sodium.adapter.dart';
import 'core/storage/exclusao_backup.adapter.dart';
import 'core/storage/sqlite3.adapter.dart';
import 'features/credenciais/data/repositories/credencial_sqlite.repository.dart';
import 'features/credenciais/domain/entities/campo_credencial.entity.dart';
import 'features/credenciais/domain/entities/credencial.entity.dart';
import 'features/credenciais/domain/enums/tipo_campo_credencial.enum.dart';
import 'core/cryptography/valor_secreto.util.dart';

const _prefixo = 'EVIDENCIA_F2';
const _marcadorNome = 'MARCADOR-EVIDENCIA-NOME-F2';
const _marcadorSegredo = 'MARCADOR-EVIDENCIA-SEGREDO-F2';
// Mesmos parâmetros padrão do backup (ServicoBackup): Argon2id 64 MiB, 3 passes.
const _memKiB = 65536;
const _iteracoes = 3;

void _linha(String texto) => print('$_prefixo $texto');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Directory? dir;
  BancoLocalSqlite? banco;
  try {
    // systemTemp é <dados do app>/cache no Android; o irmão `files` é o domínio "file" do backup.
    dir = Directory('${Directory.systemTemp.parent.path}/files/evidencia_f2')..createSync(recursive: true);
    final caminho = '${dir.path}/cofre_evidencia.db';
    for (final f in dir.listSync()) {
      f.deleteSync(recursive: true);
    }

    final cripto = await CriptografiaBackupSodium.criar();
    final cronometro = Stopwatch()..start();
    final chave = await cripto.derivarChave(
      senha: Uint8List.fromList('senha-ficticia-evidencia'.codeUnits),
      salt: Uint8List.fromList(List.generate(CriptografiaBackupInterface.tamanhoSalt, (i) => i + 1)),
      memKiB: _memKiB,
      iteracoes: _iteracoes,
    );
    cronometro.stop();
    _linha('argon2id_ms ${cronometro.elapsedMilliseconds}');

    banco = BancoLocalSqlite.arquivo(caminho: caminho, exclusaoBackup: const ExclusaoBackupNativa());
    await chave.usar(banco.abrir);
    chave.descartar();
    final repo = RepositorioCredencialSqlite(banco);
    await repo.salvar(
      Credencial(
        id: 'evidencia-1',
        nome: _marcadorNome,
        origensPermitidas: const ['https://exemplo.test'],
        campos: [
          CampoCredencial(
            id: 'c1',
            tipo: TipoCampoCredencial.senha,
            rotulo: 'Rótulo',
            segredo: ValorSecreto(Uint8List.fromList(_marcadorSegredo.codeUnits)),
          ),
        ],
        criadoEm: DateTime.utc(2026, 12, 10),
        atualizadoEm: DateTime.utc(2026, 12, 10),
      ),
    );
    final versao = await banco.consultar('pragma cipher_version');
    _linha('cipher_version ${versao.first.values.first}');
    await banco.fechar();
    banco = null;

    final bytes = File(caminho).readAsBytesSync();
    final hex16 = [for (final b in bytes.take(16)) b.toRadixString(16).padLeft(2, '0')].join();
    _linha('primeiros_16_bytes_hex $hex16');
    final ausente = !_contem(bytes, _marcadorNome.codeUnits) && !_contem(bytes, _marcadorSegredo.codeUnits);
    _linha('marcador_ausente $ausente');
  } on Object catch (e) {
    _linha('erro ${e.runtimeType}'); // só o tipo: nada de mensagem que possa carregar dado
  } finally {
    await banco?.fechar();
    _linha('fim');
  }
}

bool _contem(Uint8List bytes, List<int> trecho) {
  for (var i = 0; i <= bytes.length - trecho.length; i++) {
    var igual = true;
    for (var j = 0; j < trecho.length && igual; j++) {
      igual = bytes[i + j] == trecho[j];
    }
    if (igual) return true;
  }
  return false;
}
