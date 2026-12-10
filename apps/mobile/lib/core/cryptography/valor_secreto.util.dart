import 'dart:typed_data';

/// Envolve bytes secretos para que nunca apareçam em log, toString ou igualdade estrutural.
/// Não promete zeroização: a VM do Dart pode ter copiado os bytes.
final class ValorSecreto {
  ValorSecreto(Uint8List bytes) : _bytes = Uint8List.fromList(bytes);

  final Uint8List _bytes;

  int get tamanho => _bytes.length;

  /// Acesso explícito e com escopo; o chamador não guarda a referência.
  R usar<R>(R Function(Uint8List bytes) acao) => acao(Uint8List.view(_bytes.buffer));

  /// Melhor esforço: sobrescreve a cópia interna.
  void descartar() => _bytes.fillRange(0, _bytes.length, 0);

  @override
  String toString() => 'ValorSecreto(<redigido>)';
}
