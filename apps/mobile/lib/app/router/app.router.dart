import '../../core/navigation/app.router.interface.dart';
import '../../core/navigation/go_router.adapter.dart';
import '../../features/status_relay/presentation/pages/inicio.page.dart';
import '../bootstrap/dev.composicao.dart';

/// Em prod só existe a rota inicial. As rotas `/dev/*` (ADR-029) só são registradas com [dev] verdadeiro,
/// que `main` obtém de `appFlavor == "dev"` estrito; sem [composicao] o modo dev falha na criação.
AdaptadorGoRouter criarRoteador({bool dev = false, ComposicaoDev? composicao}) {
  if (!dev) return AdaptadorGoRouter({const RotaInicio(): (_) => const InicioPage()});
  if (composicao == null) throw ArgumentError('modo dev exige a composição do cofre');
  late final AdaptadorGoRouter roteador;
  roteador = AdaptadorGoRouter({
    const RotaInicio(): (_) => const InicioPage(),
    ...composicao.paginas(() => roteador),
  }, inicial: const RotaDesbloqueio());
  return roteador;
}
