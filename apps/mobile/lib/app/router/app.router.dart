import '../../core/navigation/app.router.interface.dart';
import '../../core/navigation/go_router.adapter.dart';
import '../../features/status_relay/presentation/pages/inicio.page.dart';

AdaptadorGoRouter criarRoteador() => AdaptadorGoRouter({const RotaInicio(): (_) => const InicioPage()});
