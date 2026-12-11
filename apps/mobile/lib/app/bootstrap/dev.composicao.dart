import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/biometrics/local_auth.adapter.dart';
import '../../core/cryptography/hpke_nativo.adapter.dart';
import '../../core/cryptography/sha256_crypto.adapter.dart';
import '../../core/cryptography/sodium.adapter.dart';
import '../../core/http/dio.adapter.dart';
import '../../core/cryptography/fonte_aleatoria.util.dart';
import '../../core/navigation/app.router.interface.dart';
import '../configuration/ambiente.configuration.dart';
import '../../core/protocol/relogio.util.dart';
import '../../core/qr_transport/leitor_qr_dev.util.dart';
import '../../core/qr_transport/mobile_scanner.adapter.dart';
import '../../core/storage/chave_banco.service.dart';
import '../../core/storage/exclusao_backup.adapter.dart';
import '../../core/storage/flutter_secure_storage.adapter.dart';
import '../../core/storage/sqlite3.adapter.dart';
import '../../features/cofre/domain/services/acesso_cofre.service.dart';
import '../../features/cofre/domain/services/sessao_cofre.service.dart';
import '../../features/cofre/presentation/controllers/desbloqueio.cubit.dart';
import '../../features/cofre/presentation/controllers/leitor_qr.cubit.dart';
import '../../features/cofre/presentation/pages/cofre_dev.page.dart';
import '../../features/cofre/presentation/pages/credencial_form_dev.page.dart';
import '../../features/cofre/presentation/pages/desbloqueio.page.dart';
import '../../features/cofre/presentation/pages/leitor_qr_dev.page.dart';
import '../../features/pareamento/data/relay_pareamento_http.repository.dart';
import '../../features/pareamento/data/repositorio_pareamentos_sqlite.repository.dart';
import '../../features/pareamento/domain/services/adicionar_celular.service.dart';
import '../../features/pareamento/domain/services/codec_pareamento.util.dart';
import '../../features/pareamento/domain/services/login_celular.service.dart';
import '../../features/pareamento/domain/services/pareamento_celular.service.dart';
import '../../features/pareamento/presentation/controllers/pareamento_dev.cubit.dart';
import '../../features/pareamento/presentation/pages/pareamento_dev.page.dart';
import '../../features/credenciais/data/repositories/credencial_sqlite.repository.dart';
import '../../features/credenciais/domain/repositories/credencial.repository.interface.dart';
import '../../features/credenciais/domain/usecases/excluir_credencial.usecase.dart';
import '../../features/credenciais/domain/usecases/listar_credenciais.usecase.dart';
import '../../features/credenciais/domain/usecases/salvar_credencial.usecase.dart';
import '../../features/credenciais/presentation/controllers/excluir_credencial.cubit.dart';
import '../../features/credenciais/presentation/controllers/listar_cofre.cubit.dart';
import '../../features/credenciais/presentation/controllers/salvar_credencial.cubit.dart';

/// Montagem do cofre para as telas provisórias de dev (ADR-029). Só é criada com `appFlavor == "dev"`;
/// em prod nada daqui é construído nem registrado no roteador.
class ComposicaoDev {
  ComposicaoDev({
    required this.acesso,
    required this.sessao,
    required this.repositorio,
    required this.leitor,
    required this.novoPareamento,
    required this.novoLogin,
    required this.novoAdicionar,
  });

  static Future<ComposicaoDev> montar() async {
    final relogio = RelogioSistema();
    final fonte = FonteAleatoriaSegura();
    final banco = BancoLocalSqlite.arquivo(caminho: _caminhoBanco(), exclusaoBackup: ExclusaoBackupNativa());
    final biometria = AutenticacaoBiometricaLocalAuth();
    // Só no flavor dev: 10 min para dar tempo aos testes manuais; o padrão de produção segue o ADR-024 (30 s).
    final acesso = ServicoAcessoCofre(
      biometria: biometria,
      relogio: relogio,
      inatividadeMaxima: const Duration(minutes: 10),
    );
    final sessao = SessaoCofre(
      acesso: acesso,
      banco: banco,
      chave: ServicoChaveBanco(armazenamento: ArmazenamentoSeguroFlutter.paraChaveBanco(), fonte: fonte),
    );
    final codec = CodecPareamento(Sha256Crypto(), await AssinaturaEd25519Sodium.criar());
    final relay = RelayPareamentoHttp(ClienteHttpDio(urlBase: Uri.parse(ConfiguracaoAmbiente.urlRelay)));
    final pareamentos = RepositorioPareamentosSqlite(banco);
    const criptografia = HpkeNativoAdapter();
    // O QR traz o id lógico do relay (ex.: "relay-dev"), não o host.
    const relays = {'relay-dev'};
    return ComposicaoDev(
      acesso: acesso,
      sessao: sessao,
      repositorio: RepositorioCredencialSqlite(banco),
      leitor: LeitorQrDev(MobileScannerAdapter()),
      novoPareamento: () => PareamentoCelular(
        codec: codec,
        criptografia: criptografia,
        relay: relay,
        repositorio: pareamentos,
        aleatoria: fonte,
        relogio: relogio,
        relaysPermitidos: relays,
        nomeDispositivo: 'Celular (dev)',
      ),
      novoLogin: () => LoginCelular(
        codec: codec,
        criptografia: criptografia,
        relay: relay,
        repositorio: pareamentos,
        biometria: biometria,
        relogio: relogio,
        relaysPermitidos: relays,
      ),
      novoAdicionar: () => AdicionarCelular(
        codec: codec,
        criptografia: criptografia,
        relay: relay,
        repositorio: pareamentos,
        biometria: biometria,
        relogio: relogio,
        relaysPermitidos: relays,
      ),
    );
  }

  final ServicoAcessoCofre acesso;
  final SessaoCofre sessao;
  final RepositorioCredencialInterface repositorio;
  final LeitorQrDev leitor;
  final PareamentoCelular Function() novoPareamento;
  final LoginCelular Function() novoLogin;
  final AdicionarCelular Function() novoAdicionar;

  static String _caminhoBanco() {
    // Sem path_provider: o diretório temporário do app fica ao lado de files/ (Android) e Library/ (iOS).
    final base = Directory.systemTemp.parent.path;
    final pasta = Platform.isAndroid ? '$base/files/cofre' : '$base/Library/Application Support/cofre';
    Directory(pasta).createSync(recursive: true);
    return '$pasta/cofre.db';
  }

  /// Páginas das rotas dev. [roteador] é resolvido sob demanda porque as páginas navegam por ele.
  Map<RotaApp, WidgetBuilder> paginas(RoteadorAppInterface Function() roteador) {
    return {
      const RotaDesbloqueio(): (_) => BlocProvider(
        create: (_) => DesbloqueioCubit(sessao),
        child: DesbloqueioPage(roteador: roteador()),
      ),
      const RotaCofre(): (_) => MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => ListarCofreCubit(ListarCredenciaisUseCase(repositorio))..carregar()),
          BlocProvider(create: (_) => ExcluirCredencialCubit(ExcluirCredencialUseCase(repositorio))),
        ],
        child: CofreDevPage(acesso: acesso, roteador: roteador(), abrirFormulario: _abrirFormulario),
      ),
      const RotaPareamento(): (_) => BlocProvider(
        create: (_) => PareamentoDevCubit(
          leitor: leitor,
          novoPareamento: novoPareamento,
          novoLogin: novoLogin,
          novoAdicionar: novoAdicionar,
          credenciais: repositorio,
          salvar: SalvarCredencialUseCase(repositorio, RelogioSistema(), FonteAleatoriaSegura()),
        )..iniciar(),
        child: PareamentoDevPage(leitor: leitor),
      ),
      const RotaLeitorQr(): (_) => BlocProvider(
        create: (_) => LeitorQrCubit(leitor)..iniciar(),
        child: LeitorQrDevPage(leitor: leitor),
      ),
    };
  }

  // Formulário por Navigator imperativo: o ID da credencial não vai em URL nem em `extra` de rota.
  Future<bool?> _abrirFormulario(BuildContext context, String? id) {
    return Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BlocProvider(
          create: (_) =>
              SalvarCredencialCubit(SalvarCredencialUseCase(repositorio, RelogioSistema(), FonteAleatoriaSegura())),
          child: CredencialFormDevPage(repositorio: repositorio, id: id),
        ),
      ),
    );
  }

  Future<void> liberar() async {
    await sessao.liberar();
    await leitor.liberar();
    await acesso.fechar();
  }
}
