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

  /// Perfil da chave do banco (ADR-024): no Android o Keystore exige biometria a cada acesso
  /// (`requireBiometricsPerOperation`: sem ele o plugin guarda o cipher após a primeira leitura do processo
  /// e os desbloqueios seguintes não pediriam biometria); no iOS a
  /// chave só existe com o aparelho desbloqueado e nunca migra para outro aparelho nem para backup.
  ArmazenamentoSeguroFlutter.paraChaveBanco()
    : _armazenamento = const FlutterSecureStorage(
        aOptions: AndroidOptions.biometric(
          enforceBiometrics: true,
          requireBiometricsPerOperation: true,
          biometricPromptTitle: 'Desbloquear o cofre',
        ),
        // biometryCurrentSet: a chave só abre com a biometria cadastrada e é invalidada se o conjunto mudar
        // (cofre bloqueado, ADR-024). Sem biometria cadastrada a gravação falha: o app trata como bloqueado.
        iOptions: IOSOptions(
          accessibility: KeychainAccessibility.unlocked_this_device,
          accessControlFlags: [AccessControlFlag.biometryCurrentSet],
        ),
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

  @override
  Future<bool> contem(String chave) async {
    try {
      return await _armazenamento.containsKey(key: chave);
    } on Object {
      throw const ExcecaoArmazenamento(causaSegura: 'falha ao consultar');
    }
  }
}
