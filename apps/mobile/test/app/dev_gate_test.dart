import 'package:cofre/app/configuration/ambiente.configuration.dart';
import 'package:cofre/app/router/app.router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('gate de flavor (ADR-029)', () {
    test('só "dev" exato liga as telas provisórias', () {
      expect(ConfiguracaoAmbiente.flavorEhDev('dev'), isTrue);
      for (final f in <String?>[null, '', 'prod', 'Dev', 'DEV', ' dev', 'dev ', 'development']) {
        expect(ConfiguracaoAmbiente.flavorEhDev(f), isFalse, reason: '$f');
      }
    });

    test('sem flavor (testes de host) não é dev', () => expect(ConfiguracaoAmbiente.ehDev, isFalse));
  });

  group('roteador de prod', () {
    for (final caminho in ['/dev/cofre', '/dev/desbloqueio', '/dev/leitor-qr', '/dev/pareamento']) {
      testWidgets('$caminho não existe: nenhuma tela do cofre é montada', (tester) async {
        tester.platformDispatcher.defaultRouteNameTestValue = caminho;
        addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
        await tester.pumpWidget(MaterialApp.router(routerConfig: criarRoteador().configuracao));
        await tester.pumpAndSettle();
        for (final chave in [
          'botao-desbloquear',
          'botao-bloquear',
          'botao-nova-credencial',
          'contagem-leituras',
          'campo-codigo',
          'botao-confirmar-login',
          'botao-pareamento',
        ]) {
          expect(find.byKey(Key(chave)), findsNothing, reason: '$caminho $chave');
        }
      });
    }

    test('dev sem composição falha na criação', () {
      expect(() => criarRoteador(dev: true), throwsArgumentError);
    });
  });
}
