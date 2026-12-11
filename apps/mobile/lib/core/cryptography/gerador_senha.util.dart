import 'fonte_aleatoria.util.dart';

/// Gera senhas com o CSPRNG de [FonteAleatoria]. Cada caractere sai por amostragem com rejeição (sem viés de
/// módulo), e a senha inteira é sorteada de novo até ter as quatro classes, o que mantém a distribuição
/// uniforme entre as senhas válidas.
final class GeradorSenha {
  const GeradorSenha(this._fonte);

  final FonteAleatoria _fonte;

  static const minusculas = 'abcdefghijkmnopqrstuvwxyz';
  static const maiusculas = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
  static const digitos = '23456789';
  static const simbolos = '!#\$%&*+-=?@_';
  static const _classes = [minusculas, maiusculas, digitos, simbolos];
  static final _alfabeto = _classes.join();

  String gerar({int tamanho = 20}) {
    if (tamanho < _classes.length || tamanho > 128) throw ArgumentError.value(tamanho, 'tamanho');
    while (true) {
      final senha = String.fromCharCodes(
        List.generate(tamanho, (_) => _alfabeto.codeUnitAt(_indice(_alfabeto.length))),
      );
      if (_classes.every((c) => senha.split('').any(c.contains))) return senha;
    }
  }

  int _indice(int n) {
    final limite = 256 - 256 % n;
    while (true) {
      final b = _fonte.bytes(1)[0];
      if (b < limite) return b % n;
    }
  }
}
