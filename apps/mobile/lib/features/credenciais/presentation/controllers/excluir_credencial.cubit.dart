import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/app.failure.dart';
import '../../../../core/state/base.state.dart';
import '../../domain/usecases/excluir_credencial.usecase.dart';

/// O sucesso carrega o ID excluído.
class ExcluirCredencialCubit extends Cubit<EstadoBase<String>> {
  ExcluirCredencialCubit(this._excluir) : super(const EstadoInicial());

  final ExcluirCredencialUseCase _excluir;

  Future<void> excluir(String id) async {
    if (state is EstadoCarregando<String>) return;
    emit(const EstadoCarregando());
    try {
      await _excluir.executar(id);
      if (!isClosed) emit(EstadoSucesso(id));
    } on FalhaApp catch (falha) {
      if (!isClosed) emit(EstadoErro(falha));
    } on Object {
      if (!isClosed) emit(const EstadoErro(FalhaDesconhecida()));
    }
  }
}
