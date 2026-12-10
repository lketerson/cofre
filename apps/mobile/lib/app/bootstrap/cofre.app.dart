import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/design_system/cofre.theme.dart';
import '../../features/status_relay/domain/repositories/status_relay.repository.interface.dart';
import '../../features/status_relay/presentation/controllers/status_relay.cubit.dart';

class CofreApp extends StatelessWidget {
  const CofreApp({super.key, required this.router, required this.repositorioStatus});

  final GoRouter router;
  final RepositorioStatusRelayInterface repositorioStatus;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => StatusRelayCubit(repositorioStatus)..carregar(),
      child: MaterialApp.router(
        title: 'Cofre',
        theme: TemaCofre.claro(),
        darkTheme: TemaCofre.escuro(),
        routerConfig: router,
      ),
    );
  }
}
