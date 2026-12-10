import 'package:cofre/features/cofre/domain/services/ciclo_vida_cofre.interface.dart';
import 'package:cofre/features/cofre/presentation/observers/ciclo_vida_cofre.observer.dart';
import 'package:cofre/features/cofre/presentation/widgets/detector_atividade_cofre.widget.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _CofreFalso implements CicloVidaCofreInterface {
  int segundoPlano = 0;
  int atividade = 0;

  @override
  void aoIrParaSegundoPlano() => segundoPlano++;

  @override
  void registrarAtividade() => atividade++;
}

void main() {
  testWidgets('só paused e hidden vão para segundo plano; inactive não bloqueia', (tester) async {
    final cofre = _CofreFalso();
    final observer = CicloVidaCofreObserver(cofre)..iniciar();
    addTearDown(observer.parar);

    observer.didChangeAppLifecycleState(AppLifecycleState.inactive);
    observer.didChangeAppLifecycleState(AppLifecycleState.detached);
    expect(cofre.segundoPlano, 0);

    observer.didChangeAppLifecycleState(AppLifecycleState.hidden);
    observer.didChangeAppLifecycleState(AppLifecycleState.paused);
    expect(cofre.segundoPlano, 2);
  });

  testWidgets('resumed conta como atividade e não bloqueia', (tester) async {
    final cofre = _CofreFalso();
    CicloVidaCofreObserver(cofre).didChangeAppLifecycleState(AppLifecycleState.resumed);
    expect(cofre.atividade, 1);
    expect(cofre.segundoPlano, 0);
  });

  testWidgets('o observer registrado recebe os eventos do binding e para ao ser removido', (tester) async {
    final cofre = _CofreFalso();
    final observer = CicloVidaCofreObserver(cofre)..iniciar();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    expect(cofre.segundoPlano, 1);
    observer.parar();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    expect(cofre.segundoPlano, 1);
  });

  testWidgets('toque na subárvore registra atividade sem consumir o evento', (tester) async {
    final cofre = _CofreFalso();
    var toques = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: DetectorAtividadeCofre(
          cofre: cofre,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => toques++,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(SizedBox));
    expect(cofre.atividade, 1);
    expect(toques, 1);
  });
}
