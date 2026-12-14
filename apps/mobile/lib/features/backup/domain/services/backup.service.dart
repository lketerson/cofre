// ignore_for_file: prefer_initializing_formals
import 'dart:convert';
import 'dart:typed_data';

import '../../../../core/cryptography/criptografia_backup.interface.dart';
import '../../../../core/cryptography/fonte_aleatoria.util.dart';
import '../../../../core/cryptography/valor_secreto.util.dart';
import '../../../../core/errors/app.exception.dart';
import '../../../../core/errors/app.failure.dart';
import '../../../../core/protocol/origem.util.dart';
import '../../../credenciais/domain/entities/credencial.entity.dart';
import '../../../credenciais/domain/repositories/credencial.repository.interface.dart';
import '../../../credenciais/domain/services/codec_credenciais_json.util.dart';
import '../../../credenciais/domain/services/importacao_credenciais.service.dart';
import '../../../pareamento/domain/entities/registro_login_avulso.entity.dart';
import '../../../pareamento/domain/services/historico_login_avulso.interface.dart';
import '../entities/cabecalho_backup.entity.dart';

export '../../../credenciais/domain/services/importacao_credenciais.service.dart'
    show PoliticaConflito, ResultadoImportacao;

/// Backup criptografado por senha (ADR-025, BACKUP.md): o arquivo é escolhido pelo usuário e nunca sai sozinho.
///
/// Limite conhecido: o texto claro intermediário (JSON) contém os segredos em base64; os bytes são zerados,
/// mas as `String`s do Dart são imutáveis e ficam para o GC.
class ServicoBackup {
  ServicoBackup(
    this._repositorio,
    this._cripto,
    this._fonte, {
    required HistoricoLoginAvulsoInterface historico,
    this.memKiB = 65536,
    this.iteracoes = 3,
  }) : _historico = historico,
       _importador = ServicoImportacaoCredenciais(_repositorio, _fonte);

  /// Chave opcional na raiz do JSON: histórico de login avulso (ADR-030), só site e data. Backups antigos
  /// não a têm e importam igual.
  static const chaveHistorico = 'historicoLoginAvulso';

  static const esquema = CodecCredenciaisJson.esquema;
  static const tamanhoMinimoSenha = 12;

  final RepositorioCredencialInterface _repositorio;
  final CriptografiaBackupInterface _cripto;
  final FonteAleatoria _fonte;
  final HistoricoLoginAvulsoInterface _historico;
  final int memKiB;
  final int iteracoes;
  final ServicoImportacaoCredenciais _importador;

  Future<Uint8List> exportar(String senha) async {
    if (senha.runes.length < tamanhoMinimoSenha) throw const FalhaBackup(MotivoFalhaBackup.senhaFraca);
    final credenciais = await _repositorio.listar();
    final historico = await _historico.listar();
    Uint8List? claro;
    try {
      final json = CodecCredenciaisJson.paraJson(credenciais)
        ..[chaveHistorico] = [
          for (final r in historico) {'origem': r.origem, 'em': r.emUtc.toUtc().toIso8601String()},
        ];
      claro = Uint8List.fromList(utf8.encode(jsonEncode(json)));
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
    List<RegistroLoginAvulso> historico;
    try {
      lidas = CodecCredenciaisJson.ler(claro);
      try {
        historico = _lerHistorico(claro);
      } on Object {
        _descartar(lidas);
        rethrow;
      }
    } finally {
      claro.fillRange(0, claro.length, 0);
    }
    final ResultadoImportacao resultado;
    try {
      resultado = await _importador.importar(lidas, politica: politica);
    } finally {
      _descartar(lidas);
    }
    // shortcut: transação separada das credenciais; repetir a importação completa o histórico (insert or ignore).
    await _historico.importar(historico);
    return resultado;
  }

  static List<RegistroLoginAvulso> _lerHistorico(Uint8List claro) {
    try {
      final lista = (jsonDecode(utf8.decode(claro)) as Map<String, dynamic>)[chaveHistorico] as List<dynamic>?;
      return [
        for (final j in lista ?? const [])
          RegistroLoginAvulso(
            origem: NormalizadorOrigem.normalizar((j as Map<String, dynamic>)['origem'] as String)!,
            emUtc: DateTime.parse(j['em'] as String).toUtc(),
          ),
      ];
    } on FalhaApp {
      rethrow;
    } on Object {
      throw const FalhaBackup(MotivoFalhaBackup.arquivoInvalido);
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
