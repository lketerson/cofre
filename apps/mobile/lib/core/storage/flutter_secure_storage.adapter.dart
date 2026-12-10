import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../errors/app.exception.dart';
import '../protocol/base64_url.util.dart';
import 'seguro.storage.interface.dart';

/// Keystore no Android e Keychain no iOS. Bytes são guardados como base64url; chaves nunca vão ao log.
class ArmazenamentoSeguroFlutter implements ArmazenamentoSeguroInterface {
  ArmazenamentoSeguroFlutter({FlutterSecureStorage? armazenamento})
    : _armazenamento =
          armazenamento ??
          const FlutterSecureStorage(
            // Só no aparelho e só após o primeiro desbloqueio: o cofre não migra via backup.
            iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
          );

  final FlutterSecureStorage _armazenamento;

  @override
  Future<Uint8List?> ler(String chave) async {
    try {
      final texto = await _armazenamento.read(key: chave);
      return texto == null ? null : CodecBase64Url.decodificar(texto);
    } on Object {
      throw const ExcecaoArmazenamento(causaSegura: 'falha ao ler');
    }
  }

  @override
  Future<void> gravar(String chave, Uint8List valor) async {
    try {
      await _armazenamento.write(key: chave, value: CodecBase64Url.codificar(valor));
    } on Object {
      throw const ExcecaoArmazenamento(causaSegura: 'falha ao gravar');
    }
  }

  @override
  Future<void> excluir(String chave) async {
    try {
      await _armazenamento.delete(key: chave);
    } on Object {
      throw const ExcecaoArmazenamento(causaSegura: 'falha ao excluir');
    }
  }
}
