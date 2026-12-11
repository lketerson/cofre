import 'dart:typed_data';

import 'package:cofre/core/errors/app.exception.dart';
import 'package:cofre/core/storage/chave_banco.service.dart';
import 'package:cofre/core/storage/seguro.storage.interface.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/credenciais/apoio.fake.dart';

class _Memoria implements ArmazenamentoSeguroInterface {
  final mapa = <String, Uint8List>{};
  @override
  Future<Uint8List?> ler(String chave) async => mapa[chave] == null ? null : Uint8List.fromList(mapa[chave]!);
  @override
  Future<void> gravar(String chave, Uint8List valor) async => mapa[chave] = Uint8List.fromList(valor);
  @override
  Future<void> excluir(String chave) async => mapa.remove(chave);
  @override
  Future<bool> contem(String chave) async => mapa.containsKey(chave);
}

void main() {
  test('gera 32 bytes na primeira vez e reutiliza depois', () async {
    final arm = _Memoria();
    final s = ServicoChaveBanco(armazenamento: arm, fonte: FonteFalsa());
    final a = await s.obterOuCriar();
    final b = await s.obterOuCriar();
    expect(a, hasLength(32));
    expect(b, a);
    expect(arm.mapa, hasLength(1));
  });

  test('apagar remove a chave e a próxima é nova', () async {
    final s = ServicoChaveBanco(armazenamento: _Memoria(), fonte: FonteFalsa());
    final a = Uint8List.fromList(await s.obterOuCriar());
    await s.apagar();
    expect(await s.obterOuCriar(), isNot(a));
  });

  test('chave guardada com tamanho errado lança e não é sobrescrita', () async {
    final arm = _Memoria()..mapa['banco_local.chave.v1'] = Uint8List.fromList([1, 2, 3]);
    final s = ServicoChaveBanco(armazenamento: arm, fonte: FonteFalsa());
    await expectLater(s.obterOuCriar(), throwsA(isA<ExcecaoArmazenamento>()));
    expect(arm.mapa['banco_local.chave.v1'], [1, 2, 3]);
  });
}
