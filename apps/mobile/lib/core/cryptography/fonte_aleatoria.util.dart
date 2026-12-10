import 'dart:math';
import 'dart:typed_data';

abstract interface class FonteAleatoria {
  Uint8List bytes(int quantidade);
}

/// CSPRNG do sistema operacional; nunca usar Random() comum para chaves ou tokens.
final class FonteAleatoriaSegura implements FonteAleatoria {
  FonteAleatoriaSegura() : _random = Random.secure();

  final Random _random;

  @override
  Uint8List bytes(int quantidade) => Uint8List.fromList(List.generate(quantidade, (_) => _random.nextInt(256)));
}
