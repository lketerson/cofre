import 'dart:convert';
import 'dart:typed_data';

import '../../../../core/errors/app.failure.dart';
import '../../../../core/cryptography/valor_secreto.util.dart';
import '../../../../core/protocol/origem.util.dart';
import '../entities/campo_credencial.entity.dart';
import '../entities/credencial.entity.dart';
import '../enums/tipo_campo_credencial.enum.dart';
import '../usecases/salvar_credencial.usecase.dart';

/// Esquema JSON das credenciais (compartilhado por backup e migração óptica). `ler` valida o conteúdo
/// inteiro com as mesmas regras do cadastro; qualquer desvio recusa tudo com [FalhaBackup] e descarta os
/// segredos já lidos.
abstract final class CodecCredenciaisJson {
  static const esquema = 1;

  static Map<String, Object?> paraJson(List<Credencial> credenciais) => {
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
  static List<Credencial> ler(Uint8List claro) {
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

  static void _descartar(List<Credencial> lista) {
    for (final c in lista) {
      for (final f in c.campos) {
        f.segredo.descartar();
      }
    }
  }
}
