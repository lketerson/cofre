import 'dart:async';

import '../../../../core/biometrics/autenticacao_biometrica.interface.dart';
import '../../../../core/errors/app.failure.dart';
import '../../../../core/protocol/relogio.util.dart';
import '../enums/estado_acesso_cofre.enum.dart';
import 'ciclo_vida_cofre.interface.dart';

/// Concessão de uso do cofre; deixa de valer no instante em que o cofre bloqueia.
final class ConcessaoAcessoCofre {
  ConcessaoAcessoCofre._(this._geracao, this._servico);

  final int _geracao;
  final ServicoAcessoCofre _servico;

  bool get valida => _servico._geracao == _geracao && _servico._desbloqueado;
}

/// Autoridade única do bloqueio do cofre e da revogação de concessões (FLUTTER.md).
/// Bloqueia ao ir para segundo plano e após [inatividadeMaxima] sem atividade; ao bloquear, toda concessão e
/// toda operação em andamento passam a ser inválidas.
class ServicoAcessoCofre implements CicloVidaCofreInterface {
  ServicoAcessoCofre({
    required AutenticacaoBiometricaInterface biometria,
    required Relogio relogio,
    this.inatividadeMaxima = const Duration(seconds: 30),
    // ignore: prefer_initializing_formals
  }) : _biometria = biometria,
       // ignore: prefer_initializing_formals
       _relogio = relogio;

  final AutenticacaoBiometricaInterface _biometria;
  final Relogio _relogio;
  final Duration inatividadeMaxima;

  final _controlador = StreamController<EstadoAcessoCofre>.broadcast();
  Timer? _timer;
  DateTime? _ultimaAtividade;
  bool _desbloqueado = false;
  bool _fechado = false;
  Future<void>? _desbloqueando;

  /// Muda a cada bloqueio/desbloqueio; incrementa também ao bloquear para invalidar o que estava pendente.
  int _geracao = 0;

  Stream<EstadoAcessoCofre> get estados => _controlador.stream;

  EstadoAcessoCofre get estado {
    _verificarInatividade();
    return _desbloqueado ? EstadoAcessoCofre.desbloqueado : EstadoAcessoCofre.bloqueado;
  }

  /// Autentica e desbloqueia. Com o cofre já aberto, retorna sem nova biometria; chamadas concorrentes
  /// compartilham a mesma autenticação. Se o cofre for bloqueado (ou o serviço fechado) durante a espera,
  /// não desbloqueia. [autenticar] troca a biometria padrão por outra prova (ex.: a leitura da chave no
  /// Keystore, que já pede biometria) e recebe a padrão para usar quando precisar.
  Future<void> desbloquear({Future<bool> Function(Future<bool> Function() padrao)? autenticar}) {
    if (_desbloqueado) return Future.value();
    return _desbloqueando ??= _desbloquear(autenticar).whenComplete(() => _desbloqueando = null);
  }

  Future<void> _desbloquear(Future<bool> Function(Future<bool> Function() padrao)? autenticar) async {
    final geracao = _geracao;
    final ok = autenticar == null ? await _biometria.autenticar() : await autenticar(_biometria.autenticar);
    if (!ok) {
      throw const FalhaAutenticacao();
    }
    if (_fechado || geracao != _geracao) {
      throw const FalhaCofreBloqueado();
    }
    _desbloqueado = true;
    _geracao++;
    _marcarAtividade();
    _controlador.add(EstadoAcessoCofre.desbloqueado);
  }

  /// Revoga concessões, invalida operações pendentes e cancela o prazo de inatividade.
  void bloquear() {
    _timer?.cancel();
    _timer = null;
    if (!_desbloqueado) {
      // Já bloqueado: só invalida um desbloqueio em andamento; nada mais mudou.
      if (_desbloqueando != null) _geracao++;
      return;
    }
    _geracao++;
    _desbloqueado = false;
    _ultimaAtividade = null;
    if (!_fechado) _controlador.add(EstadoAcessoCofre.bloqueado);
  }

  /// O app saiu de primeiro plano. A fiação deve chamar isto só em `paused`/`hidden`: `inactive` também
  /// ocorre com o diálogo biométrico do sistema e bloquearia o cofre no meio do próprio desbloqueio.
  @override
  void aoIrParaSegundoPlano() => bloquear();

  /// Interação do usuário; reinicia o prazo de inatividade. Sem efeito com o cofre bloqueado.
  @override
  void registrarAtividade() {
    if (!_desbloqueado || _verificarInatividade()) return;
    _marcarAtividade();
  }

  /// Concessão válida enquanto o cofre não bloquear; falha se já estiver bloqueado.
  ConcessaoAcessoCofre adquirirConcessao() {
    _exigirDesbloqueado();
    return ConcessaoAcessoCofre._(_geracao, this);
  }

  /// Roda [operacao] e descarta o resultado (lançando [FalhaCofreBloqueado]) se o cofre bloquear durante a espera.
  /// Se o resultado carrega segredos, passe [descartar] para zerá-los quando ele for recusado.
  ///
  /// Atenção: [FalhaCofreBloqueado] vinda daqui após a operação já ter produzido efeito (ex.: gravou algo)
  /// é falha de entrega do resultado, não de execução; o chamador não deve repetir a operação às cegas.
  Future<T> executar<T>(Future<T> Function() operacao, {void Function(T resultado)? descartar}) async {
    _exigirDesbloqueado();
    final geracao = _geracao;
    final T resultado;
    try {
      resultado = await operacao();
    } on Object {
      if (geracao != _geracao) {
        throw const FalhaCofreBloqueado();
      }
      rethrow;
    }
    if (geracao != _geracao || !_desbloqueado) {
      descartar?.call(resultado);
      throw const FalhaCofreBloqueado();
    }
    return resultado;
  }

  Future<void> fechar() async {
    _fechado = true;
    bloquear();
    await _controlador.close();
  }

  void _exigirDesbloqueado() {
    _verificarInatividade();
    if (!_desbloqueado) {
      throw const FalhaCofreBloqueado();
    }
  }

  /// Reforço ao Timer para o app suspenso (Timer pausado): confere o relógio injetado. Retorna `true` se bloqueou.
  bool _verificarInatividade() {
    final ultima = _ultimaAtividade;
    if (!_desbloqueado || ultima == null) return false;
    final decorrido = _relogio.agoraUtc().difference(ultima);
    // Relógio de parede que voltou (negativo) é tratado como expirado: na dúvida, bloqueia.
    if (!decorrido.isNegative && decorrido < inatividadeMaxima) return false;
    bloquear();
    return true;
  }

  void _marcarAtividade() {
    _ultimaAtividade = _relogio.agoraUtc();
    _timer?.cancel();
    // O Timer é monotônico: seu disparo bloqueia direto, sem depender do relógio de parede.
    _timer = Timer(inatividadeMaxima, bloquear);
  }
}
