import 'package:material_ui/material_ui.dart';

import 'app/bootstrap/cofre.app.dart';
import 'app/bootstrap/dev.composicao.dart';
import 'app/configuration/ambiente.configuration.dart';
import 'app/router/app.router.dart';
import 'core/http/dio.adapter.dart';
import 'features/cofre/presentation/widgets/guarda_bloqueio_cofre.widget.dart';
import 'features/status_relay/data/repositories/status_relay.repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final http = ClienteHttpDio(urlBase: Uri.parse(ConfiguracaoAmbiente.urlRelay));
  // Telas provisórias (ADR-029): só com appFlavor == "dev", comparação estrita.
  final composicao = ConfiguracaoAmbiente.ehDev ? await ComposicaoDev.montar() : null;
  final roteador = criarRoteador(dev: composicao != null, composicao: composicao);
  runApp(
    CofreApp(
      router: roteador.configuracao,
      repositorioStatus: RepositorioStatusRelay(http),
      envolver: composicao == null
          ? null
          : (child) => GuardaBloqueioCofre(acesso: composicao.acesso, roteador: roteador, child: child),
    ),
  );
}
