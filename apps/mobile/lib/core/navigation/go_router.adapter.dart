import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'app.router.interface.dart';

/// Único ponto do app que conhece o GoRouter; o resto usa [RoteadorAppInterface] e [RotaApp].
class AdaptadorGoRouter implements RoteadorAppInterface {
  AdaptadorGoRouter(Map<RotaApp, WidgetBuilder> paginas)
    : router = GoRouter(
        routes: [
          for (final MapEntry(key: rota, value: pagina) in paginas.entries)
            GoRoute(path: caminhoDe(rota), builder: (contexto, _) => pagina(contexto)),
        ],
      );

  /// Entregue ao MaterialApp.router; tipado como RouterConfig para não vazar o GoRouter.
  final GoRouter router;

  RouterConfig<Object> get configuracao => router;

  static String caminhoDe(RotaApp rota) => switch (rota) {
    RotaInicio() => '/',
  };

  @override
  void irPara(RotaApp rota) => router.go(caminhoDe(rota));

  @override
  Future<T?> empilhar<T>(RotaApp rota) => router.push<T>(caminhoDe(rota));

  @override
  void voltar<T>([T? resultado]) => router.pop<T>(resultado);

  @override
  bool podeVoltar() => router.canPop();
}
