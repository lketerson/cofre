import 'dart:typed_data';

import 'package:sodium/sodium_sumo.dart';

import '../errors/app.exception.dart';
import 'assinatura.interface.dart';
import 'criptografia_backup.interface.dart';
import 'hash.interface.dart';
import 'valor_secreto.util.dart';

/// Único ponto que importa `package:sodium` (libsodium via build hooks). ADR-025.
final class CriptografiaBackupSodium implements CriptografiaBackupInterface {
  CriptografiaBackupSodium(this._sodium);

  static Future<CriptografiaBackupSodium> criar() async => CriptografiaBackupSodium(await SodiumSumoInit.init());

  final SodiumSumo _sodium;

  Aead get _aead => _sodium.crypto.aeadXChaCha20Poly1305IETF;

  @override
  Future<ValorSecreto> derivarChave({
    required Uint8List senha,
    required Uint8List salt,
    required int memKiB,
    required int iteracoes,
  }) async {
    final senhaSegura = _sodium.secureCopy(senha);
    try {
      final bytes = await _sodium.runIsolated((chaves, _) {
        final derivada = _sodium.crypto.pwhash.callRaw(
          outLen: CriptografiaBackupInterface.tamanhoChave,
          password: chaves.first.runUnlockedSync((s) => Int8List.fromList(s)),
          salt: salt,
          opsLimit: iteracoes,
          memLimit: memKiB * 1024,
          alg: CryptoPwhashAlgorithm.argon2id13,
        );
        try {
          return derivada.extractBytes();
        } finally {
          derivada.dispose();
        }
      }, secureKeys: [senhaSegura]);
      try {
        return ValorSecreto(bytes);
      } finally {
        bytes.fillRange(0, bytes.length, 0);
      }
    } on SodiumException {
      throw const ExcecaoCriptografia(causaSegura: 'kdf');
    } finally {
      senhaSegura.dispose();
    }
  }

  @override
  Uint8List cifrar({
    required ValorSecreto chave,
    required Uint8List nonce,
    required Uint8List dadosAssociados,
    required Uint8List mensagem,
  }) =>
      _comChave(chave, (k) => _aead.encrypt(message: mensagem, nonce: nonce, key: k, additionalData: dadosAssociados));

  @override
  Uint8List decifrar({
    required ValorSecreto chave,
    required Uint8List nonce,
    required Uint8List dadosAssociados,
    required Uint8List cifrado,
  }) => _comChave(
    chave,
    (k) => _aead.decrypt(cipherText: cifrado, nonce: nonce, key: k, additionalData: dadosAssociados),
  );

  Uint8List _comChave(ValorSecreto chave, Uint8List Function(SecureKey) acao) {
    final k = chave.usar(_sodium.secureCopy);
    try {
      return acao(k);
    } on SodiumException {
      throw const ExcecaoCriptografia(causaSegura: 'aead');
    } finally {
      k.dispose();
    }
  }
}

/// BLAKE2b-256 (`crypto_generichash`) da libsodium, sem chave.
final class HashBlake2bSodium implements HashInterface {
  HashBlake2bSodium(this._sodium);

  static Future<HashBlake2bSodium> criar() async => HashBlake2bSodium(await SodiumSumoInit.init());

  final SodiumSumo _sodium;

  @override
  Uint8List blake2b256(Uint8List dados) {
    try {
      return _sodium.crypto.genericHash(message: dados, outLen: 32);
    } on SodiumException {
      throw const ExcecaoCriptografia(causaSegura: 'hash');
    }
  }
}

/// Ed25519 detached (`crypto_sign_verify_detached`) da libsodium.
final class AssinaturaEd25519Sodium implements AssinaturaEd25519Interface {
  AssinaturaEd25519Sodium(this._sodium);

  static Future<AssinaturaEd25519Sodium> criar() async => AssinaturaEd25519Sodium(await SodiumSumoInit.init());

  final SodiumSumo _sodium;

  @override
  bool verificar({required Uint8List chavePublica, required Uint8List mensagem, required Uint8List assinatura}) {
    final sign = _sodium.crypto.sign;
    if (chavePublica.length != sign.publicKeyBytes || assinatura.length != sign.bytes) return false;
    try {
      return sign.verifyDetached(message: mensagem, signature: assinatura, publicKey: chavePublica);
    } on SodiumException {
      return false;
    }
  }
}
