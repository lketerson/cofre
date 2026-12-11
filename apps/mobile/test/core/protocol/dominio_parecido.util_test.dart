import 'package:cofre/core/protocol/dominio_parecido.util.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const salvos = ['exemplo.com', 'contas.banco-ficticio.com.br', 'loja.example.net'];

  group('avisa', () {
    final casos = <String, DominioParecido>{
      'contas.exernplo.com': const DominioParecido(salvo: 'exemplo.com', pedido: 'exernplo.com', de: 'rn', para: 'm'),
      'exemp1o.com': const DominioParecido(salvo: 'exemplo.com', pedido: 'exemp1o.com', de: '1', para: 'l'),
      'banco-fict1cio.com.br': const DominioParecido(salvo: 'banco-ficticio.com.br', pedido: 'banco-fict1cio.com.br'),
      'exampie.net': const DominioParecido(salvo: 'example.net', pedido: 'exampie.net'),
      'exemplo.co': const DominioParecido(salvo: 'exemplo.com', pedido: 'exemplo.co'),
    };
    casos.forEach((host, esperado) {
      test(host, () => expect(DetectorDominioParecido.verificar(host, salvos), esperado));
    });
  });

  group('fica quieto', () {
    for (final host in [
      'exemplo.com', // o próprio
      'login.exemplo.com', // subdomínio irmão
      'outro.banco-ficticio.com.br', // mesmo domínio com sufixo genérico
      'jornal-ficticio.org', // nada a ver
      'abcd.com', // nome curto demais para distância 1
      'exemplo.com.atacante.net', // limite conhecido: sem PSL
      '127.0.0.1',
      'localhost',
    ]) {
      test(host, () => expect(DetectorDominioParecido.verificar(host, salvos), isNull));
    }

    test('host salvo vazio é ignorado', () {
      expect(DetectorDominioParecido.verificar('exernplo.com', const ['', 'localhost']), isNull);
    });

    test('sem sites salvos', () => expect(DetectorDominioParecido.verificar('exernplo.com', const []), isNull));

    test('nome curto não compara por distância', () {
      expect(DetectorDominioParecido.verificar('abce.com', const ['abcd.com']), isNull);
    });
  });
}
