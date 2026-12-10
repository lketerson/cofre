import 'dart:typed_data';

import '../errors/app.exception.dart';
import 'crc32.util.dart';
import 'fragmento.model.dart';

abstract final class CodificadorFragmentos {
  /// Divide [mensagem] em quadros de até [tamanhoCarga] bytes. [idTransferencia] vem de [FonteAleatoria] (hex).
  static List<String> codificar(Uint8List mensagem, {required String idTransferencia, int tamanhoCarga = 256}) {
    if (tamanhoCarga < 1 || tamanhoCarga > Fragmento.cargaMaxima) {
      throw ArgumentError.value(tamanhoCarga, 'tamanhoCarga');
    }
    final total = mensagem.isEmpty ? 1 : (mensagem.length + tamanhoCarga - 1) ~/ tamanhoCarga;
    if (total > Fragmento.totalMaximo) throw const ExcecaoProtocolo(causaSegura: 'mensagem_grande');
    final crc = Crc32.calcular(mensagem);
    return [
      for (var i = 0; i < total; i++)
        Fragmento(
          idTransferencia: idTransferencia,
          indice: i,
          total: total,
          crcMensagem: crc,
          carga: Uint8List.sublistView(mensagem, i * tamanhoCarga, ((i + 1) * tamanhoCarga).clamp(0, mensagem.length)),
        ).codificar(),
    ];
  }
}
