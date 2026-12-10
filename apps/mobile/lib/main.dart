import 'package:material_ui/material_ui.dart';

import 'app/bootstrap/cofre.app.dart';
import 'app/configuration/ambiente.configuration.dart';
import 'app/router/app.router.dart';
import 'core/http/dio.adapter.dart';
import 'features/status_relay/data/repositories/status_relay.repository.dart';

void main() {
  final http = ClienteHttpDio(urlBase: Uri.parse(ConfiguracaoAmbiente.urlRelay));
  runApp(CofreApp(router: criarRoteador().configuracao, repositorioStatus: RepositorioStatusRelay(http)));
}
