import 'dart:typed_data';

import '../errors/app.exception.dart';
import 'crc32.util.dart';
import 'fragmento.model.dart';

/// Reúne quadros em qualquer ordem, ignora repetidos e recusa mistura de transferências ou metadados inconsistentes.
/// Lança [ExcecaoProtocolo]; quadro inválido não corrompe o estado já montado.
final class MontadorFragmentos {
  String? _id;
  int _total = 0;
  int _crcMensagem = 0;
  final Map<int, Uint8List> _cargas = {};

  int get recebidos => _cargas.length;
  int get total => _total;
  bool get completo => _total > 0 && _cargas.length == _total;

  /// Retorna true se o quadro era novo.
  bool adicionar(String texto) {
    final f = Fragmento.decodificar(texto);
    if (_id == null) {
      _id = f.idTransferencia;
      _total = f.total;
      _crcMensagem = f.crcMensagem;
    } else if (f.idTransferencia != _id || f.total != _total || f.crcMensagem != _crcMensagem) {
      throw const ExcecaoProtocolo(causaSegura: 'fragmento_outra_transferencia');
    }
    final antigo = _cargas[f.indice];
    if (antigo == null) {
      _cargas[f.indice] = f.carga;
      return true;
    }
    if (!_iguais(antigo, f.carga)) throw const ExcecaoProtocolo(causaSegura: 'fragmento_conflito');
    return false;
  }

  /// Só depois de [completo]; confere o CRC da mensagem inteira.
  Uint8List montar() {
    if (!completo) throw const ExcecaoProtocolo(causaSegura: 'mensagem_incompleta');
    final b = BytesBuilder(copy: false);
    for (var i = 0; i < _total; i++) {
      b.add(_cargas[i]!);
    }
    final m = b.takeBytes();
    if (Crc32.calcular(m) != _crcMensagem) throw const ExcecaoProtocolo(causaSegura: 'mensagem_crc');
    return m;
  }

  @override
  String toString() => 'MontadorFragmentos($recebidos/$_total)';

  static bool _iguais(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
