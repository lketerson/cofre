import 'dart:typed_data';

import 'package:pqforge/pqforge.dart';

import '../errors/app.exception.dart';
import 'servico_criptografia.interface.dart';
import 'valor_secreto.util.dart';

/// Adapter do pqforge (RFC 9180 em Dart puro). Único arquivo que importa o pacote.
final class PqforgeHpkeAdapter implements ServicoCriptografiaInterface {
  const PqforgeHpkeAdapter();

  static const _suite = HpkeSuite.x25519Aes256Gcm;
  static const _modo = HpkeMode.base;

  @override
  Future<ParChavesHpke> gerarParChaves() async {
    try {
      final par = await PqHpke.generateKeyPair(HpkeKem.x25519HkdfSha256);
      return ParChavesHpke(chavePublica: par.publicKey, chavePrivada: ValorSecreto(par.secretKey));
    } on Object {
      throw const ExcecaoCriptografia(causaSegura: 'gerar_par_chaves');
    }
  }

  @override
  Future<EnvelopeSelado> selar({
    required Uint8List chavePublicaDestinatario,
    required Uint8List info,
    required Uint8List aad,
    required Uint8List textoClaro,
  }) async {
    try {
      final r = await PqHpke.seal(
        suite: _suite,
        mode: _modo,
        recipientPublicKey: chavePublicaDestinatario,
        plaintext: textoClaro,
        info: info,
        aad: aad,
      );
      r.context.dispose();
      return EnvelopeSelado(chaveEncapsulada: r.enc, textoCifrado: r.ciphertext);
    } on Object {
      throw const ExcecaoCriptografia(causaSegura: 'selar');
    }
  }

  @override
  Future<Uint8List> abrir({
    required ParChavesHpke destinatario,
    required Uint8List chaveEncapsulada,
    required Uint8List info,
    required Uint8List aad,
    required Uint8List textoCifrado,
  }) async {
    try {
      return await destinatario.chavePrivada.usar((privada) async {
        final r = await PqHpke.open(
          suite: _suite,
          mode: _modo,
          enc: chaveEncapsulada,
          ciphertext: textoCifrado,
          recipientKey: HpkeKeyPair(
            kem: HpkeKem.x25519HkdfSha256,
            secretKey: privada,
            publicKey: destinatario.chavePublica,
          ),
          info: info,
          aad: aad,
        );
        r.context.dispose();
        return r.plaintext;
      });
    } on Object {
      throw const ExcecaoCriptografia(causaSegura: 'abrir');
    }
  }
}
