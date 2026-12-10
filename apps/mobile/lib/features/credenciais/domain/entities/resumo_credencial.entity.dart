import 'package:equatable/equatable.dart';

/// Visão de listagem: sem campos nem segredos.
final class ResumoCredencial extends Equatable {
  ResumoCredencial({required this.id, required this.nome, required List<String> origensPermitidas})
    : origensPermitidas = List.unmodifiable(origensPermitidas);

  final String id;
  final String nome;
  final List<String> origensPermitidas;

  @override
  List<Object?> get props => [id, nome, origensPermitidas];
}
