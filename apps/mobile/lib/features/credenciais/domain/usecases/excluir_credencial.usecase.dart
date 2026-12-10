import '../../../../core/errors/app.failure.dart';
import '../repositories/credencial.repository.interface.dart';

class ExcluirCredencialUseCase {
  const ExcluirCredencialUseCase(this._repositorio);

  final RepositorioCredencialInterface _repositorio;

  Future<void> executar(String id) async {
    if (await _repositorio.obter(id) == null) throw const FalhaCredencialNaoEncontrada();
    await _repositorio.excluir(id);
  }
}
