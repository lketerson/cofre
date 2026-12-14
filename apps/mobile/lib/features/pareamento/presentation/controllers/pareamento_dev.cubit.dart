// ignore_for_file: prefer_initializing_formals
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/cryptography/valor_secreto.util.dart';
import '../../../../core/errors/app.exception.dart';
import '../../../../core/errors/app.failure.dart';
import '../../../../core/protocol/dominio_parecido.util.dart';
import '../../../../core/qr_transport/leitor_qr.interface.dart';
import '../../../credenciais/domain/entities/campo_credencial.entity.dart';
import '../../../credenciais/domain/enums/tipo_campo_credencial.enum.dart';
import '../../../credenciais/domain/repositories/credencial.repository.interface.dart';
import '../../../credenciais/domain/usecases/salvar_credencial.usecase.dart';
import '../../domain/entities/estado_pareamento.entity.dart';
import '../../domain/services/adicionar_celular.service.dart';
import '../../domain/services/codec_pareamento.util.dart';
import '../../domain/services/login_celular.service.dart';
import '../../domain/services/pareamento_celular.service.dart';

enum FasePareamentoDev {
  lendo,
  aguardandoCodigo,
  aguardandoLogin,

  /// QR de login avulso (ADR-030): o fluxo normal recusa e só oferece o avulso, que o usuário escolhe.
  ofertaAvulso,
  aguardandoAdicionar,
  concluido,
  encerrado,
}

/// Conta do cofre que casa com a origem: id, nome e, só no login avulso, o usuário (identificador da conta,
/// exibível como na lista de contas do LOGIN.md). Nunca senha nem outro valor secreto.
final class ContaOpcao extends Equatable {
  const ContaOpcao({required this.id, required this.nome, this.usuario = ''});

  final String id;
  final String nome;
  final String usuario;

  @override
  List<Object?> get props => [id, nome, usuario];
}

/// Estado da tela de dev (ADR-029). Nunca guarda o texto do QR, token, nonce, código nem valores de campos:
/// só fase, tentativas, a origem (pública) e os nomes dos campos pedidos.
final class EstadoPareamentoDev extends Equatable {
  const EstadoPareamentoDev({
    this.fase = FasePareamentoDev.lendo,
    this.tentativasRestantes = 0,
    this.origem = '',
    this.camposPedidos = const [],
    this.aviso = '',
    this.cameraFalhou = false,
    this.contas = const [],
    this.contaEscolhida,
    this.parecido,
    this.avulso = false,
  });

  final FasePareamentoDev fase;
  final int tentativasRestantes;
  final String origem;
  final List<String> camposPedidos;

  /// Sempre um texto fixo daqui; nunca a mensagem de uma exceção.
  final String aviso;
  final bool cameraFalhou;

  /// Contas que servem à origem; com mais de uma, o usuário escolhe antes de confirmar.
  final List<ContaOpcao> contas;
  final String? contaEscolhida;

  /// Sem conta para a origem, mas o domínio imita um site salvo (só aviso; dado público).
  final DominioParecido? parecido;

  /// Login avulso (ADR-030): computador não pareado, tela reforçada.
  final bool avulso;

  EstadoPareamentoDev copiar({
    FasePareamentoDev? fase,
    int? tentativasRestantes,
    String? aviso,
    bool? cameraFalhou,
    String? contaEscolhida,
  }) => EstadoPareamentoDev(
    fase: fase ?? this.fase,
    tentativasRestantes: tentativasRestantes ?? this.tentativasRestantes,
    origem: origem,
    camposPedidos: camposPedidos,
    aviso: aviso ?? this.aviso,
    cameraFalhou: cameraFalhou ?? this.cameraFalhou,
    contas: contas,
    contaEscolhida: contaEscolhida ?? this.contaEscolhida,
    parecido: parecido,
    avulso: avulso,
  );

  @override
  List<Object?> get props => [
    fase,
    tentativasRestantes,
    origem,
    camposPedidos,
    aviso,
    cameraFalhou,
    contas,
    contaEscolhida,
    parecido,
    avulso,
  ];
}

/// Cada leitura de QR usa serviços novos: eles são de uso único (descartam tudo ao terminar).
/// QR assinado (pedido.assinatura) é login ou adicionar site, conforme o `type`; sem assinatura, pareamento
/// ou login avulso (só por oferta explícita). Qualquer outro QR é recusado e a câmera para.
class PareamentoDevCubit extends Cubit<EstadoPareamentoDev> {
  PareamentoDevCubit({
    required LeitorQrInterface leitor,
    required PareamentoCelular Function() novoPareamento,
    required LoginCelular Function() novoLogin,
    required AdicionarCelular Function() novoAdicionar,
    required RepositorioCredencialInterface credenciais,
    required SalvarCredencialUseCase salvar,
  }) : _leitor = leitor,
       _novoPareamento = novoPareamento,
       _novoLogin = novoLogin,
       _novoAdicionar = novoAdicionar,
       _credenciais = credenciais,
       _salvar = salvar,
       super(const EstadoPareamentoDev()) {
    _assinatura = _leitor.leituras.listen(_aoLer);
  }

  final LeitorQrInterface _leitor;
  final PareamentoCelular Function() _novoPareamento;
  final LoginCelular Function() _novoLogin;
  final AdicionarCelular Function() _novoAdicionar;
  final RepositorioCredencialInterface _credenciais;
  final SalvarCredencialUseCase _salvar;
  late final StreamSubscription<String> _assinatura;
  PareamentoCelular? _pareamento;
  LoginCelular? _login;
  AdicionarCelular? _adicionar;
  bool _ocupado = false;

  Future<void> iniciar() async {
    try {
      await _leitor.iniciar();
    } on Object {
      if (!isClosed) emit(state.copiar(cameraFalhou: true));
    }
  }

  Future<void> _aoLer(String texto) async {
    if (state.fase != FasePareamentoDev.lendo || _ocupado) return;
    _ocupado = true;
    try {
      final assinado = texto.contains('.');
      final tipo = CodecPareamento.tipoDoQr(texto);
      if (assinado && tipo == 'add_request') {
        final adicionar = _novoAdicionar();
        await adicionar.iniciar(texto);
        _adicionar = adicionar;
        final e = adicionar.estado;
        if (e is AguardandoConfirmacaoAdicionar) {
          final (contas, parecido) = await _consultarOrigem(e.origem);
          emit(
            EstadoPareamentoDev(
              fase: FasePareamentoDev.aguardandoAdicionar,
              origem: e.origem,
              contas: contas,
              parecido: parecido,
            ),
          );
        }
      } else if (assinado && tipo == 'login_request') {
        final login = _novoLogin();
        await login.iniciar(texto);
        _login = login;
        await _mostrarLogin();
      } else if (!assinado && tipo == 'login_avulso_request') {
        // Valida já (nada é enviado); a confirmação só aparece se o usuário escolher "Login avulso".
        final login = _novoLogin()..iniciarAvulso(texto);
        _login = login;
        final e = login.estado;
        if (e is AguardandoConfirmacaoLogin) {
          emit(
            EstadoPareamentoDev(
              fase: FasePareamentoDev.ofertaAvulso,
              origem: e.origem,
              avulso: true,
              aviso: 'Este QR-Code é de um computador não pareado.',
            ),
          );
        }
      } else if (!assinado && tipo == 'pairing_request') {
        final pareamento = _novoPareamento();
        _pareamento = pareamento;
        await pareamento.iniciar(texto);
        _sincronizarPareamento();
      } else {
        emit(const EstadoPareamentoDev(fase: FasePareamentoDev.encerrado, aviso: 'Este QR-Code não é do Cofre.'));
        await _pararCamera();
      }
    } on ExcecaoApp {
      _descartarServicos();
      if (!isClosed) emit(state.copiar(aviso: 'QR inválido, expirado, de outro relay ou recusado pelo relay.'));
    } finally {
      _ocupado = false;
    }
  }

  /// O usuário escolheu "Login avulso" na oferta: abre a tela reforçada (conta e usuário à vista).
  Future<void> aceitarAvulso() async {
    if (state.fase != FasePareamentoDev.ofertaAvulso || _login == null) return;
    await _mostrarLogin();
  }

  Future<void> _mostrarLogin() async {
    final e = _login?.estado;
    if (e is! AguardandoConfirmacaoLogin) return;
    final (contas, parecido) = await _consultarOrigem(e.origem, comUsuario: e.avulso);
    if (isClosed) return;
    emit(
      EstadoPareamentoDev(
        fase: FasePareamentoDev.aguardandoLogin,
        origem: e.origem,
        camposPedidos: e.camposPedidos,
        contas: contas,
        contaEscolhida: contas.length == 1 ? contas.single.id : null,
        parecido: parecido,
        avulso: e.avulso,
      ),
    );
  }

  Future<void> confirmarCodigo(String digitado) async {
    final pareamento = _pareamento;
    if (pareamento == null || state.fase != FasePareamentoDev.aguardandoCodigo) return;
    var aviso = '';
    try {
      if (!await pareamento.confirmarCodigo(digitado.trim())) aviso = 'Código incorreto.';
    } on ExcecaoApp {
      aviso = 'Sessão expirada.';
    }
    _sincronizarPareamento(aviso: aviso);
  }

  void _sincronizarPareamento({String aviso = ''}) {
    final e = _pareamento?.estado;
    switch (e) {
      case AguardandoCodigoDigitado(:final tentativasRestantes):
        emit(
          EstadoPareamentoDev(
            fase: FasePareamentoDev.aguardandoCodigo,
            tentativasRestantes: tentativasRestantes,
            aviso: aviso,
          ),
        );
      case PareamentoConcluido():
        _pareamento = null;
        emit(const EstadoPareamentoDev(fase: FasePareamentoDev.concluido, aviso: 'Pareado com a extensão.'));
      case PareamentoDescartado(:final motivo):
        _pareamento = null;
        emit(EstadoPareamentoDev(fase: FasePareamentoDev.encerrado, aviso: _textoDescarte(motivo)));
      default:
        break;
    }
  }

  Future<void> confirmarLogin() async {
    final login = _login;
    final e = login?.estado;
    if (login == null || e is! AguardandoConfirmacaoLogin) return;
    if (state.contas.length > 1 && state.contaEscolhida == null) return;
    var aviso = 'Login enviado à extensão.';
    var fase = FasePareamentoDev.concluido;
    try {
      final campos = await _camposDaCredencial(state.contaEscolhida, state.camposPedidos);
      if (campos.isEmpty) {
        aviso = 'Nenhuma credencial do cofre serve para esta origem.';
        fase = FasePareamentoDev.encerrado;
        login.recusar();
      } else if (!await login.responder(campos)) {
        aviso = 'Login não confirmado (biometria negada).';
        fase = FasePareamentoDev.encerrado;
      }
    } on ExcecaoApp {
      aviso = 'Login recusado ou expirado.';
      fase = FasePareamentoDev.encerrado;
    }
    _login = null;
    emit(EstadoPareamentoDev(fase: fase, aviso: aviso));
  }

  /// Valores vêm direto dos campos da tela e só vivem aqui; os `ValorSecreto` são descartados no fim.
  Future<void> salvarAdicionar({required String nome, required String usuario, required String senha}) async {
    final adicionar = _adicionar;
    final origem = state.origem;
    if (adicionar == null || adicionar.estado is! AguardandoConfirmacaoAdicionar || _ocupado) return;
    if (nome.trim().isEmpty || senha.isEmpty) {
      emit(state.copiar(aviso: 'Preencha nome e senha.'));
      return;
    }
    _ocupado = true;
    final sufixo = DateTime.now().microsecondsSinceEpoch;
    final campos = [
      if (usuario.trim().isNotEmpty) _campo('usuario-$sufixo', TipoCampoCredencial.usuario, 'Usuário', usuario.trim()),
      _campo('senha-$sufixo', TipoCampoCredencial.senha, 'Senha', senha),
    ];
    var aviso = '';
    var fase = FasePareamentoDev.encerrado;
    try {
      final salvo = await adicionar.confirmar(
        () => _salvar.executar(nome: nome.trim(), origensPermitidas: [origem], campos: campos),
      );
      final e = adicionar.estado;
      if (!salvo) {
        aviso = 'Não salvo (biometria negada).';
      } else if (e is AdicionarSalvo) {
        fase = FasePareamentoDev.concluido;
        aviso = e.computadorAvisado
            ? 'Salvo no celular e o computador avisado.'
            : 'Salvo no celular; o computador não foi avisado.';
      }
    } on ExcecaoApp {
      aviso = 'Pedido expirado: gere outro QR no computador.';
    } on FalhaApp {
      aviso = 'Não foi possível salvar a credencial.';
    } finally {
      for (final c in campos) {
        c.segredo.descartar();
      }
      _ocupado = false;
    }
    _adicionar = null;
    if (!isClosed) emit(EstadoPareamentoDev(fase: fase, aviso: aviso));
  }

  void cancelarAdicionar() {
    _adicionar?.cancelar();
    _adicionar = null;
    emit(const EstadoPareamentoDev(fase: FasePareamentoDev.encerrado, aviso: 'Nada foi salvo.'));
  }

  static CampoCredencial _campo(String id, TipoCampoCredencial tipo, String rotulo, String texto) => CampoCredencial(
    id: id,
    tipo: tipo,
    rotulo: rotulo,
    segredo: ValorSecreto(Uint8List.fromList(utf8.encode(texto))),
  );

  void escolherConta(String id) {
    if (state.fase == FasePareamentoDev.aguardandoLogin && state.contas.any((c) => c.id == id)) {
      emit(state.copiar(contaEscolhida: id));
    }
  }

  void recusarLogin() {
    _login?.recusar();
    _login = null;
    emit(const EstadoPareamentoDev(fase: FasePareamentoDev.encerrado, aviso: 'Login recusado.'));
  }

  void cancelarPareamento() {
    _pareamento?.cancelar();
    _pareamento = null;
    emit(const EstadoPareamentoDev(fase: FasePareamentoDev.encerrado, aviso: 'Pareamento cancelado.'));
  }

  /// Volta a ler QR depois de um fim de fluxo, limpando uma falha antiga da câmera. Quem liga a câmera de
  /// novo é a prévia ao voltar à tela (adapter): ligar daqui correria contra a parada que ela faz ao montar.
  void recomecar() => emit(const EstadoPareamentoDev());

  /// Valores só existem aqui, dentro da chamada; vão direto ao serviço e não entram em estado nem log.
  /// Contas da origem; sem nenhuma, vê se o domínio imita o de um site salvo.
  Future<(List<ContaOpcao>, DominioParecido?)> _consultarOrigem(String origem, {bool comUsuario = false}) async {
    final resumos = await _credenciais.listarResumos();
    final contas = [
      for (final r in resumos)
        if (r.origensPermitidas.contains(origem))
          ContaOpcao(id: r.id, nome: r.nome, usuario: comUsuario ? await _usuarioDa(r.id) : ''),
    ];
    if (contas.isNotEmpty) return (contas, null);
    final salvos = [
      for (final r in resumos)
        for (final o in r.origensPermitidas) Uri.tryParse(o)?.host ?? '',
    ];
    return (contas, DetectorDominioParecido.verificar(Uri.tryParse(origem)?.host ?? '', salvos));
  }

  /// Usuário/e-mail da conta: identificador exibível, nunca a senha.
  Future<String> _usuarioDa(String id) async => (await _camposDaCredencial(id, const ['username']))['username'] ?? '';

  Future<Map<String, String>> _camposDaCredencial(String? id, List<String> pedidos) async {
    final credencial = id == null ? null : await _credenciais.obter(id);
    if (credencial == null) return const {};
    const tipos = {
      'username': {TipoCampoCredencial.usuario, TipoCampoCredencial.email},
      'password': {TipoCampoCredencial.senha},
    };
    final campos = <String, String>{};
    for (final pedido in pedidos) {
      final campo = credencial.campos.where((c) => tipos[pedido]?.contains(c.tipo) ?? false).firstOrNull;
      if (campo != null) campos[pedido] = campo.segredo.usar(utf8.decode);
    }
    return campos;
  }

  void _descartarServicos() {
    _pareamento = null;
    _login = null;
    _adicionar = null;
  }

  static String _textoDescarte(MotivoDescarte m) => switch (m) {
    MotivoDescarte.tentativasEsgotadas => 'Três códigos errados: pareamento descartado.',
    MotivoDescarte.expirado => 'Sessão expirada.',
    MotivoDescarte.relayRecusou => 'O relay recusou a sessão.',
    MotivoDescarte.cancelado => 'Pareamento cancelado.',
  };

  @override
  Future<void> close() async {
    await _assinatura.cancel();
    _pareamento?.cancelar();
    _login?.recusar();
    _adicionar?.cancelar();
    await _pararCamera();
    return super.close();
  }

  Future<void> _pararCamera() async {
    try {
      await _leitor.parar();
    } on Object {
      // Câmera que nunca iniciou: nada a parar.
    }
  }
}
