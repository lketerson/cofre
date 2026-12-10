import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/app.failure.dart';
import '../../../../core/state/base.state.dart';
import '../../domain/entities/status_relay.entity.dart';
import '../../domain/repositories/status_relay.repository.interface.dart';

class StatusRelayCubit extends Cubit<EstadoBase<StatusRelay>> {
  StatusRelayCubit(this._repositorio) : super(const EstadoInicial());

  final RepositorioStatusRelayInterface _repositorio;

  Future<void> carregar() async {
    emit(const EstadoCarregando());
    try {
      final status = await _repositorio.obter();
      if (!isClosed) emit(EstadoSucesso(status));
    } on FalhaApp catch (falha) {
      if (!isClosed) emit(EstadoErro(falha));
    }
  }
}
