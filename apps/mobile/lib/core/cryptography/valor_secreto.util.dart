import 'dart:typed_data';

/// Envolve bytes secretos para que nunca apareçam em log, toString ou igualdade estrutural.
/// Não promete zeroização: a VM do Dart pode ter copiado os bytes.
final class ValorSecreto {
  ValorSecreto(Uint8List bytes) : _bytes = Uint8List.fromList(bytes);

  final Uint8List _bytes;

  int get tamanho => _bytes.length;

  /// Acesso explícito e com escopo: [acao] recebe uma cópia, zerada ao terminar (inclusive se a ação
  /// for assíncrona), então mexer nela não altera o valor e guardá-la não vaza o segredo.
  R usar<R>(R Function(Uint8List bytes) acao) {
    final copia = Uint8List.fromList(_bytes);
    try {
      final r = acao(copia);
      if (r is Future) {
        r.whenComplete(() => copia.fillRange(0, copia.length, 0)).ignore();
      } else {
        copia.fillRange(0, copia.length, 0);
      }
      return r;
    } catch (_) {
      copia.fillRange(0, copia.length, 0);
      rethrow;
    }
  }

  /// Melhor esforço: sobrescreve a cópia interna.
  void descartar() => _bytes.fillRange(0, _bytes.length, 0);

  @override
  String toString() => 'ValorSecreto(<redigido>)';
}
