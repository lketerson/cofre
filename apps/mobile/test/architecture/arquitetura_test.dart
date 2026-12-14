import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Gate da F0: regras de dependência (CONSTITUTION, WRAPPERS) e nomes nome.tipo.dart (ADR-019).
void main() {
  final arquivos = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .map((f) => (caminho: f.path.replaceAll(r'\', '/'), imports: _imports(f)))
      .toList();

  List<String> violacoes(bool Function(String caminho, String import) proibido) => [
    for (final a in arquivos)
      for (final i in a.imports)
        if (proibido(a.caminho, i)) '${a.caminho} -> $i',
  ];

  // Pacote de fornecedor -> único arquivo autorizado a importá-lo.
  const adaptadores = {
    'package:dio/': 'lib/core/http/dio.adapter.dart',
    'package:go_router/': 'lib/core/navigation/go_router.adapter.dart',
    'package:flutter_secure_storage/': 'lib/core/storage/flutter_secure_storage.adapter.dart',
    'package:mobile_scanner/': 'lib/core/qr_transport/mobile_scanner.adapter.dart',
    'package:sqlite3/': 'lib/core/storage/sqlite3.adapter.dart',
    'package:qr_flutter/': 'lib/core/qr_transport/qr_flutter.adapter.dart',
    'package:sodium/': 'lib/core/cryptography/sodium.adapter.dart',
    'package:crypto/': 'lib/core/cryptography/sha256_crypto.adapter.dart',
    'package:local_auth/': 'lib/core/biometrics/local_auth.adapter.dart',
  };

  test('pacotes de fornecedor só dentro do seu adapter', () {
    expect(
      violacoes((caminho, i) => adaptadores.entries.any((e) => i.startsWith(e.key) && caminho != e.value)),
      isEmpty,
    );
  });

  test('domain não depende de Flutter, BLoC, Dio, GoRouter, Convex, banco nem de data/presentation', () {
    const proibidos = ['package:flutter/', 'package:material_ui/', 'package:flutter_bloc/', 'package:bloc/', 'dart:ui'];
    expect(
      violacoes(
        (caminho, i) =>
            caminho.contains('/domain/') &&
            (proibidos.any(i.startsWith) ||
                adaptadores.keys.any(i.startsWith) ||
                i.contains('/data/') ||
                i.contains('/presentation/')),
      ),
      isEmpty,
    );
  });

  test('core não depende de features', () {
    expect(violacoes((caminho, i) => caminho.startsWith('lib/core/') && i.contains('features/')), isEmpty);
  });

  // Cor, espaçamento e tipografia só pelo tema (context.cores / medidas / textos); valores fixos ficam no design_system.
  test('telas não fixam cor, espaçamento nem tipografia', () {
    final proibidos = [
      RegExp(r'\bColor\(0x'),
      RegExp(r'\bColors\.'),
      RegExp(r'\bEdgeInsets\.\w+\(\s*\d'),
      RegExp(r'\bEdgeInsets\.\w+\([^)]*:\s*\d'),
      RegExp(r'\bSizedBox\((height|width):\s*\d'),
      RegExp(r'\b(fontSize|letterSpacing|fontFamily):'),
      RegExp(r'\bBorderRadius\.circular\(\s*\d'),
    ];
    final fora = [
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart') && !f.path.replaceAll(r'\', '/').startsWith('lib/core/design_system/'))
          for (final (n, linha) in f.readAsLinesSync().indexed)
            if (proibidos.any((r) => r.hasMatch(linha))) '${f.path}:${n + 1}: ${linha.trim()}',
    ];
    expect(fora, isEmpty);
  });

  test('arquivos seguem nome.tipo.dart', () {
    final nome = RegExp(r'^[a-z0-9_]+(\.[a-z0-9_]+)+\.dart$');
    final fora = [
      for (final a in arquivos)
        if (!a.caminho.endsWith('lib/main.dart') && !nome.hasMatch(a.caminho.split('/').last)) a.caminho,
    ];
    expect(fora, isEmpty);
  });
}

List<String> _imports(File arquivo) => RegExp(
  r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
  multiLine: true,
).allMatches(arquivo.readAsStringSync()).map((m) => m.group(1)!).toList();
