import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:cofre/core/errors/app.failure.dart';
import 'package:cofre/core/state/base.state.dart';
import 'package:cofre/features/credenciais/data/repositories/credencial_memoria.repository.dart';
import 'package:cofre/features/credenciais/domain/entities/credencial.entity.dart';
import 'package:cofre/features/credenciais/domain/entities/resumo_credencial.entity.dart';
import 'package:cofre/features/credenciais/domain/repositories/credencial.repository.interface.dart';
import 'package:cofre/features/credenciais/domain/usecases/excluir_credencial.usecase.dart';
import 'package:cofre/features/credenciais/domain/usecases/listar_credenciais.usecase.dart';
import 'package:cofre/features/credenciais/domain/usecases/salvar_credencial.usecase.dart';
import 'package:cofre/features/credenciais/presentation/controllers/excluir_credencial.cubit.dart';
import 'package:cofre/features/credenciais/presentation/controllers/listar_cofre.cubit.dart';
import 'package:cofre/features/credenciais/presentation/controllers/salvar_credencial.cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio.dart';

/// Repositório que trava em `listar`/`salvar`/`obter` até o teste liberar, para simular fechar durante o await.
class _RepoLento extends RepositorioCredencialMemoria {
  final liberar = Completer<void>();
  bool lancar = false;

  Future<void> _espera() async {
    await liberar.future;
    if (lancar) throw StateError('boom');
  }

  @override
  Future<List<Credencial>> listar() async {
    await _espera();
    return super.listar();
  }

  @override
  Future<void> salvar(Credencial credencial) async {
    await _espera();
    return super.salvar(credencial);
  }

  @override
  Future<Credencial?> obter(String id) async {
    await _espera();
    return super.obter(id);
  }
}

SalvarCredencialUseCase _salvar(RepositorioCredencialInterface r) =>
    SalvarCredencialUseCase(r, RelogioFalso(DateTime.utc(2026)), FonteFalsa());

void main() {
  group('ListarCofreCubit', () {
    blocTest<ListarCofreCubit, EstadoBase<List<ResumoCredencial>>>(
      'carrega resumos',
      setUp: () {},
      build: () => ListarCofreCubit(ListarCredenciaisUseCase(RepositorioCredencialMemoria())),
      act: (c) => c.carregar(),
      expect: () => [isA<EstadoCarregando<List<ResumoCredencial>>>(), isA<EstadoSucesso<List<ResumoCredencial>>>()],
    );

    blocTest<ListarCofreCubit, EstadoBase<List<ResumoCredencial>>>(
      'erro inesperado vira FalhaDesconhecida',
      build: () {
        final r = _RepoLento()
          ..lancar = true
          ..liberar.complete();
        return ListarCofreCubit(ListarCredenciaisUseCase(r));
      },
      act: (c) => c.carregar(),
      expect: () => [
        isA<EstadoCarregando<List<ResumoCredencial>>>(),
        isA<EstadoErro<List<ResumoCredencial>>>().having((e) => e.falha, 'falha', isA<FalhaDesconhecida>()),
      ],
    );

    test('fechar durante o await não emite depois', () async {
      final r = _RepoLento();
      final cubit = ListarCofreCubit(ListarCredenciaisUseCase(r));
      final emitidos = <EstadoBase<List<ResumoCredencial>>>[];
      final sub = cubit.stream.listen(emitidos.add);
      final f = cubit.carregar();
      await Future<void>.delayed(Duration.zero);
      await cubit.close();
      r.liberar.complete();
      await f;
      await sub.cancel();
      expect(emitidos.whereType<EstadoSucesso<List<ResumoCredencial>>>(), isEmpty);
    });
  });

  group('SalvarCredencialCubit', () {
    blocTest<SalvarCredencialCubit, EstadoBase<String>>(
      'sucesso carrega só o ID',
      build: () => SalvarCredencialCubit(_salvar(RepositorioCredencialMemoria())),
      act: (c) => c.salvar(
        nome: 'A',
        origensPermitidas: ['https://a.com'],
        campos: [campoFicticio(valor: 'SEGREDO-FICTICIO')],
      ),
      expect: () => [isA<EstadoCarregando<String>>(), isA<EstadoSucesso<String>>()],
      verify: (c) => expect(c.state.toString(), isNot(contains('SEGREDO'))),
    );

    blocTest<SalvarCredencialCubit, EstadoBase<String>>(
      'validação falha vira EstadoErro',
      build: () => SalvarCredencialCubit(_salvar(RepositorioCredencialMemoria())),
      act: (c) => c.salvar(nome: '', origensPermitidas: [], campos: []),
      expect: () => [
        isA<EstadoCarregando<String>>(),
        isA<EstadoErro<String>>().having((e) => e.falha, 'falha', isA<FalhaCredencialInvalida>()),
      ],
    );

    test('fechar durante o await não emite depois', () async {
      final r = _RepoLento();
      final cubit = SalvarCredencialCubit(_salvar(r));
      final emitidos = <EstadoBase<String>>[];
      final sub = cubit.stream.listen(emitidos.add);
      final f = cubit.salvar(nome: 'A', origensPermitidas: [], campos: []);
      await Future<void>.delayed(Duration.zero);
      await cubit.close();
      r.liberar.complete();
      await f;
      await sub.cancel();
      expect(emitidos.whereType<EstadoSucesso<String>>(), isEmpty);
    });
  });

  group('ExcluirCredencialCubit', () {
    blocTest<ExcluirCredencialCubit, EstadoBase<String>>(
      'excluir inexistente vira erro',
      build: () => ExcluirCredencialCubit(ExcluirCredencialUseCase(RepositorioCredencialMemoria())),
      act: (c) => c.excluir('x'),
      expect: () => [
        isA<EstadoCarregando<String>>(),
        isA<EstadoErro<String>>().having((e) => e.falha, 'falha', isA<FalhaCredencialNaoEncontrada>()),
      ],
    );

    test('exclui e emite o ID; fechar durante o await não emite', () async {
      final repo = RepositorioCredencialMemoria();
      final id = await _salvar(repo).executar(nome: 'A', origensPermitidas: [], campos: []);
      final ok = ExcluirCredencialCubit(ExcluirCredencialUseCase(repo));
      await ok.excluir(id);
      expect((ok.state as EstadoSucesso<String>).dados, id);
      await ok.close();

      final r = _RepoLento();
      final cubit = ExcluirCredencialCubit(ExcluirCredencialUseCase(r));
      final emitidos = <EstadoBase<String>>[];
      final sub = cubit.stream.listen(emitidos.add);
      final f = cubit.excluir('x');
      await Future<void>.delayed(Duration.zero);
      await cubit.close();
      r.liberar.complete();
      await f;
      await sub.cancel();
      expect(emitidos.whereType<EstadoErro<String>>(), isEmpty);
    });
  });
}
