import 'package:cofre/core/qr_transport/mobile_scanner.adapter.dart';
import 'package:cofre/core/qr_transport/qr_flutter.adapter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qr_flutter/qr_flutter.dart';

class _ControladorFalso extends Mock implements MobileScannerController {}

void main() {
  testWidgets('QrAnimado alterna os quadros e para ao sair da tela', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: QrAnimado(quadros: ['um', 'dois'], intervalo: Duration(milliseconds: 100)),
      ),
    );
    String dado() => (t.widget<QrImageView>(find.byType(QrImageView)).key! as ValueKey<String>).value;
    expect(dado(), 'um');
    await t.pump(const Duration(milliseconds: 100));
    expect(dado(), 'dois');
    await t.pump(const Duration(milliseconds: 100));
    expect(dado(), 'um');
    await t.pumpWidget(const SizedBox());
    expect(t.hasRunningAnimations, isFalse);
  });

  test('MobileScannerAdapter repassa só rawValue não nulo', () async {
    final c = _ControladorFalso();
    when(() => c.barcodes).thenAnswer(
      (_) => Stream.value(
        const BarcodeCapture(
          barcodes: [
            Barcode(rawValue: 'CQ1.a'),
            Barcode(),
            Barcode(rawValue: 'CQ1.b'),
          ],
        ),
      ),
    );
    expect(await MobileScannerAdapter(controlador: c).leituras.toList(), ['CQ1.a', 'CQ1.b']);
  });
}
