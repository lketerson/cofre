import 'dart:typed_data';

import 'package:cofre/core/cryptography/fonte_aleatoria.util.dart';
import 'package:cofre/core/cryptography/valor_secreto.util.dart';
import 'package:cofre/core/protocol/relogio.util.dart';
import 'package:cofre/core/storage/exclusao_backup.interface.dart';
import 'package:cofre/features/credenciais/domain/entities/campo_credencial.entity.dart';
import 'package:cofre/features/credenciais/domain/enums/tipo_campo_credencial.enum.dart';

class RelogioFalso implements Relogio {
  RelogioFalso(this.agora);
  DateTime agora;

  @override
  DateTime agoraUtc() => agora;
}

/// Bytes determinísticos (contador); só para testes.
class FonteFalsa implements FonteAleatoria {
  int _n = 0;

  @override
  Uint8List bytes(int quantidade) => Uint8List.fromList(List.generate(quantidade, (_) => _n++ & 0xff));
}

CampoCredencial campoFicticio({
  String id = 'c1',
  TipoCampoCredencial tipo = TipoCampoCredencial.senha,
  String valor = 'valor-ficticio',
}) => CampoCredencial(id: id, tipo: tipo, rotulo: 'Rótulo', segredo: ValorSecreto(Uint8List.fromList(valor.codeUnits)));

/// Exclusão de backup que não faz nada, para testes de banco em arquivo temporário.
class ExclusaoBackupNula implements ExclusaoBackupInterface {
  @override
  Future<void> excluir(List<String> caminhos) async {}
}
