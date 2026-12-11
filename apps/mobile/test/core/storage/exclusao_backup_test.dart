import 'dart:io';

import 'package:cofre/core/errors/app.exception.dart';
import 'package:cofre/core/storage/exclusao_backup.adapter.dart';
import 'package:cofre/core/storage/exclusao_backup.interface.dart';
import 'package:cofre/core/storage/sqlite3.adapter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Espia implements ExclusaoBackupInterface {
  _Espia({this.falha = false});
  final bool falha;
  final chamadas = <List<String>>[];

  @override
  Future<void> excluir(List<String> caminhos) async {
    chamadas.add(caminhos);
    if (falha) throw const ExcecaoArmazenamento(causaSegura: 'x');
  }
}

String _ler(String caminho) => File(caminho).readAsStringSync();

void main() {
  final chave = Uint8List.fromList(List.generate(32, (i) => i));

  group('Android: manifest e regras de extração', () {
    final manifest = _ler('android/app/src/main/AndroidManifest.xml');

    test('allowBackup desligado e regras referenciadas', () {
      expect(manifest, contains('android:allowBackup="false"'));
      expect(manifest, contains('android:dataExtractionRules="@xml/data_extraction_rules"'));
      expect(manifest, contains('android:fullBackupContent="@xml/full_backup_content"'));
    });

    test('exclusão total em cloud-backup e device-transfer', () {
      final r = _ler('android/app/src/main/res/xml/data_extraction_rules.xml');
      for (final secao in ['cloud-backup', 'device-transfer']) {
        final bloco = RegExp('<$secao>(.*?)</$secao>', dotAll: true).firstMatch(r)!.group(1)!;
        for (final d in ['root', 'file', 'database', 'sharedpref', 'external']) {
          expect(bloco, contains('<exclude domain="$d" path="." />'), reason: '$secao/$d');
        }
        expect(bloco, isNot(contains('<include')));
      }
    });

    test('fullBackupContent exclui tudo e não inclui nada', () {
      final r = _ler('android/app/src/main/res/xml/full_backup_content.xml');
      for (final d in ['root', 'file', 'database', 'sharedpref', 'external']) {
        expect(r, contains('<exclude domain="$d" path="." />'), reason: d);
      }
      expect(r, isNot(contains('<include')));
    });
  });

  group('iOS: exclusão do backup', () {
    test('o banco chama a exclusão com arquivo e diretório ao abrir', () async {
      final dir = Directory.systemTemp.createTempSync('cofre_excl_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final espia = _Espia();
      final banco = BancoLocalSqlite.arquivo(caminho: '${dir.path}/c.db', exclusaoBackup: espia);
      addTearDown(banco.fechar);
      await banco.abrir(chave);
      expect(espia.chamadas, [
        ['${dir.path}/c.db', dir.path],
      ]);
    });

    test('falha na exclusão falha fechado: banco não fica aberto', () async {
      final dir = Directory.systemTemp.createTempSync('cofre_excl_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final banco = BancoLocalSqlite.arquivo(caminho: '${dir.path}/c.db', exclusaoBackup: _Espia(falha: true));
      await expectLater(banco.abrir(chave), throwsA(isA<ExcecaoArmazenamento>()));
      expect(banco.aberto, isFalse);
    });

    test('adapter chama o canal no iOS e erro vira ExcecaoArmazenamento', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      const canal = MethodChannel('cofre/armazenamento');
      final chamadas = <MethodCall>[];
      var erro = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(canal, (c) async {
        chamadas.add(c);
        if (erro) throw PlatformException(code: 'exclusao_backup');
        return null;
      });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(canal, null),
      );
      const ios = ExclusaoBackupNativa(ios: true);
      await ios.excluir(['/a', '/']);
      expect(chamadas.single.method, 'excluirDoBackup');
      expect(chamadas.single.arguments, ['/a', '/']);
      erro = true;
      await expectLater(ios.excluir(['/a']), throwsA(isA<ExcecaoArmazenamento>()));
    });

    test('fora do iOS não chama o canal', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await const ExclusaoBackupNativa(ios: false).excluir(['/a']); // sem handler: chamar lançaria
    });
  });
}
