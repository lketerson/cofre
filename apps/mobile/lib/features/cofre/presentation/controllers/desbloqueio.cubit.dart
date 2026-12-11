import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/app.failure.dart';
import '../../../../core/state/base.state.dart';
import '../../domain/services/sessao_cofre.service.dart';

/// O sucesso é só "desbloqueado"; nenhum segredo passa por aqui.
class DesbloqueioCubit extends Cubit<EstadoBase<bool>> {
  DesbloqueioCubit(this._sessao) : super(const EstadoInicial());

  final SessaoCofre _sessao;

  Future<void> desbloquear() async {
    if (state is EstadoCarregando<bool>) return;
    emit(const EstadoCarregando());
    try {
      await _sessao.desbloquear();
      if (!isClosed) emit(const EstadoSucesso(true));
    } on FalhaApp catch (falha) {
      if (!isClosed) emit(EstadoErro(falha));
    } on Object {
      if (!isClosed) emit(const EstadoErro(FalhaDesconhecida()));
    }
  }
}
