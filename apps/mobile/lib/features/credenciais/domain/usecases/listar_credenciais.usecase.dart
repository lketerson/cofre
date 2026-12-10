import '../entities/resumo_credencial.entity.dart';
import '../repositories/credencial.repository.interface.dart';

/// Lista só metadados, ordenados por nome; nenhum segredo é copiado.
class ListarCredenciaisUseCase {
  const ListarCredenciaisUseCase(this._repositorio);

  final RepositorioCredencialInterface _repositorio;

  Future<List<ResumoCredencial>> executar() async {
    final resumos = [...await _repositorio.listarResumos()];
    resumos.sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));
    return resumos;
  }
}
