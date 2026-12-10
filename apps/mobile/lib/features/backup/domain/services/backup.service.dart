import 'dart:convert';
import 'dart:typed_data';

import '../../../../core/cryptography/criptografia_backup.interface.dart';
import '../../../../core/cryptography/fonte_aleatoria.util.dart';
import '../../../../core/cryptography/valor_secreto.util.dart';
import '../../../../core/errors/app.exception.dart';
import '../../../../core/errors/app.failure.dart';
import '../../../credenciais/domain/entities/credencial.entity.dart';
import '../../../credenciais/domain/repositories/credencial.repository.interface.dart';
import '../../../credenciais/domain/services/codec_credenciais_json.util.dart';
import '../../../credenciais/domain/services/importacao_credenciais.service.dart';
import '../entities/cabecalho_backup.entity.dart';

export '../../../credenciais/domain/services/importacao_credenciais.service.dart'
    show PoliticaConflito, ResultadoImportacao;

/// Backup criptografado por senha (ADR-025, BACKUP.md): o arquivo é escolhido pelo usuário e nunca sai sozinho.
///
/// Limite conhecido: o texto claro intermediário (JSON) contém os segredos em base64; os bytes são zerados,
/// mas as `String`s do Dart são imutáveis e ficam para o GC.
class ServicoBackup {
  ServicoBackup(this._repositorio, this._cripto, this._fonte, {this.memKiB = 65536, this.iteracoes = 3})
    : _importador = ServicoImportacaoCredenciais(_repositorio, _fonte);

  static const esquema = CodecCredenciaisJson.esquema;
  static const tamanhoMinimoSenha = 12;

  final RepositorioCredencialInterface _repositorio;
  final CriptografiaBackupInterface _cripto;
  final FonteAleatoria _fonte;
  final int memKiB;
  final int iteracoes;
  final ServicoImportacaoCredenciais _importador;

  Future<Uint8List> exportar(String senha) async {
    if (senha.runes.length < tamanhoMinimoSenha) throw const FalhaBackup(MotivoFalhaBackup.senhaFraca);
    final credenciais = await _repositorio.listar();
    Uint8List? claro;
    try {
      claro = Uint8List.fromList(utf8.encode(jsonEncode(CodecCredenciaisJson.paraJson(credenciais))));
      final cabecalho = CabecalhoBackup(
        memKiB: memKiB,
        iteracoes: iteracoes,
        salt: _fonte.bytes(CriptografiaBackupInterface.tamanhoSalt),
        nonce: _fonte.bytes(CriptografiaBackupInterface.tamanhoNonce),
      );
      final bytesCabecalho = cabecalho.codificar();
      final chave = await _derivar(senha, cabecalho);
      try {
        final cifrado = _cripto.cifrar(
          chave: chave,
          nonce: cabecalho.nonce,
          dadosAssociados: bytesCabecalho,
          mensagem: claro,
        );
        return Uint8List.fromList([...bytesCabecalho, ...cifrado]);
      } finally {
        chave.descartar();
      }
    } on ExcecaoCriptografia {
      throw const FalhaDesconhecida();
    } finally {
      claro?.fillRange(0, claro.length, 0);
      _descartar(credenciais);
    }
  }

  /// Só altera o cofre depois de autenticar, decifrar e validar tudo; a gravação é uma transação única
  /// ([ServicoImportacaoCredenciais]).
  Future<ResultadoImportacao> importar(
    Uint8List arquivo,
    String senha, {
    PoliticaConflito politica = PoliticaConflito.cancelar,
  }) async {
    final cabecalho = CabecalhoBackup.ler(arquivo);
    final chave = await _derivar(senha, cabecalho);
    Uint8List claro;
    try {
      claro = _cripto.decifrar(
        chave: chave,
        nonce: cabecalho.nonce,
        dadosAssociados: Uint8List.sublistView(arquivo, 0, CabecalhoBackup.tamanho),
        cifrado: Uint8List.sublistView(arquivo, CabecalhoBackup.tamanho),
      );
    } on ExcecaoCriptografia {
      throw const FalhaBackup(MotivoFalhaBackup.autenticacao);
    } finally {
      chave.descartar();
    }
    List<Credencial> lidas;
    try {
      lidas = CodecCredenciaisJson.ler(claro);
    } finally {
      claro.fillRange(0, claro.length, 0);
    }
    try {
      return await _importador.importar(lidas, politica: politica);
    } finally {
      _descartar(lidas);
    }
  }

  Future<ValorSecreto> _derivar(String senha, CabecalhoBackup c) async {
    final bytes = Uint8List.fromList(utf8.encode(senha));
    try {
      return await _cripto.derivarChave(senha: bytes, salt: c.salt, memKiB: c.memKiB, iteracoes: c.iteracoes);
    } finally {
      bytes.fillRange(0, bytes.length, 0);
    }
  }

  void _descartar(List<Credencial> lista) {
    for (final c in lista) {
      for (final f in c.campos) {
        f.segredo.descartar();
      }
    }
  }
}
