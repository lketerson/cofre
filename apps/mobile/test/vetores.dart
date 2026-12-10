import 'dart:convert';
import 'dart:io';

/// Lê os vetores compartilhados com o TS em packages/protocol/vetores (flutter test roda em apps/mobile).
Map<String, Object?> lerVetores(String nome) =>
    jsonDecode(File('../../packages/protocol/vetores/$nome.json').readAsStringSync()) as Map<String, Object?>;
