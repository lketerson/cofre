import 'package:go_router/go_router.dart';

import 'app.router.interface.dart';

class AdaptadorGoRouter implements RoteadorAppInterface {
  AdaptadorGoRouter(this._router);

  final GoRouter _router;

  static String caminhoDe(RotaApp rota) => switch (rota) {
    RotaInicio() => '/',
  };

  @override
  void irPara(RotaApp rota) => _router.go(caminhoDe(rota));

  @override
  Future<T?> empilhar<T>(RotaApp rota) => _router.push<T>(caminhoDe(rota));

  @override
  void voltar<T>([T? resultado]) => _router.pop<T>(resultado);

  @override
  bool podeVoltar() => _router.canPop();
}
