import 'package:flutter/services.dart';

import '../errors/app.exception.dart';
import 'servico_criptografia.interface.dart';
import 'valor_secreto.util.dart';

/// HPKE nativo por platform channel `cofre/hpke`: Tink no Android, CryptoKit no iOS (ADR-022).
/// Único arquivo que fala com o canal. Qualquer falha (nativa ou de formato) vira [ExcecaoCriptografia] sem detalhes.
final class HpkeNativoAdapter implements ServicoCriptografiaInterface {
  const HpkeNativoAdapter({this._canal = const MethodChannel('cofre/hpke')});

  final MethodChannel _canal;

  Future<T> _chamar<T>(
    String metodo,
    Map<String, Object> args,
    String causa,
    T Function(Map<Object?, Object?>) ler,
  ) async {
    try {
      return ler((await _canal.invokeMapMethod<Object?, Object?>(metodo, args))!);
    } on Object {
      throw ExcecaoCriptografia(causaSegura: causa);
    }
  }

  @override
  Future<ParChavesHpke> gerarParChaves() => _chamar(
    'gerarParChaves',
    const {},
    'gerar_par_chaves',
    (r) => ParChavesHpke(
      chavePublica: r['chavePublica']! as Uint8List,
      chavePrivada: ValorSecreto(r['chavePrivada']! as Uint8List),
    ),
  );

  @override
  Future<EnvelopeSelado> selar({
    required Uint8List chavePublicaDestinatario,
    required Uint8List info,
    required Uint8List textoClaro,
  }) => _chamar(
    'selar',
    {'chavePublica': chavePublicaDestinatario, 'info': info, 'textoClaro': textoClaro},
    'selar',
    (r) => EnvelopeSelado(chaveEncapsulada: r['enc']! as Uint8List, textoCifrado: r['ct']! as Uint8List),
  );

  @override
  Future<Uint8List> abrir({
    required ParChavesHpke destinatario,
    required Uint8List chaveEncapsulada,
    required Uint8List info,
    required Uint8List textoCifrado,
  }) async {
    try {
      return await destinatario.chavePrivada.usar(
        (privada) async => (await _canal.invokeMethod<Uint8List>('abrir', {
          'chavePublica': destinatario.chavePublica,
          'chavePrivada': privada,
          'enc': chaveEncapsulada,
          'info': info,
          'ct': textoCifrado,
        }))!,
      );
    } on Object {
      throw const ExcecaoCriptografia(causaSegura: 'abrir');
    }
  }
}
