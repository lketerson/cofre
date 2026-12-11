/// Site salvo com que um host desconhecido se parece; `de`/`para` só vêm quando a troca de letras foi achada.
final class DominioParecido {
  const DominioParecido({required this.salvo, required this.pedido, this.de, this.para});

  /// Domínio do site salvo (ex.: `exemplo.com`) e do pedido (ex.: `exernplo.com`).
  final String salvo;
  final String pedido;
  final String? de;
  final String? para;

  @override
  bool operator ==(Object other) =>
      other is DominioParecido &&
      other.salvo == salvo &&
      other.pedido == pedido &&
      other.de == de &&
      other.para == para;

  @override
  int get hashCode => Object.hash(salvo, pedido, de, para);
}

/// Aviso de domínio que imita um site salvo (ex.: `rn` no lugar de `m`). Só avisa; não bloqueia nem decide nada.
///
/// shortcut: sem lista de sufixos públicos (PSL). O domínio é os 2 últimos rótulos, ou 3 quando o penúltimo é um
/// sufixo genérico (`com.br`, `co.uk`); `exemplo.com.atacante.net` não é pego e `xn--` é comparado como texto.
/// Trocar por uma PSL se surgir falso positivo ou negativo relevante.
abstract final class DetectorDominioParecido {
  static const _trocas = [('rn', 'm'), ('vv', 'w'), ('cl', 'd'), ('0', 'o'), ('1', 'l')];
  static const _sufixosGenericos = {'com', 'net', 'org', 'gov', 'edu', 'co', 'ac'};
  static const _tamanhoMinimo = 5;

  /// [host] do pedido contra os hosts das origens salvas. Mesmo domínio que algum salvo: `null` (é o mesmo site).
  static DominioParecido? verificar(String host, Iterable<String> salvos) {
    final pedido = _dominio(host);
    if (pedido == null) return null;
    final dominios = {for (final s in salvos) ?_dominio(s)};
    if (dominios.contains(pedido)) return null;
    final esqueleto = _esqueleto(pedido);
    for (final salvo in dominios) {
      if (_esqueleto(salvo) == esqueleto) {
        final troca = _trocas.where((t) => pedido.contains(t.$1) && !salvo.contains(t.$1)).firstOrNull;
        return DominioParecido(salvo: salvo, pedido: pedido, de: troca?.$1, para: troca?.$2);
      }
    }
    for (final salvo in dominios) {
      if (_nome(salvo).length >= _tamanhoMinimo &&
          _nome(pedido).length >= _tamanhoMinimo &&
          _distanciaUm(pedido, salvo)) {
        return DominioParecido(salvo: salvo, pedido: pedido);
      }
    }
    return null;
  }

  static String? _dominio(String host) {
    final h = host.toLowerCase();
    if (h.isEmpty || h.startsWith('[') || RegExp(r'^[0-9.]+$').hasMatch(h)) return null; // IP não tem domínio
    final rotulos = h.split('.');
    if (rotulos.length < 2) return null;
    final n = rotulos.length >= 3 && _sufixosGenericos.contains(rotulos[rotulos.length - 2]) ? 3 : 2;
    return rotulos.sublist(rotulos.length - n).join('.');
  }

  /// Primeiro rótulo do domínio: nomes curtos (`bb.com` x `bc.com`) dariam alarme falso demais.
  static String _nome(String dominio) => dominio.split('.').first;

  static String _esqueleto(String s) => _trocas.fold(s, (acc, t) => acc.replaceAll(t.$1, t.$2));

  /// Exatamente uma letra trocada, inserida ou removida.
  static bool _distanciaUm(String a, String b) {
    if (a == b || (a.length - b.length).abs() > 1) return false;
    var i = 0;
    while (i < a.length && i < b.length && a[i] == b[i]) {
      i++;
    }
    if (a.length == b.length) return a.substring(i + 1) == b.substring(i + 1);
    return a.length > b.length ? a.substring(i + 1) == b.substring(i) : a.substring(i) == b.substring(i + 1);
  }
}
