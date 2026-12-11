import 'dart:typed_data';

import '../errors/app.exception.dart';
import 'crc32.util.dart';
import 'fragmento.model.dart';
import 'limites_transporte.model.dart';

abstract final class CodificadorFragmentos {
  /// Divide [mensagem] em quadros de até [tamanhoCarga] bytes (padrão: [LimitesTransporte.cargaMaxima]).
  /// [idTransferencia] vem de [FonteAleatoria] (hex). Lança [ExcecaoProtocolo] se passar dos [limites].
  static List<String> codificar(
    Uint8List mensagem, {
    required String idTransferencia,
    int? tamanhoCarga,
    LimitesTransporte limites = LimitesTransporte.padrao,
  }) {
    final carga = tamanhoCarga ?? limites.cargaMaxima;
    if (carga < 1 || carga > limites.cargaMaxima) throw ArgumentError.value(carga, 'tamanhoCarga');
    if (mensagem.length > limites.envelopeMaximo) throw const ExcecaoProtocolo(causaSegura: 'mensagem_grande');
    final total = mensagem.isEmpty ? 1 : (mensagem.length + carga - 1) ~/ carga;
    if (total > limites.quadrosMaximo) throw const ExcecaoProtocolo(causaSegura: 'mensagem_grande');
    final crc = Crc32.calcular(mensagem);
    return [
      for (var i = 0; i < total; i++)
        Fragmento(
          idTransferencia: idTransferencia,
          indice: i,
          total: total,
          crcMensagem: crc,
          carga: Uint8List.sublistView(mensagem, i * carga, ((i + 1) * carga).clamp(0, mensagem.length)),
        ).codificar(),
    ];
  }
}
