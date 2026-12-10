import 'package:go_router/go_router.dart';

import '../../core/navigation/app.router.interface.dart';
import '../../core/navigation/go_router.adapter.dart';
import '../../features/status_relay/presentation/pages/inicio.page.dart';

GoRouter criarGoRouter() => GoRouter(
  routes: [GoRoute(path: AdaptadorGoRouter.caminhoDe(const RotaInicio()), builder: (_, _) => const InicioPage())],
);
