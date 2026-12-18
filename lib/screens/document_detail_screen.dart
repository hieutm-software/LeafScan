import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/scan_models.dart';
import '../providers/scan_session_provider.dart';
import '../scanner/scanner_isolate.dart';
import '../services/database_service.dart';
import '../services/file_storage_service.dart';
import '../services/pdf_service.dart';
import '../theme/app_theme.dart';
import 'camera_screen.dart';
import 'crop_screen.dart';

class DocumentDetailScreen extends StatefulWidget {
  const DocumentDetailScreen({super.key, required this.documentId});

  final String documentId;

  @override
  State<DocumentDetailScreen> createState() => _DocumentDetailScreenState();
}

class _DocumentDetailScreenState extends State<DocumentDetailScreen> {
  ScanDocument? _doc;
  List<ScanPage> _pages = [];
  bool _isLoading = true;
  bool _isBusy = false;
  int _imageVersion = 0;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = context.read<DatabaseService>();
    final doc = await db.getDocument(widget.documentId);
    final pages = await db.getPages(widget.documentId);
    if (mounted) {
      setState(() {
        _doc = doc;
        _pages = pages;
        _isLoading = false;
      });
    }
  }

  Future<void> _renameDocument() async {
    if (_doc == null) return;
    final ctrl = TextEditingController(text: _doc!.title);
    try {
      final title = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Đổi tên tài liệu'),
          content: TextField(controller: ctrl, autofocus: true),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('Lưu'),
            ),
          ],
        ),
      );
      if (title != null && title.isNotEmpty && mounted) {
        await context.read<DatabaseService>().renameDocument(_doc!.id, title);
        await _load();
      }
    } finally {
      ctrl.dispose();
    }
  }

  Future<void> _addPagesViaCamera() async {
    final session = context.read<ScanSessionProvider>();
    session.clear();
    final savedDocId = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => CameraScreen(existingDocId: widget.documentId),
      ),
    );
    if (savedDocId == null) session.clear();
    if (mounted) await _load();
  }

  Future<void> _addPagesViaGallery() async {
    if (_isBusy) return;
    try {
      final images = await _picker.pickMultiImage();
      if (images.isEmpty || !mounted) return;
      setState(() => _isBusy = true);
      final session = context.read<ScanSessionProvider>();
      session.clear();
      try {
        for (final img in images) {
          await session.addImage(img.path);
        }
      } finally {
        if (mounted) setState(() => _isBusy = false);
      }
      if (!mounted) return;
      final savedDocId = await Navigator.push<String>(
        context,
        MaterialPageRoute(
          builder: (_) => CropScreen.session(existingDocId: widget.documentId),
        ),
      );
      if (savedDocId == null) session.clear();
      if (mounted) await _load();
    } catch (e) {
      if (mounted) {
        setState(() => _isBusy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể nhập ảnh từ thư viện: $e')),
        );
      }
    }
  }

  Future<void> _reprocessPage(ScanPage updatedPage) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await ScannerIsolate.processPage(
        rawPath: updatedPage.rawPath,
        outputPath: updatedPage.processedPath,
        corners: updatedPage.corners,
        filter: updatedPage.filterType,
        rotationDeg: updatedPage.rotationDeg,
      );
      final fileImage = FileImage(File(updatedPage.processedPath));
      await fileImage.evict();
      await ResizeImage.resizeIfNeeded(180, null, fileImage).evict();
      if (!mounted) return;
      await context.read<DatabaseService>().updatePage(updatedPage);
      _imageVersion++;
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi cập nhật trang: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _editPageCrop(ScanPage page) async {
    final updated = await Navigator.push<ScanPage>(
      context,
      MaterialPageRoute(builder: (_) => CropScreen.editPage(page: page)),
    );
    if (updated != null && mounted) {
      await _reprocessPage(updated);
    }
  }

  Future<void> _changePageFilter(ScanPage page) async {
    final chosen = await showModalBottomSheet<FilterType>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Chọn bộ lọc màu',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
            for (final f in FilterType.values)
              ListTile(
                title: Text(f.label),
                trailing: page.filterType == f ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(ctx, f),
              ),
          ],
        ),
      ),
    );
    if (chosen != null && chosen != page.filterType && mounted) {
      await _reprocessPage(page.copyWith(filterType: chosen));
    }
  }

  Future<void> _deletePage(ScanPage page, int displayIndex) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Xóa trang ${displayIndex + 1}?'),
        content: const Text('Trang này sẽ bị xóa vĩnh viễn khỏi tài liệu.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final db = context.read<DatabaseService>();
    final storage = context.read<FileStorageService>();
    await db.deletePage(page.id, widget.documentId);
    await storage.deleteFileIfExists(page.rawPath);
    await storage.deleteFileIfExists(page.processedPath);
    await _load();
  }

  void _openFullScreenPage(ScanPage page, int index) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Theme(
          data: AppTheme.darkScanner(),
          child: Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(title: Text('Trang ${index + 1}')),
            body: Center(
              child: InteractiveViewer(
                minScale: 1.0,
                maxScale: 4.0,
                child: Image.file(
                  File(page.processedPath),
                  key: ValueKey('full_${page.id}_$_imageVersion'),
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _onReorderItem(int oldIndex, int newIndex) async {
    final list = List<ScanPage>.from(_pages);
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    setState(() => _pages = list);

    await context.read<DatabaseService>().reorderPages(
          widget.documentId,
          list.map((p) => p.id).toList(),
        );
    await _load();
  }

  Future<void> _showExportSheet() async {
    if (_doc == null || _pages.isEmpty) return;
    PdfPageMode selectedMode = PdfPageMode.a4;

    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Xuất PDF (${_pages.length} trang)',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<PdfPageMode>(
                  segments: [
                    for (final m in PdfPageMode.values)
                      ButtonSegment(value: m, label: Text(m.label)),
                  ],
                  selected: {selectedMode},
                  onSelectionChanged: (s) =>
                      setSheetState(() => selectedMode = s.first),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _exportPdf(selectedMode, action: 'preview');
                        },
                        icon: const Icon(Icons.visibility_outlined),
                        label: const Text('Xem / Lưu PDF'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.teal,
                          foregroundColor: AppTheme.navy,
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _exportPdf(selectedMode, action: 'share');
                        },
                        icon: const Icon(Icons.share_rounded),
                        label: const Text('Chia sẻ PDF'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _exportPdf(selectedMode, action: 'open');
                    },
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: const Text('Mở bằng ứng dụng PDF khác'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _exportPdf(PdfPageMode mode, {required String action}) async {
    if (_isBusy || _doc == null || _pages.isEmpty) return;
    setState(() => _isBusy = true);
    try {
      final storage = context.read<FileStorageService>();
      final pdfService = context.read<PdfService>();
      final outPath = await storage.exportPdfPath(_doc!.title);
      final file = await pdfService.generatePdfFile(
        title: _doc!.title,
        imagePaths: _pages.map((p) => p.processedPath).toList(),
        outputPath: outPath,
        mode: mode,
      );
      if (action == 'share') {
        await pdfService.sharePdf(file, subject: _doc!.title);
      } else if (action == 'preview') {
        await pdfService.printPdf(file, _doc!.title);
      } else {
        await pdfService.openPdf(file, title: _doc!.title);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi xuất PDF: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isBusy,
      child: Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: _isBusy ? null : _renameDocument,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  _doc?.title ?? 'Tài liệu',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.edit_outlined, size: 16),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Xuất PDF',
            icon: const Icon(Icons.picture_as_pdf_rounded),
            onPressed: (_isBusy || _pages.isEmpty) ? null : _showExportSheet,
          ),
        ],
      ),
      body: Stack(
        children: [
          if (_isLoading)
            const Center(child: CircularProgressIndicator())
          else if (_pages.isEmpty)
            const Center(child: Text('Tài liệu chưa có trang nào.'))
          else
            ReorderableListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              itemCount: _pages.length,
              onReorderItem: _onReorderItem,
              itemBuilder: (ctx, i) {
                final page = _pages[i];
                return Card(
                  key: ValueKey(page.id),
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Trang ${i + 1}  •  ${page.filterType.label}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                            const Spacer(),
                            const Icon(
                              Icons.drag_handle_rounded,
                              color: Colors.grey,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        GestureDetector(
                          onTap: () => _openFullScreenPage(page, i),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 360),
                              child: Center(
                                child: Image.file(
                                  File(page.processedPath),
                                  key: ValueKey('${page.id}_$_imageVersion'),
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, _, _) => const Padding(
                                    padding: EdgeInsets.all(24),
                                    child: Icon(
                                      Icons.broken_image_outlined,
                                      size: 40,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            TextButton.icon(
                              onPressed: () => _editPageCrop(page),
                              icon: const Icon(Icons.crop_rounded, size: 18),
                              label: const Text('Cắt lại'),
                            ),
                            TextButton.icon(
                              onPressed: () => _changePageFilter(page),
                              icon: const Icon(Icons.tune_rounded, size: 18),
                              label: const Text('Bộ lọc'),
                            ),
                            TextButton.icon(
                              onPressed: () => _reprocessPage(
                                page.copyWith(
                                  rotationDeg: (page.rotationDeg + 90) % 360,
                                  corners: page.corners.rotate90Clockwise(),
                                ),
                              ),
                              icon: const Icon(
                                Icons.rotate_right_rounded,
                                size: 18,
                              ),
                              label: const Text('Xoay'),
                            ),
                            IconButton(
                              tooltip: 'Xóa trang',
                              icon: const Icon(
                                Icons.delete_outline,
                                color: Colors.red,
                                size: 20,
                              ),
                              onPressed: () => _deletePage(page, i),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          if (_isBusy)
            Container(
              color: Colors.black45,
              child: const Center(
                child: CircularProgressIndicator(color: AppTheme.teal),
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Row(
            children: [
              IconButton.outlined(
                tooltip: 'Thêm ảnh từ thư viện',
                onPressed: _isBusy ? null : _addPagesViaGallery,
                icon: const Icon(Icons.photo_library_outlined),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isBusy ? null : _addPagesViaCamera,
                  icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                  label: const Text('Chụp thêm'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.teal,
                    foregroundColor: AppTheme.navy,
                  ),
                  onPressed:
                      (_isBusy || _pages.isEmpty) ? null : _showExportSheet,
                  icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                  label: const Text(
                    'Xuất PDF',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}
