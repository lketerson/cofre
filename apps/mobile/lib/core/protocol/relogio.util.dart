abstract interface class Relogio {
  /// Instante atual em UTC.
  DateTime agoraUtc();
}

final class RelogioSistema implements Relogio {
  const RelogioSistema();

  @override
  DateTime agoraUtc() => DateTime.now().toUtc();
}
