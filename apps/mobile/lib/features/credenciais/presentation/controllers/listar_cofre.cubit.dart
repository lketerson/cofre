import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/app.failure.dart';
import '../../../../core/state/base.state.dart';
import '../../domain/entities/resumo_credencial.entity.dart';
import '../../domain/usecases/listar_credenciais.usecase.dart';

class ListarCofreCubit extends Cubit<EstadoBase<List<ResumoCredencial>>> {
  ListarCofreCubit(this._listar) : super(const EstadoInicial());

  final ListarCredenciaisUseCase _listar;

  Future<void> carregar() async {
    if (state is EstadoCarregando<List<ResumoCredencial>>) return;
    emit(const EstadoCarregando());
    try {
      final resumos = await _listar.executar();
      if (!isClosed) emit(EstadoSucesso(resumos));
    } on FalhaApp catch (falha) {
      if (!isClosed) emit(EstadoErro(falha));
    } on Object {
      if (!isClosed) emit(const EstadoErro(FalhaDesconhecida()));
    }
  }
}
