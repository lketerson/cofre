import 'dart:typed_data';

import '../errors/app.exception.dart';
import '../protocol/base64_url.util.dart';
import 'crc32.util.dart';
import 'limites_transporte.model.dart';

/// Um quadro do QR animado. Texto: `CQ1.<id>.<indice>.<total>.<crcMensagem>.<crcCarga>.<carga base64url>`
/// (indice base 0; id e CRCs em hex minúsculo). A carga pode ser texto cifrado; nunca guarde segredo em claro aqui.
final class Fragmento {
  const Fragmento({
    required this.idTransferencia,
    required this.indice,
    required this.total,
    required this.crcMensagem,
    required this.carga,
  });

  static const prefixo = 'CQ1';

  static final _versao = RegExp(r'^CQ[0-9]+$');

  final String idTransferencia;
  final int indice;
  final int total;
  final int crcMensagem;
  final Uint8List carga;

  String codificar() =>
      '$prefixo.$idTransferencia.$indice.$total.${crcMensagem.toRadixString(16)}.'
      '${Crc32.calcular(carga).toRadixString(16)}.${CodecBase64Url.codificar(carga)}';

  /// Lança [ExcecaoProtocolo] para versão desconhecida, formato, limites ou CRC da carga inválidos.
  factory Fragmento.decodificar(String texto, {LimitesTransporte limites = LimitesTransporte.padrao}) {
    if (texto.length > limites.textoMaximo) throw const ExcecaoProtocolo(causaSegura: 'fragmento_grande');
    final p = texto.split('.');
    if (p[0] != prefixo) {
      throw ExcecaoProtocolo(causaSegura: _versao.hasMatch(p[0]) ? 'fragmento_versao' : 'fragmento_formato');
    }
    if (p.length != 7 || !RegExp(r'^[0-9a-f]{1,16}$').hasMatch(p[1])) {
      throw const ExcecaoProtocolo(causaSegura: 'fragmento_formato');
    }
    final indice = int.tryParse(p[2]);
    final total = int.tryParse(p[3]);
    final crcMensagem = int.tryParse(p[4], radix: 16);
    final crcCarga = int.tryParse(p[5], radix: 16);
    if (indice == null ||
        total == null ||
        crcMensagem == null ||
        crcCarga == null ||
        total < 1 ||
        total > limites.quadrosMaximo ||
        indice < 0 ||
        indice >= total) {
      throw const ExcecaoProtocolo(causaSegura: 'fragmento_campos');
    }
    final Uint8List carga;
    try {
      carga = CodecBase64Url.decodificar(p[6], tamanhoMaximo: limites.cargaMaxima);
    } on ExcecaoDecodificacao {
      throw const ExcecaoProtocolo(causaSegura: 'fragmento_carga');
    }
    if (Crc32.calcular(carga) != crcCarga) throw const ExcecaoProtocolo(causaSegura: 'fragmento_crc');
    return Fragmento(idTransferencia: p[1], indice: indice, total: total, crcMensagem: crcMensagem, carga: carga);
  }

  @override
  String toString() => 'Fragmento($indice/$total)';
}
