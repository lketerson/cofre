import 'dart:typed_data';

import 'package:cofre/core/cryptography/fonte_aleatoria.util.dart';
import 'package:cofre/core/cryptography/gerador_senha.util.dart';
import 'package:flutter_test/flutter_test.dart';

final class _FonteFixa implements FonteAleatoria {
  _FonteFixa(this._valores);
  final List<int> _valores;
  int _i = 0;

  @override
  Uint8List bytes(int quantidade) =>
      Uint8List.fromList(List.generate(quantidade, (_) => _valores[_i++ % _valores.length]));
}

void main() {
  const todas = GeradorSenha.minusculas + GeradorSenha.maiusculas + GeradorSenha.digitos + GeradorSenha.simbolos;

  test('tamanho padrão 20, só caracteres do alfabeto e as quatro classes', () {
    final gerador = GeradorSenha(FonteAleatoriaSegura());
    for (var i = 0; i < 200; i++) {
      final s = gerador.gerar();
      expect(s.length, 20);
      expect(s.split('').every(todas.contains), isTrue);
      for (final classe in [
        GeradorSenha.minusculas,
        GeradorSenha.maiusculas,
        GeradorSenha.digitos,
        GeradorSenha.simbolos,
      ]) {
        expect(s.split('').any(classe.contains), isTrue, reason: 'faltou classe em $i');
      }
    }
  });

  test('respeita o tamanho pedido e recusa tamanhos fora da faixa', () {
    final gerador = GeradorSenha(FonteAleatoriaSegura());
    expect(gerador.gerar(tamanho: 32).length, 32);
    expect(() => gerador.gerar(tamanho: 3), throwsArgumentError);
    expect(() => gerador.gerar(tamanho: 129), throwsArgumentError);
  });

  test('descarta bytes acima do limite (sem viés de módulo)', () {
    // Alfabeto de 69: limite = 256 - 256 % 69 = 207. 255 deve ser descartado; 0 vira o primeiro caractere.
    final s = GeradorSenha(_FonteFixa([255, 0, 25, 49, 57])).gerar(tamanho: 4);
    expect(s, '${todas[0]}${todas[25]}${todas[49]}${todas[57]}');
  });

  test('duas senhas seguidas diferem', () {
    final gerador = GeradorSenha(FonteAleatoriaSegura());
    expect(gerador.gerar(), isNot(gerador.gerar()));
  });
}
