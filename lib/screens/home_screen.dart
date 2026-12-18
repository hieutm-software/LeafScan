import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/scan_models.dart';
import '../providers/library_provider.dart';
import '../providers/scan_session_provider.dart';
import '../services/file_storage_service.dart';
import '../services/pdf_service.dart';
import '../theme/app_theme.dart';
import 'camera_screen.dart';
import 'crop_screen.dart';
import 'document_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<FileStorageService>().clearAllTempCaches();
      context.read<LibraryProvider>().loadAll();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openCamera() async {
    final session = context.read<ScanSessionProvider>();
    session.clear();
    final savedDocId = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => CameraScreen(
          targetFolderId: context.read<LibraryProvider>().selectedFolderId,
        ),
      ),
    );
    if (!mounted) return;
    if (savedDocId == null) session.clear();
    await context.read<LibraryProvider>().refreshDocuments();
    if (savedDocId != null && mounted) {
      await _openDocument(savedDocId);
    }
  }

  Future<void> _importFromGallery() async {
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
          builder: (_) => CropScreen.session(
            targetFolderId: context.read<LibraryProvider>().selectedFolderId,
          ),
        ),
      );
      if (!mounted) return;
      if (savedDocId == null) session.clear();
      await context.read<LibraryProvider>().refreshDocuments();
      if (savedDocId != null && mounted) {
        await _openDocument(savedDocId);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isBusy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể nhập ảnh từ thư viện: $e')),
        );
      }
    }
  }

  Future<void> _openDocument(String docId) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DocumentDetailScreen(documentId: docId),
      ),
    );
    if (mounted) {
      await context.read<LibraryProvider>().refreshDocuments();
    }
  }

  Future<void> _showCreateFolderDialog() async {
    final controller = TextEditingController();
    try {
      final name = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Tạo thư mục mới'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'VD: Hóa đơn, Hợp đồng...'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: const Text('Tạo'),
            ),
          ],
        ),
      );
      if (name != null && name.isNotEmpty && mounted) {
        await context.read<LibraryProvider>().createFolder(name);
      }
    } finally {
      controller.dispose();
    }
  }

  Future<void> _showFolderOptions(ScanFolder folder) async {
    final lib = context.read<LibraryProvider>();
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Đổi tên thư mục'),
              onTap: () async {
                Navigator.pop(ctx);
                final ctrl = TextEditingController(text: folder.name);
                try {
                  final newName = await showDialog<String>(
                    context: context,
                    builder: (dCtx) => AlertDialog(
                      title: const Text('Đổi tên thư mục'),
                      content: TextField(controller: ctrl, autofocus: true),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dCtx),
                          child: const Text('Hủy'),
                        ),
                        FilledButton(
                          onPressed: () =>
                              Navigator.pop(dCtx, ctrl.text.trim()),
                          child: const Text('Lưu'),
                        ),
                      ],
                    ),
                  );
                  if (newName != null && newName.isNotEmpty) {
                    await lib.renameFolder(folder.id, newName);
                  }
                } finally {
                  ctrl.dispose();
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text(
                'Xóa thư mục (giữ lại tài liệu)',
                style: TextStyle(color: Colors.red),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (dCtx) => AlertDialog(
                    title: const Text('Xóa thư mục?'),
                    content: Text(
                      'Xóa thư mục "${folder.name}"? Các tài liệu bên trong vẫn được giữ lại ở mục Tất cả.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dCtx, false),
                        child: const Text('Hủy'),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.red,
                        ),
                        onPressed: () => Navigator.pop(dCtx, true),
                        child: const Text('Xóa'),
                      ),
                    ],
                  ),
                );
                if (ok == true) {
                  await lib.deleteFolder(folder.id);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _renameDocument(ScanDocument doc) async {
    final ctrl = TextEditingController(text: doc.title);
    try {
      final newTitle = await showDialog<String>(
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
      if (newTitle != null && newTitle.isNotEmpty && mounted) {
        await context.read<LibraryProvider>().renameDocument(doc.id, newTitle);
      }
    } finally {
      ctrl.dispose();
    }
  }

  Future<void> _moveDocument(ScanDocument doc) async {
    final lib = context.read<LibraryProvider>();
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Di chuyển tới thư mục',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.folder_off_outlined),
              title: const Text('Không thuộc thư mục (Tất cả)'),
              trailing: doc.folderId == null ? const Icon(Icons.check) : null,
              onTap: () async {
                Navigator.pop(ctx);
                await lib.moveDocument(doc.id, null);
              },
            ),
            for (final folder in lib.folders)
              ListTile(
                leading: const Icon(Icons.folder_outlined),
                title: Text(folder.name),
                trailing:
                    doc.folderId == folder.id ? const Icon(Icons.check) : null,
                onTap: () async {
                  Navigator.pop(ctx);
                  await lib.moveDocument(doc.id, folder.id);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _quickExportPdf(ScanDocument doc) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    final lib = context.read<LibraryProvider>();
    final pdfService = context.read<PdfService>();
    final storage = context.read<FileStorageService>();

    try {
      final pages = await lib.db.getPages(doc.id);
      if (pages.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Tài liệu chưa có trang nào để xuất PDF.')),
          );
        }
        return;
      }
      final outPath = await storage.exportPdfPath(doc.title);
      final file = await pdfService.generatePdfFile(
        title: doc.title,
        imagePaths: pages.map((e) => e.processedPath).toList(),
        outputPath: outPath,
      );
      await pdfService.sharePdf(file, subject: doc.title);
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

  Future<void> _confirmDeleteDocument(ScanDocument doc) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa tài liệu?'),
        content: Text('Xóa vĩnh viễn "${doc.title}" cùng toàn bộ các trang?'),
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
    if (ok == true && mounted) {
      await context.read<LibraryProvider>().deleteDocument(doc.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/icon/leafscan_icon.png',
                width: 30,
                height: 30,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 10),
            const Text('LeafScan', style: TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      ),
      body: Stack(
        children: [
          Column(
            children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: (v) => context.read<LibraryProvider>().setSearchQuery(v),
              decoration: InputDecoration(
                hintText: 'Tìm kiếm tài liệu, thư mục...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: lib.searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _searchController.clear();
                          context.read<LibraryProvider>().setSearchQuery('');
                        },
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
              ),
            ),
          ),

          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('Tất cả'),
                    selected: lib.selectedFolderId == null,
                    onSelected: (_) => lib.selectFolder(null),
                  ),
                ),
                for (final folder in lib.folders)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onLongPress: () => _showFolderOptions(folder),
                      child: ChoiceChip(
                        label: Text('${folder.name} (${folder.documentCount})'),
                        selected: lib.selectedFolderId == folder.id,
                        onSelected: (_) => lib.selectFolder(folder.id),
                      ),
                    ),
                  ),
                ActionChip(
                  avatar: const Icon(
                    Icons.create_new_folder_outlined,
                    size: 18,
                    color: AppTheme.navy,
                  ),
                  label: const Text(
                    'Thư mục',
                    style: TextStyle(
                      color: AppTheme.navy,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  backgroundColor: Colors.white,
                  side: BorderSide(color: Colors.grey.shade300),
                  onPressed: _showCreateFolderDialog,
                ),
              ],
            ),
          ),

          const SizedBox(height: 6),

          Expanded(
            child: lib.isLoading
                ? const Center(child: CircularProgressIndicator())
                : lib.documents.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.folder_open_rounded,
                                size: 64,
                                color: Colors.grey.shade400,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                lib.searchQuery.isNotEmpty
                                    ? 'Không tìm thấy tài liệu phù hợp'
                                    : 'Chưa có tài liệu nào.\nNhấn nút máy ảnh để bắt đầu quét.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.grey.shade600),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: lib.refreshDocuments,
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                          itemCount: lib.documents.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (ctx, i) {
                            final doc = lib.documents[i];
                            return _DocumentCard(
                              doc: doc,
                              onTap: () => _openDocument(doc.id),
                              onRename: () => _renameDocument(doc),
                              onMove: () => _moveDocument(doc),
                              onExport: () => _quickExportPdf(doc),
                              onDelete: () => _confirmDeleteDocument(doc),
                            );
                          },
                        ),
                      ),
          ),
        ],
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
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton.small(
            heroTag: 'import_gallery',
            backgroundColor: Colors.white,
            foregroundColor: AppTheme.navy,
            tooltip: 'Nhập từ thư viện',
            onPressed: _importFromGallery,
            child: const Icon(Icons.photo_library_outlined),
          ),
          const SizedBox(height: 12),
          FloatingActionButton.extended(
            heroTag: 'scan_camera',
            onPressed: _openCamera,
            icon: const Icon(Icons.camera_alt_rounded),
            label: const Text(
              'Quét',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({
    required this.doc,
    required this.onTap,
    required this.onRename,
    required this.onMove,
    required this.onExport,
    required this.onDelete,
  });

  final ScanDocument doc;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback onMove;
  final VoidCallback onExport;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final coverFile = doc.coverPath != null ? File(doc.coverPath!) : null;
    final hasCover = coverFile != null && coverFile.existsSync();
    final dateText = DateFormat('dd/MM/yyyy HH:mm').format(doc.updatedAt);

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 60,
                  height: 80,
                  color: Colors.grey.shade200,
                  child: hasCover
                      ? Image.file(
                          coverFile,
                          key: ValueKey(
                            '${doc.id}_${doc.updatedAt.millisecondsSinceEpoch}',
                          ),
                          fit: BoxFit.cover,
                          cacheWidth: 180,
                          errorBuilder: (_, _, _) => Icon(
                            Icons.broken_image_outlined,
                            color: Colors.grey.shade500,
                          ),
                        )
                      : Icon(
                          Icons.description_outlined,
                          color: Colors.grey.shade500,
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      doc.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '$dateText  •  ${doc.pageCount} trang',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    if (doc.folderName != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.folder_outlined,
                            size: 14,
                            color: Colors.teal.shade700,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            doc.folderName!,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.teal.shade700,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (val) {
                  switch (val) {
                    case 'rename':
                      onRename();
                    case 'move':
                      onMove();
                    case 'export':
                      onExport();
                    case 'delete':
                      onDelete();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'rename', child: Text('Đổi tên')),
                  PopupMenuItem(value: 'move', child: Text('Di chuyển thư mục')),
                  PopupMenuItem(value: 'export', child: Text('Chia sẻ PDF')),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text('Xóa', style: TextStyle(color: Colors.red)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
