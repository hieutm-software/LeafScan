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

    return Theme(
      data: AppTheme.darkScanner(),
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: widget.existingDocId == null
              ? Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _titleController,
                        cursorColor: AppTheme.teal,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: const InputDecoration(
                          isDense: true,
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          hintText: 'Tên tài liệu...',
                          hintStyle: TextStyle(color: Colors.white54),
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.edit_outlined,
                      size: 16,
                      color: Colors.white54,
                    ),
                  ],
                )
              : Text('Bộ lọc (${_currentIndex + 1}/${drafts.length})'),
        actions: [
          if (drafts.length > 1)
            TextButton(
              onPressed: (_isRendering || session.isSaving)
                  ? null
                  : () {
                      session.applyFilterToAll(
                        current.filterType,
                        keepPreviewIndex: _currentIndex,
                      );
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
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.broken_image_outlined,
                          color: Colors.white54,
                          size: 48,
                        ),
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
              color: AppTheme.darkSurface,
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 44,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      itemCount: FilterType.values.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final f = FilterType.values[i];
                        final isSelected = current.filterType == f;
                        return _FilterOptionPill(
                          filter: f,
                          selected: isSelected,
                          onTap: () {
                            if (!_isRendering && !session.isSaving) {
                              _selectFilter(f);
                            }
                          },
                        );
                      },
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
    ),
    );
  }
}

class _FilterOptionPill extends StatelessWidget {
  const _FilterOptionPill({
    required this.filter,
    required this.selected,
    required this.onTap,
  });

  final FilterType filter;
  final bool selected;
  final VoidCallback onTap;

  IconData get _icon => switch (filter) {
        FilterType.original => Icons.image_outlined,
        FilterType.magicColor => Icons.auto_awesome_outlined,
        FilterType.document => Icons.article_outlined,
        FilterType.grayscale => Icons.contrast_outlined,
        FilterType.blackAndWhite => Icons.filter_b_and_w_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final bg = selected ? AppTheme.teal : AppTheme.darkChipBg;
    final fg = selected ? AppTheme.navy : Colors.white;
    final border = selected ? AppTheme.teal : AppTheme.darkChipBorder;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: border, width: 1.2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(selected ? Icons.check_rounded : _icon, size: 17, color: fg),
              const SizedBox(width: 6),
              Text(
                filter.label,
                style: TextStyle(
                  color: fg,
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
