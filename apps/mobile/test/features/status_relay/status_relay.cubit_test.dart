import 'package:bloc_test/bloc_test.dart';
import 'package:cofre/core/errors/app.failure.dart';
import 'package:cofre/core/state/base.state.dart';
import 'package:cofre/features/status_relay/domain/entities/status_relay.entity.dart';
import 'package:cofre/features/status_relay/domain/repositories/status_relay.repository.interface.dart';
import 'package:cofre/features/status_relay/presentation/controllers/status_relay.cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _RepositorioFalso extends Mock implements RepositorioStatusRelayInterface {}

void main() {
  late _RepositorioFalso repositorio;
  const status = StatusRelay(ambiente: 'dev', versaoProtocolo: 1);

  setUp(() => repositorio = _RepositorioFalso());

  blocTest<StatusRelayCubit, EstadoBase<StatusRelay>>(
    'emite carregando e sucesso',
    setUp: () => when(() => repositorio.obter()).thenAnswer((_) async => status),
    build: () => StatusRelayCubit(repositorio),
    act: (cubit) => cubit.carregar(),
    expect: () => [isA<EstadoCarregando<StatusRelay>>(), isA<EstadoSucesso<StatusRelay>>()],
    verify: (cubit) => expect((cubit.state as EstadoSucesso<StatusRelay>).dados, status),
  );

  blocTest<StatusRelayCubit, EstadoBase<StatusRelay>>(
    'emite erro quando o relay falha',
    setUp: () => when(() => repositorio.obter()).thenThrow(const FalhaConexao()),
    build: () => StatusRelayCubit(repositorio),
    act: (cubit) => cubit.carregar(),
    expect: () => [isA<EstadoCarregando<StatusRelay>>(), isA<EstadoErro<StatusRelay>>()],
  );
}
