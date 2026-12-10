import 'dart:convert';
import 'dart:typed_data';

import '../../../../core/cryptography/criptografia_backup.interface.dart';
import '../../../../core/cryptography/fonte_aleatoria.util.dart';
import '../../../../core/cryptography/valor_secreto.util.dart';
import '../../../../core/errors/app.exception.dart';
import '../../../../core/errors/app.failure.dart';
import '../../../../core/protocol/origem.util.dart';
import '../../../credenciais/domain/entities/campo_credencial.entity.dart';
import '../../../credenciais/domain/entities/credencial.entity.dart';
import '../../../credenciais/domain/enums/tipo_campo_credencial.enum.dart';
import '../../../credenciais/domain/repositories/credencial.repository.interface.dart';
import '../../../credenciais/domain/usecases/salvar_credencial.usecase.dart';
import '../entities/cabecalho_backup.entity.dart';

/// O que fazer com credenciais do arquivo cujo UUID já existe no cofre.
enum PoliticaConflito { manterExistentes, substituir, cancelar }

final class ResultadoImportacao {
  const ResultadoImportacao({required this.importadas, required this.substituidas, required this.ignoradas});
  final int importadas;
  final int substituidas;
  final int ignoradas;
}

/// Backup criptografado por senha (ADR-025, BACKUP.md): o arquivo é escolhido pelo usuário e nunca sai sozinho.
///
/// Limite conhecido: o texto claro intermediário (JSON) contém os segredos em base64; os bytes são zerados,
/// mas as `String`s do Dart são imutáveis e ficam para o GC.
class ServicoBackup {
  ServicoBackup(this._repositorio, this._cripto, this._fonte, {this.memKiB = 65536, this.iteracoes = 3});

  static const esquema = 1;
  static const tamanhoMinimoSenha = 12;

  final RepositorioCredencialInterface _repositorio;
  final CriptografiaBackupInterface _cripto;
  final FonteAleatoria _fonte;
  final int memKiB;
  final int iteracoes;

  Future<Uint8List> exportar(String senha) async {
    if (senha.runes.length < tamanhoMinimoSenha) throw const FalhaBackup(MotivoFalhaBackup.senhaFraca);
    final credenciais = await _repositorio.listar();
    Uint8List? claro;
    try {
      claro = Uint8List.fromList(utf8.encode(jsonEncode(_paraJson(credenciais))));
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

  /// Só altera o cofre depois de autenticar, decifrar e validar tudo; a gravação é tudo-ou-nada
  /// (desfeita se qualquer item falhar).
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
      lidas = _lerJson(claro);
    } finally {
      claro.fillRange(0, claro.length, 0);
    }
    try {
      return await _aplicar(lidas, politica);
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

  Future<ResultadoImportacao> _aplicar(List<Credencial> lidas, PoliticaConflito politica) async {
    final existentes = {for (final r in await _repositorio.listarResumos()) r.id};
    final conflitos = lidas.where((c) => existentes.contains(c.id)).toList();
    if (conflitos.isNotEmpty && politica == PoliticaConflito.cancelar) {
      throw const FalhaBackup(MotivoFalhaBackup.conflito);
    }
    final gravar = politica == PoliticaConflito.manterExistentes
        ? lidas.where((c) => !existentes.contains(c.id)).toList()
        : lidas;

    final desfazer = <Future<void> Function()>[];
    final anteriores = <Credencial>[];
    try {
      for (final c in gravar) {
        final anterior = existentes.contains(c.id) ? await _repositorio.obter(c.id) : null;
        if (anterior != null) anteriores.add(anterior);
        desfazer.add(() => anterior == null ? _repositorio.excluir(c.id) : _repositorio.salvar(anterior));
        await _repositorio.salvar(c);
      }
    } catch (_) {
      for (final passo in desfazer.reversed) {
        try {
          await passo();
        } catch (_) {
          // melhor esforço: o primeiro erro é o que importa para o chamador
        }
      }
      _descartar(anteriores);
      throw const FalhaBackup(MotivoFalhaBackup.armazenamento);
    }
    _descartar(anteriores);
    final substituidas = gravar.where((c) => existentes.contains(c.id)).length;
    return ResultadoImportacao(
      importadas: gravar.length - substituidas,
      substituidas: substituidas,
      ignoradas: lidas.length - gravar.length,
    );
  }

  void _descartar(List<Credencial> lista) {
    for (final c in lista) {
      for (final f in c.campos) {
        f.segredo.descartar();
      }
    }
  }

  Map<String, Object?> _paraJson(List<Credencial> credenciais) => {
    'schemaVersion': esquema,
    'credenciais': [
      for (final c in credenciais)
        {
          'id': c.id,
          'nome': c.nome,
          'origensPermitidas': c.origensPermitidas,
          'criadoEm': c.criadoEm.toUtc().toIso8601String(),
          'atualizadoEm': c.atualizadoEm.toUtc().toIso8601String(),
          'campos': [
            for (final f in c.campos)
              {'id': f.id, 'tipo': f.tipo.name, 'rotulo': f.rotulo, 'segredo': f.segredo.usar(base64Encode)},
          ],
        },
    ],
  };

  /// Valida o conteúdo inteiro com as mesmas regras do cadastro; qualquer desvio recusa o arquivo todo.
  List<Credencial> _lerJson(Uint8List claro) {
    final lidas = <Credencial>[];
    try {
      final raiz = jsonDecode(utf8.decode(claro)) as Map<String, dynamic>;
      if (raiz['schemaVersion'] != esquema) throw const FalhaBackup(MotivoFalhaBackup.formatoNaoSuportado);
      final ids = <String>{};
      for (final j in raiz['credenciais'] as List<dynamic>) {
        final m = j as Map<String, dynamic>;
        final id = m['id'] as String;
        final nome = m['nome'] as String;
        final origens = [
          for (final o in m['origensPermitidas'] as List<dynamic>) NormalizadorOrigem.normalizar(o as String),
        ];
        final campos = <CampoCredencial>[];
        final idsCampos = <String>{};
        for (final cj in m['campos'] as List<dynamic>) {
          final cm = cj as Map<String, dynamic>;
          final campoId = cm['id'] as String;
          final rotulo = cm['rotulo'] as String;
          final segredo = base64Decode(cm['segredo'] as String);
          campos.add(
            CampoCredencial(
              id: campoId,
              tipo: TipoCampoCredencial.values.byName(cm['tipo'] as String),
              rotulo: rotulo,
              segredo: ValorSecreto(segredo),
            ),
          );
          segredo.fillRange(0, segredo.length, 0);
          if (campoId.isEmpty ||
              rotulo.trim().isEmpty ||
              rotulo.length > SalvarCredencialUseCase.maxRotulo ||
              campos.last.segredo.tamanho > SalvarCredencialUseCase.maxSegredoBytes ||
              !idsCampos.add(campoId)) {
            throw const FormatException();
          }
        }
        if (id.isEmpty ||
            !ids.add(id) ||
            nome.trim().isEmpty ||
            nome.length > SalvarCredencialUseCase.maxNome ||
            origens.isEmpty ||
            origens.length > SalvarCredencialUseCase.maxOrigens ||
            origens.contains(null) ||
            campos.length > SalvarCredencialUseCase.maxCampos) {
          throw const FormatException();
        }
        lidas.add(
          Credencial(
            id: id,
            nome: nome,
            origensPermitidas: [for (final o in origens.toSet()) o!],
            campos: campos,
            criadoEm: DateTime.parse(m['criadoEm'] as String).toUtc(),
            atualizadoEm: DateTime.parse(m['atualizadoEm'] as String).toUtc(),
          ),
        );
      }
      return lidas;
    } on FalhaBackup {
      _descartar(lidas);
      rethrow;
    } catch (_) {
      _descartar(lidas);
      throw const FalhaBackup(MotivoFalhaBackup.arquivoInvalido);
    }
  }
}
