import 'dart:convert';
import 'dart:typed_data';

import 'package:camscan_app/services/pdf_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Valid 1x1 white PNG
  final samplePng = Uint8List.fromList(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8/5+hHgAHggJ/PchI7wAAAABJRU5ErkJggg==',
    ),
  );

  test('PdfService generates valid multi-page PDF in A4 and fitToImage modes', () async {
    const service = PdfService();

    final a4Bytes = await service.generatePdfBytes(
      images: [samplePng, samplePng],
      mode: PdfPageMode.a4,
      title: 'Test A4',
    );
    expect(a4Bytes.length, greaterThan(100));
    expect(String.fromCharCodes(a4Bytes.take(5)), '%PDF-');

    final fitBytes = await service.generatePdfBytes(
      images: [samplePng],
      mode: PdfPageMode.fitToImage,
      title: 'Test Fit',
    );
    expect(fitBytes.length, greaterThan(100));
    expect(String.fromCharCodes(fitBytes.take(5)), '%PDF-');
  });
}
