import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/scan_models.dart';
import '../providers/scan_session_provider.dart';
import '../theme/app_theme.dart';

class FilterScreen extends StatefulWidget {
  const FilterScreen({
    super.key,
    this.existingDocId,
    this.targetFolderId,
  });

  final String? existingDocId;
  final String? targetFolderId;

  @override
  State<FilterScreen> createState() => _FilterScreenState();
}

class _FilterScreenState extends State<FilterScreen> {
  int _currentIndex = 0;
  bool _isRendering = false;
  late final TextEditingController _titleController;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(
      text: 'Scan ${DateFormat('dd-MM-yyyy HH:mm').format(DateTime.now())}',
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _renderCurrent();
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _renderCurrent() async {
    final session = context.read<ScanSessionProvider>();
    if (session.drafts.isEmpty) return;
    setState(() => _isRendering = true);
    try {
      await session.renderDraftPreview(_currentIndex);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi xử lý ảnh: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isRendering = false);
    }
  }

  Future<void> _selectFilter(FilterType filter) async {
    context.read<ScanSessionProvider>().updateFilter(_currentIndex, filter);
    await _renderCurrent();
  }

  Future<void> _saveAll() async {
    final session = context.read<ScanSessionProvider>();
    try {
      final docId = await session.commitSession(
        existingDocId: widget.existingDocId,
        title: _titleController.text.trim(),
        folderId: widget.targetFolderId,
      );
      if (mounted) {
        Navigator.pop(context, docId);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi lưu tài liệu: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<ScanSessionProvider>();
    final drafts = session.drafts;

    if (drafts.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(title: const Text('Bộ lọc')),
        body: const SizedBox.shrink(),
      );
    }

    final current = drafts[_currentIndex];

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: widget.existingDocId == null
            ? TextField(
                controller: _titleController,
                style: const TextStyle(color: Colors.white, fontSize: 16),
                decoration: const InputDecoration(
                  isDense: true,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  hintText: 'Tên tài liệu...',
                  hintStyle: TextStyle(color: Colors.white54),
                ),
              )
            : Text('Bộ lọc (${_currentIndex + 1}/${drafts.length})'),
        actions: [
          if (drafts.length > 1)
            TextButton(
              onPressed: () {
                session.applyFilterToAll(current.filterType);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Đã áp dụng "${current.filterType.label}" cho tất cả ${drafts.length} trang',
                    ),
                  ),
                );
              },
              child: const Text(
                'Áp dụng tất cả',
                style: TextStyle(color: AppTheme.teal),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (current.previewPath != null &&
                    File(current.previewPath!).existsSync())
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: InteractiveViewer(
                      child: Image.file(
                        File(current.previewPath!),
                        key: ValueKey(current.previewPath),
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                if (_isRendering || session.isSaving)
                  Container(
                    color: Colors.black54,
                    child: const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: AppTheme.teal),
                          SizedBox(height: 12),
                          Text(
                            'Đang xử lý OpenCV...',
                            style: TextStyle(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),

          if (drafts.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left, color: Colors.white),
                    onPressed: _currentIndex > 0 && !_isRendering
                        ? () {
                            setState(() => _currentIndex--);
                            _renderCurrent();
                          }
                        : null,
                  ),
                  Text(
                    'Trang ${_currentIndex + 1} / ${drafts.length}',
                    style: const TextStyle(color: Colors.white70),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right, color: Colors.white),
                    onPressed: _currentIndex < drafts.length - 1 && !_isRendering
                        ? () {
                            setState(() => _currentIndex++);
                            _renderCurrent();
                          }
                        : null,
                  ),
                ],
              ),
            ),

          SafeArea(
            top: false,
            child: Container(
              color: const Color(0xFF14181F),
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final f in FilterType.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(f.label),
                              selected: current.filterType == f,
                              selectedColor: AppTheme.teal,
                              labelStyle: TextStyle(
                                color: current.filterType == f
                                    ? AppTheme.navy
                                    : Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                              backgroundColor: Colors.white12,
                              onSelected: _isRendering
                                  ? null
                                  : (_) => _selectFilter(f),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.teal,
                        foregroundColor: AppTheme.navy,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed:
                          (_isRendering || session.isSaving) ? null : _saveAll,
                      icon: const Icon(Icons.save_rounded),
                      label: Text(
                        'Lưu tài liệu (${drafts.length} trang)',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
