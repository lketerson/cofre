import 'package:equatable/equatable.dart';

import 'campo_credencial.entity.dart';

/// Credencial do cofre. As origens são HTTPS exatas já normalizadas; os segredos vivem só nos campos.
final class Credencial extends Equatable {
  Credencial({
    required this.id,
    required this.nome,
    required List<String> origensPermitidas,
    required List<CampoCredencial> campos,
    required this.criadoEm,
    required this.atualizadoEm,
  }) : origensPermitidas = List.unmodifiable(origensPermitidas),
       campos = List.unmodifiable(campos);

  final String id;
  final String nome;
  final List<String> origensPermitidas;
  final List<CampoCredencial> campos;
  final DateTime criadoEm;
  final DateTime atualizadoEm;

  @override
  List<Object?> get props => [id, nome, origensPermitidas, campos, criadoEm, atualizadoEm];

  @override
  String toString() => 'Credencial($id)';
}
