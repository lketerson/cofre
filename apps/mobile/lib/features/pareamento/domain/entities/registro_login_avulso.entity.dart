import 'package:equatable/equatable.dart';

/// Um login avulso feito (ADR-030): só site e data. Nunca conta, usuário, campos ou segredo.
final class RegistroLoginAvulso extends Equatable {
  const RegistroLoginAvulso({required this.origem, required this.emUtc});

  final String origem;
  final DateTime emUtc;

  @override
  List<Object?> get props => [origem, emUtc];
}
