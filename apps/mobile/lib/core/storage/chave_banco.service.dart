import 'dart:typed_data';

import '../cryptography/fonte_aleatoria.util.dart';
import '../errors/app.exception.dart';
import 'seguro.storage.interface.dart';

/// Chave de 256 bits do banco local: gerada pelo RNG do sistema na primeira execução e guardada só no
/// Keystore/Keychain (condicionada à biometria pela configuração do armazenamento, ADR-024).
class ServicoChaveBanco {
  ServicoChaveBanco({required ArmazenamentoSeguroInterface armazenamento, required FonteAleatoria fonte})
    // ignore: prefer_initializing_formals
    : _armazenamento = armazenamento,
      // ignore: prefer_initializing_formals
      _fonte = fonte;

  static const tamanhoChave = 32;
  static const _nomeChave = 'banco_local.chave.v1';

  final ArmazenamentoSeguroInterface _armazenamento;
  final FonteAleatoria _fonte;

  /// Devolve uma cópia da chave; quem chamar zera depois de abrir o banco. Só gera chave quando ela não
  /// existe: uma chave guardada com tamanho errado lança, para nunca sobrescrever a de um banco existente.
  /// Se o Keystore recusar (biometria alterada ou cancelada), a [ExcecaoArmazenamento] sobe e o app
  /// trata como cofre bloqueado.
  Future<Uint8List> obterOuCriar() async {
    final existente = await _armazenamento.ler(_nomeChave);
    if (existente != null) {
      if (existente.length == tamanhoChave) return existente;
      existente.fillRange(0, existente.length, 0);
      throw const ExcecaoArmazenamento(causaSegura: 'chave do banco com tamanho inválido');
    }
    final nova = _fonte.bytes(tamanhoChave);
    await _armazenamento.gravar(_nomeChave, nova);
    return nova;
  }

  /// Sem biometria: decide se o desbloqueio terá a leitura da chave como autenticação.
  Future<bool> existe() => _armazenamento.contem(_nomeChave);

  Future<void> apagar() => _armazenamento.excluir(_nomeChave);
}
