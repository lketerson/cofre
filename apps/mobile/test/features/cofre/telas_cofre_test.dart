import 'package:cofre/core/biometrics/autenticacao_biometrica.interface.dart';
import 'package:cofre/core/design_system/cofre.theme.dart';
import 'package:cofre/core/navigation/app.router.interface.dart';
import 'package:cofre/features/cofre/domain/services/acesso_cofre.service.dart';
import 'package:cofre/features/cofre/presentation/pages/cofre_dev.page.dart';
import 'package:cofre/features/cofre/presentation/pages/credencial_form_dev.page.dart';
import 'package:cofre/features/credenciais/data/repositories/credencial_memoria.repository.dart';
import 'package:cofre/features/credenciais/domain/entities/credencial.entity.dart';
import 'package:cofre/features/credenciais/domain/usecases/excluir_credencial.usecase.dart';
import 'package:cofre/features/credenciais/domain/usecases/listar_credenciais.usecase.dart';
import 'package:cofre/features/credenciais/domain/usecases/salvar_credencial.usecase.dart';
import 'package:cofre/features/credenciais/presentation/controllers/excluir_credencial.cubit.dart';
import 'package:cofre/features/credenciais/presentation/controllers/listar_cofre.cubit.dart';
import 'package:cofre/features/credenciais/presentation/controllers/salvar_credencial.cubit.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../credenciais/apoio.fake.dart';

class _BiometriaFalsa implements AutenticacaoBiometricaInterface {
  @override
  Future<bool> autenticar() async => true;
}

class _RoteadorNulo implements RoteadorAppInterface {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

Credencial _cred(String id, String nome, String origem) {
  final t = DateTime.utc(2026);
  return Credencial(
    id: id,
    nome: nome,
    origensPermitidas: [origem],
    campos: [campoFicticio()],
    criadoEm: t,
    atualizadoEm: t,
  );
}

void main() {
  group('lista com busca', () {
    Future<void> montar(WidgetTester tester) async {
      final repo = RepositorioCredencialMemoria();
      await repo.salvar(_cred('a', 'Exemplo Mail', 'https://mail.exemplo.test'));
      await repo.salvar(_cred('b', 'Banco Fictício', 'https://banco.ficticio.test'));
      final listar = ListarCofreCubit(ListarCredenciaisUseCase(repo));
      await tester.pumpWidget(
        MaterialApp(
          theme: TemaCofre.escuro(),
          home: MultiBlocProvider(
            providers: [
              BlocProvider.value(value: listar),
              BlocProvider(create: (_) => ExcluirCredencialCubit(ExcluirCredencialUseCase(repo))),
            ],
            child: CofreDevPage(
              acesso: ServicoAcessoCofre(biometria: _BiometriaFalsa(), relogio: RelogioFalso(DateTime.utc(2026))),
              roteador: _RoteadorNulo(),
              abrirFormulario: (_, _) async => false,
            ),
          ),
        ),
      );
      await tester.runAsync(listar.carregar);
      await tester.pump();
    }

    testWidgets('filtra por nome e por origem, sem diferenciar maiúsculas', (tester) async {
      await montar(tester);
      expect(find.byKey(const Key('credencial-a')), findsOneWidget);
      expect(find.byKey(const Key('credencial-b')), findsOneWidget);

      await tester.enterText(find.byKey(const Key('campo-busca')), 'BANCO');
      await tester.pump();
      expect(find.byKey(const Key('credencial-a')), findsNothing);
      expect(find.byKey(const Key('credencial-b')), findsOneWidget);

      await tester.enterText(find.byKey(const Key('campo-busca')), 'mail.exemplo');
      await tester.pump();
      expect(find.byKey(const Key('credencial-a')), findsOneWidget);
      expect(find.byKey(const Key('credencial-b')), findsNothing);
    });

    testWidgets('mostra vazio e limpa a busca', (tester) async {
      await montar(tester);
      await tester.enterText(find.byKey(const Key('campo-busca')), 'zzz');
      await tester.pump();
      expect(find.byKey(const Key('busca-vazia')), findsOneWidget);

      await tester.tap(find.byKey(const Key('limpar-busca')));
      await tester.pump();
      expect(find.byKey(const Key('busca-vazia')), findsNothing);
      expect(find.byKey(const Key('credencial-a')), findsOneWidget);
      expect(find.byKey(const Key('limpar-busca')), findsNothing);
    });
  });

  group('formulário', () {
    Future<void> montar(WidgetTester tester) async {
      final repo = RepositorioCredencialMemoria();
      await tester.pumpWidget(
        MaterialApp(
          theme: TemaCofre.escuro(),
          home: BlocProvider(
            create: (_) =>
                SalvarCredencialCubit(SalvarCredencialUseCase(repo, RelogioFalso(DateTime.utc(2026)), FonteFalsa())),
            child: CredencialFormDevPage(repositorio: repo),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    TextField campoSenha(WidgetTester tester) => tester.widget<TextField>(find.byKey(const Key('campo-senha')));

    testWidgets('Gerar preenche a senha com 20 caracteres', (tester) async {
      await montar(tester);
      await tester.tap(find.byKey(const Key('botao-gerar-senha')));
      await tester.pump();
      expect(campoSenha(tester).controller!.text, hasLength(20));
    });

    testWidgets('alterna mostrar e ocultar a senha', (tester) async {
      await montar(tester);
      expect(campoSenha(tester).obscureText, isTrue);
      await tester.tap(find.byKey(const Key('botao-mostrar-senha')));
      await tester.pump();
      expect(campoSenha(tester).obscureText, isFalse);
      await tester.tap(find.byKey(const Key('botao-mostrar-senha')));
      await tester.pump();
      expect(campoSenha(tester).obscureText, isTrue);
    });
  });
}
