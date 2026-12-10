import 'package:equatable/equatable.dart';

import '../../../../core/cryptography/valor_secreto.util.dart';
import '../enums/tipo_campo_credencial.enum.dart';

/// Campo de uma credencial. O [segredo] fica fora de props e toString: igualdade compara só id, tipo e rótulo.
final class CampoCredencial extends Equatable {
  const CampoCredencial({required this.id, required this.tipo, required this.rotulo, required this.segredo});

  final String id;
  final TipoCampoCredencial tipo;
  final String rotulo;
  final ValorSecreto segredo;

  @override
  List<Object?> get props => [id, tipo, rotulo];

  @override
  String toString() => 'CampoCredencial($id, ${tipo.name}, <redigido>)';
}
