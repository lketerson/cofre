import 'dart:async';

import '../../../../core/biometrics/autenticacao_biometrica.interface.dart';
import '../../../../core/errors/app.failure.dart';
import '../../../../core/protocol/relogio.util.dart';
import '../enums/estado_acesso_cofre.enum.dart';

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
class ServicoAcessoCofre {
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

  /// Muda a cada bloqueio/desbloqueio; incrementa também ao bloquear para invalidar o que estava pendente.
  int _geracao = 0;

  Stream<EstadoAcessoCofre> get estados => _controlador.stream;

  EstadoAcessoCofre get estado {
    _verificarInatividade();
    return _desbloqueado ? EstadoAcessoCofre.desbloqueado : EstadoAcessoCofre.bloqueado;
  }

  /// Autentica e desbloqueia. Se o cofre for bloqueado (ou o serviço fechado) durante a espera, não desbloqueia.
  Future<void> desbloquear() async {
    final geracao = _geracao;
    final ok = await _biometria.autenticar();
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
    _geracao++;
    if (!_desbloqueado) return;
    _desbloqueado = false;
    _ultimaAtividade = null;
    if (!_fechado) _controlador.add(EstadoAcessoCofre.bloqueado);
  }

  /// O app saiu de primeiro plano.
  void aoIrParaSegundoPlano() => bloquear();

  /// Interação do usuário; reinicia o prazo de inatividade. Sem efeito com o cofre bloqueado.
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
  Future<T> executar<T>(Future<T> Function() operacao) async {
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

  /// Confere o relógio injetado além do Timer, que pode atrasar com o app suspenso. Retorna `true` se bloqueou.
  bool _verificarInatividade() {
    final ultima = _ultimaAtividade;
    if (!_desbloqueado || ultima == null) return false;
    if (_relogio.agoraUtc().difference(ultima) < inatividadeMaxima) return false;
    bloquear();
    return true;
  }

  void _marcarAtividade() {
    _ultimaAtividade = _relogio.agoraUtc();
    _timer?.cancel();
    _timer = Timer(inatividadeMaxima, _verificarInatividade);
  }
}
