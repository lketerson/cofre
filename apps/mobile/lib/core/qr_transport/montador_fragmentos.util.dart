import 'dart:typed_data';

import '../errors/app.exception.dart';
import '../protocol/relogio.util.dart';
import 'crc32.util.dart';
import 'fragmento.model.dart';
import 'limites_transporte.model.dart';

/// Reúne quadros em qualquer ordem, ignora repetidos e recusa mistura de transferências ou metadados inconsistentes.
/// Lança [ExcecaoProtocolo]; quadro inválido não corrompe o estado já montado.
/// O prazo conta do primeiro quadro aceito, pelo [Relogio] injetado; passado o prazo, tudo é recusado.
final class MontadorFragmentos {
  MontadorFragmentos({this.relogio = const RelogioSistema(), this.limites = LimitesTransporte.padrao});

  final Relogio relogio;
  final LimitesTransporte limites;
  DateTime? _inicio;
  int _bytes = 0;
  String? _id;
  int _total = 0;
  int _crcMensagem = 0;
  final Map<int, Uint8List> _cargas = {};

  int get recebidos => _cargas.length;
  int get total => _total;
  bool get completo => _total > 0 && _cargas.length == _total;
  bool get expirado => _inicio != null && relogio.agoraUtc().difference(_inicio!) > limites.prazo;

  /// Retorna true se o quadro era novo.
  bool adicionar(String texto) {
    if (expirado) throw const ExcecaoProtocolo(causaSegura: 'transferencia_expirada');
    final f = Fragmento.decodificar(texto, limites: limites);
    if (_id == null) {
      _id = f.idTransferencia;
      _total = f.total;
      _crcMensagem = f.crcMensagem;
      _inicio = relogio.agoraUtc();
    } else if (f.idTransferencia != _id || f.total != _total || f.crcMensagem != _crcMensagem) {
      throw const ExcecaoProtocolo(causaSegura: 'fragmento_outra_transferencia');
    }
    final antigo = _cargas[f.indice];
    if (antigo == null) {
      if (_bytes + f.carga.length > limites.envelopeMaximo) {
        throw const ExcecaoProtocolo(causaSegura: 'envelope_grande');
      }
      _bytes += f.carga.length;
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
