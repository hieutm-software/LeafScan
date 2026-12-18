import 'dart:io';
import 'dart:typed_data';

import 'package:open_filex/open_filex.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

enum PdfPageMode {
  a4('Khổ A4 chuẩn'),
  fitToImage('Vừa khít ảnh');

  const PdfPageMode(this.label);
  final String label;
}

class PdfService {
  const PdfService();

  Future<Uint8List> generatePdfBytes({
    required List<Uint8List> images,
    PdfPageMode mode = PdfPageMode.a4,
    String title = 'LeafScan Document',
  }) async {
    final doc = pw.Document(title: title, creator: 'LeafScan Offline');

    for (final bytes in images) {
      final image = pw.MemoryImage(bytes);

      if (mode == PdfPageMode.a4) {
        doc.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.all(16),
            build: (context) => pw.Center(
              child: pw.Image(image, fit: pw.BoxFit.contain),
            ),
          ),
        );
      } else {
        final w = (image.width ?? 595).toDouble();
        final h = (image.height ?? 842).toDouble();
        // Scale down to standard 72dpi PDF points while preserving aspect ratio
        const targetWidth = 595.0;
        final ratio = w > 0 ? targetWidth / w : 1.0;
        final format = PdfPageFormat(
          targetWidth,
          h * ratio,
          marginAll: 0,
        );
        doc.addPage(
          pw.Page(
            pageFormat: format,
            build: (context) => pw.Image(image, fit: pw.BoxFit.fill),
          ),
        );
      }
    }

    return doc.save();
  }

  Future<File> generatePdfFile({
    required String title,
    required List<String> imagePaths,
    required String outputPath,
    PdfPageMode mode = PdfPageMode.a4,
  }) async {
    final bytesList = <Uint8List>[];
    for (final path in imagePaths) {
      final file = File(path);
      if (await file.exists()) {
        bytesList.add(await file.readAsBytes());
      }
    }
    if (bytesList.isEmpty) {
      throw StateError('Không có trang ảnh hợp lệ để xuất PDF.');
    }

    final pdfBytes = await generatePdfBytes(
      images: bytesList,
      mode: mode,
      title: title,
    );
    final outFile = File(outputPath);
    await outFile.writeAsBytes(pdfBytes, flush: true);
    return outFile;
  }

  Future<void> sharePdf(File pdfFile, {String? subject}) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(pdfFile.path, mimeType: 'application/pdf')],
        subject: subject,
      ),
    );
  }

  Future<void> openPdf(File pdfFile) async {
    await OpenFilex.open(pdfFile.path);
  }

  Future<void> printPdf(File pdfFile, String title) async {
    final bytes = await pdfFile.readAsBytes();
    await Printing.layoutPdf(
      name: title,
      onLayout: (_) async => bytes,
    );
  }
}
