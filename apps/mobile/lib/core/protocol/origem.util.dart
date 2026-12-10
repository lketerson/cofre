/// Normaliza uma URL para a origem `https://host[:porta]` e compara origens exatamente.
///
/// Só aceita HTTPS, sem userinfo, com host ASCII: a extensão já envia a origem serializada pelo navegador
/// (IDNA aplicado), então host com Unicode é recusado em vez de convertido aqui.
abstract final class NormalizadorOrigem {
  static final _hostValido = RegExp(r'^[a-z0-9.\-\[\]:]+$');

  /// Retorna a origem normalizada ou `null` se a entrada não for uma origem permitida.
  static String? normalizar(String entrada) {
    final Uri uri;
    try {
      uri = Uri.parse(entrada);
    } on FormatException {
      return null;
    }
    if (uri.scheme != 'https' || uri.userInfo.isNotEmpty || uri.host.isEmpty) return null;
    final host = uri.host.toLowerCase();
    if (!_hostValido.hasMatch(host) || host.endsWith('.') || host.startsWith('.') || host.contains('..')) {
      return null;
    }
    // Uri.parse decodifica %xx no host: exigir o host literal no texto recusa host escapado.
    if (!entrada.toLowerCase().contains('//$host')) return null;
    final porta = uri.hasPort && uri.port != 443 ? ':${uri.port}' : '';
    return 'https://$host$porta';
  }

  /// Igualdade exata das origens normalizadas; nunca por prefixo ou sufixo.
  static bool mesmaOrigem(String a, String b) {
    final na = normalizar(a);
    return na != null && na == normalizar(b);
  }
}
