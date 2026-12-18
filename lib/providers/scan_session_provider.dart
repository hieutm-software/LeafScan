import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../models/scan_models.dart';
import '../scanner/scanner_isolate.dart';
import '../services/database_service.dart';
import '../services/file_storage_service.dart';

class DraftScanPage {
  DraftScanPage({
    required this.tempId,
    required this.sourcePath,
    this.corners = QuadCorners.defaultQuad,
    this.filterType = FilterType.magicColor,
    this.rotationDeg = 0,
    this.previewPath,
    this.isDetecting = false,
  });

  final String tempId;
  final String sourcePath;
  QuadCorners corners;
  FilterType filterType;
  int rotationDeg;
  String? previewPath;
  bool isDetecting;
}

class ScanSessionProvider extends ChangeNotifier {
  ScanSessionProvider({
    required this.db,
    required this.storage,
  });

  final DatabaseService db;
  final FileStorageService storage;
  final Uuid _uuid = const Uuid();

  final List<DraftScanPage> _drafts = [];
  bool _isSaving = false;

  List<DraftScanPage> get drafts => List.unmodifiable(_drafts);
  bool get isSaving => _isSaving;

  void clear() {
    _drafts.clear();
    storage.clearTempPreviews();
    notifyListeners();
  }

  Future<DraftScanPage> addImage(String sourcePath) async {
    final draft = DraftScanPage(
      tempId: _uuid.v4(),
      sourcePath: sourcePath,
      isDetecting: true,
    );
    _drafts.add(draft);
    notifyListeners();

    try {
      draft.corners = await ScannerIsolate.detectCorners(sourcePath);
    } catch (_) {
      draft.corners = QuadCorners.defaultQuad;
    } finally {
      draft.isDetecting = false;
      notifyListeners();
    }
    return draft;
  }

  void updateCorners(int index, QuadCorners corners) {
    if (index < 0 || index >= _drafts.length) return;
    _drafts[index].corners = corners;
    _drafts[index].previewPath = null;
    notifyListeners();
  }

  void rotateDraft(int index) {
    if (index < 0 || index >= _drafts.length) return;
    _drafts[index].rotationDeg = (_drafts[index].rotationDeg + 90) % 360;
    _drafts[index].corners = _drafts[index].corners.rotate90Clockwise();
    _drafts[index].previewPath = null;
    notifyListeners();
  }

  void updateFilter(int index, FilterType filter) {
    if (index < 0 || index >= _drafts.length) return;
    _drafts[index].filterType = filter;
    _drafts[index].previewPath = null;
    notifyListeners();
  }

  void applyFilterToAll(FilterType filter, {int? keepPreviewIndex}) {
    for (var i = 0; i < _drafts.length; i++) {
      final d = _drafts[i];
      final keepCurrent = i == keepPreviewIndex && d.filterType == filter;
      d.filterType = filter;
      if (!keepCurrent) {
        if (d.previewPath != null) {
          storage.deleteFileIfExists(d.previewPath!);
        }
        d.previewPath = null;
      }
    }
    notifyListeners();
  }

  void removeDraft(int index) {
    if (index < 0 || index >= _drafts.length) return;
    final removed = _drafts.removeAt(index);
    if (removed.previewPath != null) {
      storage.deleteFileIfExists(removed.previewPath!);
    }
    notifyListeners();
  }

  Future<String?> renderDraftPreview(int index) async {
    if (index < 0 || index >= _drafts.length) return null;
    final draft = _drafts[index];
    final previousPreview = draft.previewPath;
    final suffix =
        '${draft.filterType.name}_${draft.rotationDeg}_${DateTime.now().millisecondsSinceEpoch}';
    final outPath = await storage.tempPreviewPath(draft.tempId, suffix);
    await ScannerIsolate.processPage(
      rawPath: draft.sourcePath,
      outputPath: outPath,
      corners: draft.corners,
      filter: draft.filterType,
      rotationDeg: draft.rotationDeg,
      jpegQuality: 85,
      maxOutputSide: 1400,
    );
    draft.previewPath = outPath;
    if (previousPreview != null && previousPreview != outPath) {
      await storage.deleteFileIfExists(previousPreview);
    }
    notifyListeners();
    return outPath;
  }

  Future<String> commitSession({
    String? existingDocId,
    String? title,
    String? folderId,
  }) async {
    if (_isSaving) {
      throw StateError('Đang lưu tài liệu, vui lòng chờ.');
    }
    if (_drafts.isEmpty) {
      throw StateError('Chưa có trang nào để lưu.');
    }

    _isSaving = true;
    notifyListeners();

    final isNewDoc = existingDocId == null;
    final docId = existingDocId ?? _uuid.v4();
    final createdFiles = <String>[];

    try {
      int startIndex = 0;
      if (!isNewDoc) {
        final existingPages = await db.getPages(docId);
        startIndex = existingPages.length;
      }

      final pagesToInsert = <ScanPage>[];
      for (var i = 0; i < _drafts.length; i++) {
        final draft = _drafts[i];
        final pageId = _uuid.v4();
        final rawPath = await storage.copyToRaw(draft.sourcePath, docId, pageId);
        createdFiles.add(rawPath);

        final procPath = await storage.processedPathFor(docId, pageId);
        await ScannerIsolate.processPage(
          rawPath: rawPath,
          outputPath: procPath,
          corners: draft.corners,
          filter: draft.filterType,
          rotationDeg: draft.rotationDeg,
        );
        createdFiles.add(procPath);

        pagesToInsert.add(
          ScanPage(
            id: pageId,
            documentId: docId,
            pageIndex: startIndex + i,
            rawPath: rawPath,
            processedPath: procPath,
            corners: draft.corners,
            filterType: draft.filterType,
            rotationDeg: draft.rotationDeg,
            createdAt: DateTime.now(),
          ),
        );
      }

      final resolvedTitle = isNewDoc
          ? ((title != null && title.trim().isNotEmpty)
              ? title.trim()
              : 'Scan ${DateFormat('dd-MM-yyyy HH:mm').format(DateTime.now())}')
          : null;

      await db.savePagesAtomic(
        documentId: docId,
        pages: pagesToInsert,
        newDocumentTitle: resolvedTitle,
        folderId: folderId,
      );

      _drafts.clear();
      await storage.clearTempPreviews();
      return docId;
    } catch (_) {
      for (final filePath in createdFiles) {
        await storage.deleteFileIfExists(filePath);
      }
      if (isNewDoc) {
        await storage.deleteDocumentDirectory(docId);
      }
      rethrow;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }
}
