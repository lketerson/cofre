import 'dart:typed_data';

import '../../../../core/cryptography/criptografia_backup.interface.dart';
import '../../../../core/errors/app.failure.dart';

/// Cabeçalho do arquivo de backup (ADR-025, formatVersion 1). Inteiros big-endian; o cabeçalho inteiro,
/// até o nonce, entra como dado associado da AEAD: qualquer byte alterado invalida a abertura.
///
/// `magic(8) | versao u16 | kdfId u8 | memKiB u32 | iteracoes u32 | paralelismo u8 | salt(16) | aeadId u8 | nonce(24)`
final class CabecalhoBackup {
  const CabecalhoBackup({required this.memKiB, required this.iteracoes, required this.salt, required this.nonce});

  static final magic = Uint8List.fromList('COFREBK\x00'.codeUnits);
  static const versaoFormato = 1;
  static const kdfArgon2id13 = 1;
  static const aeadXChaCha20Poly1305 = 1;
  static const tamanho =
      8 + 2 + 1 + 4 + 4 + 1 + CriptografiaBackupInterface.tamanhoSalt + 1 + CriptografiaBackupInterface.tamanhoNonce;
  static const tamanhoMinimoArquivo = tamanho + CriptografiaBackupInterface.tamanhoTag;
  static const tamanhoMaximoArquivo = 64 * 1024 * 1024;

  /// Limites aceitos na importação, checados antes de gastar memória/CPU derivando a chave.
  static const memKiBMin = 32768;
  static const memKiBMax = 262144;
  static const iteracoesMin = 2;
  static const iteracoesMax = 10;

  final int memKiB;
  final int iteracoes;
  final Uint8List salt;
  final Uint8List nonce;

  Uint8List codificar() {
    final dados = ByteData(tamanho);
    final bytes = dados.buffer.asUint8List();
    bytes.setAll(0, magic);
    var o = 8;
    dados.setUint16(o, versaoFormato);
    dados.setUint8(o += 2, kdfArgon2id13);
    dados.setUint32(o += 1, memKiB);
    dados.setUint32(o += 4, iteracoes);
    dados.setUint8(o += 4, 1);
    bytes.setAll(o += 1, salt);
    dados.setUint8(o += salt.length, aeadXChaCha20Poly1305);
    bytes.setAll(o += 1, nonce);
    return bytes;
  }

  /// Lê e valida o cabeçalho de [arquivo]; não toca no corpo. Falhas são [FalhaBackup].
  factory CabecalhoBackup.ler(Uint8List arquivo) {
    if (arquivo.length < tamanhoMinimoArquivo || arquivo.length > tamanhoMaximoArquivo) {
      throw const FalhaBackup(MotivoFalhaBackup.arquivoInvalido);
    }
    for (var i = 0; i < magic.length; i++) {
      if (arquivo[i] != magic[i]) throw const FalhaBackup(MotivoFalhaBackup.arquivoInvalido);
    }
    final dados = ByteData.sublistView(arquivo);
    var o = 8;
    final versao = dados.getUint16(o);
    final kdf = dados.getUint8(o += 2);
    final mem = dados.getUint32(o += 1);
    final iter = dados.getUint32(o += 4);
    final paralelismo = dados.getUint8(o += 4);
    final salt = Uint8List.fromList(arquivo.sublist(o += 1, o += CriptografiaBackupInterface.tamanhoSalt));
    final aead = dados.getUint8(o);
    final nonce = Uint8List.fromList(arquivo.sublist(o += 1, o + CriptografiaBackupInterface.tamanhoNonce));

    if (versao != versaoFormato || kdf != kdfArgon2id13 || aead != aeadXChaCha20Poly1305) {
      throw const FalhaBackup(MotivoFalhaBackup.formatoNaoSuportado);
    }
    if (mem < memKiBMin || mem > memKiBMax || iter < iteracoesMin || iter > iteracoesMax || paralelismo != 1) {
      throw const FalhaBackup(MotivoFalhaBackup.parametrosInseguros);
    }
    return CabecalhoBackup(memKiB: mem, iteracoes: iter, salt: salt, nonce: nonce);
  }
}
