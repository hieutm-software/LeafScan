import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class FileStorageService {
  Future<Directory> _docDir(String docId) async {
    final root = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(root.path, 'scans', docId));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<String> copyToRaw(
    String sourcePath,
    String docId,
    String pageId,
  ) async {
    final dir = await _docDir(docId);
    final dest = p.join(dir.path, 'raw_$pageId.jpg');
    await File(sourcePath).copy(dest);
    return dest;
  }

  Future<String> processedPathFor(String docId, String pageId) async {
    final dir = await _docDir(docId);
    return p.join(dir.path, 'proc_$pageId.jpg');
  }

  Future<String> tempPreviewPath(String pageId, String suffix) async {
    final temp = await getTemporaryDirectory();
    final dir = Directory(p.join(temp.path, 'leafscan_previews'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return p.join(dir.path, '${pageId}_$suffix.jpg');
  }

  Future<void> clearTempPreviews() async {
    final temp = await getTemporaryDirectory();
    final dir = Directory(p.join(temp.path, 'leafscan_previews'));
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }

  Future<void> clearTempExports() async {
    final temp = await getTemporaryDirectory();
    final dir = Directory(p.join(temp.path, 'leafscan_exports'));
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }

  Future<void> clearAllTempCaches() async {
    await clearTempPreviews();
    await clearTempExports();
  }

  Future<void> _pruneOldExports({int keepLatest = 2}) async {
    final temp = await getTemporaryDirectory();
    final dir = Directory(p.join(temp.path, 'leafscan_exports'));
    if (!await dir.exists()) return;
    final entries = <(File, DateTime)>[];
    await for (final entity in dir.list()) {
      if (entity is File) {
        try {
          final stat = await entity.stat();
          entries.add((entity, stat.modified));
        } catch (_) {}
      }
    }
    entries.sort((a, b) => b.$2.compareTo(a.$2));
    for (var i = keepLatest; i < entries.length; i++) {
      try {
        await entries[i].$1.delete();
      } catch (_) {}
    }
  }

  Future<String> exportPdfPath(String title) async {
    await _pruneOldExports();
    final temp = await getTemporaryDirectory();
    final dir = Directory(p.join(temp.path, 'leafscan_exports'));
    await dir.create(recursive: true);
    final sanitized = title
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .replaceAll(RegExp(r'\s+'), '_')
        .trim();
    final rawBase = sanitized.isEmpty ? 'LeafScan' : sanitized;
    final baseName = rawBase.length > 60 ? rawBase.substring(0, 60) : rawBase;
    final stamp = DateFormat('yyyyMMdd_HHmmss_SSS').format(DateTime.now());
    return p.join(dir.path, '${baseName}_$stamp.pdf');
  }

  Future<void> deleteFileIfExists(String path) async {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<void> deleteDocumentDirectory(String docId) async {
    final root = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(root.path, 'scans', docId));
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }
}
