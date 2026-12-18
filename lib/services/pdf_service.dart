import 'dart:io';
import 'dart:isolate';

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

  static Future<String> _buildAndWritePdf({
    required List<String> imagePaths,
    required String outputPath,
    required String modeName,
    required String title,
  }) async {
    final mode = PdfPageMode.values.firstWhere(
      (m) => m.name == modeName,
      orElse: () => PdfPageMode.a4,
    );
    final doc = pw.Document(title: title, creator: 'LeafScan Offline');
    var addedPages = 0;

    for (final path in imagePaths) {
      final file = File(path);
      if (!await file.exists()) continue;
      final bytes = await file.readAsBytes();
      final image = pw.MemoryImage(bytes);
      addedPages++;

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

    if (addedPages == 0) {
      throw StateError('Không có trang ảnh hợp lệ để xuất PDF.');
    }

    final pdfBytes = await doc.save();
    await File(outputPath).writeAsBytes(pdfBytes, flush: true);
    return outputPath;
  }

  Future<File> generatePdfFile({
    required String title,
    required List<String> imagePaths,
    required String outputPath,
    PdfPageMode mode = PdfPageMode.a4,
  }) async {
    final paths = List<String>.from(imagePaths);
    final modeName = mode.name;

    final writtenPath = await Isolate.run(
      () => _buildAndWritePdf(
        imagePaths: paths,
        outputPath: outputPath,
        modeName: modeName,
        title: title,
      ),
    );
    return File(writtenPath);
  }

  Future<void> sharePdf(File pdfFile, {String? subject}) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(pdfFile.path, mimeType: 'application/pdf')],
        subject: subject,
      ),
    );
  }

  Future<void> openPdf(File pdfFile, {String? title}) async {
    final result = await OpenFilex.open(pdfFile.path);
    if (result.type != ResultType.done) {
      await printPdf(pdfFile, title ?? 'LeafScan Document');
    }
  }

  Future<void> printPdf(File pdfFile, String title) async {
    final bytes = await pdfFile.readAsBytes();
    await Printing.layoutPdf(
      name: title,
      onLayout: (_) async => bytes,
    );
  }
}
