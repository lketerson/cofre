import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/app.failure.dart';
import '../../../../core/state/base.state.dart';
import '../../domain/entities/campo_credencial.entity.dart';
import '../../domain/usecases/salvar_credencial.usecase.dart';

/// O sucesso carrega só o ID da credencial salva; segredos ficam fora do estado.
/// Este cubit é dono dos `ValorSecreto` de `campos`: descarta todos ao terminar, com sucesso ou falha.
class SalvarCredencialCubit extends Cubit<EstadoBase<String>> {
  SalvarCredencialCubit(this._salvar) : super(const EstadoInicial());

  final SalvarCredencialUseCase _salvar;

  Future<void> salvar({
    String? id,
    required String nome,
    required List<String> origensPermitidas,
    required List<CampoCredencial> campos,
  }) async {
    if (state is EstadoCarregando<String>) return;
    emit(const EstadoCarregando());
    try {
      final novoId = await _salvar.executar(id: id, nome: nome, origensPermitidas: origensPermitidas, campos: campos);
      if (!isClosed) emit(EstadoSucesso(novoId));
    } on FalhaApp catch (falha) {
      if (!isClosed) emit(EstadoErro(falha));
    } on Object {
      if (!isClosed) emit(const EstadoErro(FalhaDesconhecida()));
    } finally {
      for (final c in campos) {
        c.segredo.descartar();
      }
    }
  }
}
