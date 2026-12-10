import '../entities/resumo_credencial.entity.dart';
import '../repositories/credencial.repository.interface.dart';

class ListarCredenciaisUseCase {
  const ListarCredenciaisUseCase(this._repositorio);

  final RepositorioCredencialInterface _repositorio;

  Future<List<ResumoCredencial>> executar() async {
    final credenciais = await _repositorio.listar();
    final resumos = [
      for (final c in credenciais) ResumoCredencial(id: c.id, nome: c.nome, origensPermitidas: c.origensPermitidas),
    ]..sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));
    return resumos;
  }
}
