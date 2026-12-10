import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../errors/app.exception.dart';
import 'exclusao_backup.interface.dart';

/// `isExcludedFromBackup` no iOS pelo canal `cofre/armazenamento`; nas demais plataformas não faz nada.
final class ExclusaoBackupNativa implements ExclusaoBackupInterface {
  const ExclusaoBackupNativa({this._canal = const MethodChannel('cofre/armazenamento'), this._ios});

  final MethodChannel _canal;
  final bool? _ios; // só para teste: força a plataforma

  @override
  Future<void> excluir(List<String> caminhos) async {
    if (!(_ios ?? defaultTargetPlatform == TargetPlatform.iOS)) return;
    try {
      await _canal.invokeMethod<void>('excluirDoBackup', caminhos);
    } on Object {
      throw const ExcecaoArmazenamento(causaSegura: 'exclusão do backup falhou');
    }
  }
}
