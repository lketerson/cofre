import 'package:equatable/equatable.dart';

/// Visão sem campos nem segredos: usada na listagem e para decidir salvar/excluir sem copiar segredos.
final class ResumoCredencial extends Equatable {
  ResumoCredencial({
    required this.id,
    required this.nome,
    required List<String> origensPermitidas,
    required this.criadoEm,
    required this.atualizadoEm,
  }) : origensPermitidas = List.unmodifiable(origensPermitidas);

  final String id;
  final String nome;
  final List<String> origensPermitidas;
  final DateTime criadoEm;
  final DateTime atualizadoEm;

  @override
  List<Object?> get props => [id, nome, origensPermitidas, criadoEm, atualizadoEm];
}
