import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/scan_models.dart';
import '../providers/scan_session_provider.dart';
import '../scanner/scanner_isolate.dart';
import '../theme/app_theme.dart';
import '../widgets/crop_overlay.dart';
import 'filter_screen.dart';

class CropScreen extends StatefulWidget {
  const CropScreen.session({
    super.key,
    this.existingDocId,
    this.targetFolderId,
  }) : editPage = null;

  const CropScreen.editPage({
    super.key,
    required ScanPage page,
  })  : editPage = page,
        existingDocId = null,
        targetFolderId = null;

  final String? existingDocId;
  final String? targetFolderId;
  final ScanPage? editPage;

  @override
  State<CropScreen> createState() => _CropScreenState();
}

class _CropScreenState extends State<CropScreen> {
  int _currentIndex = 0;
  Size? _imageSize;
  String? _loadedPath;
  bool _isBusy = false;

  late QuadCorners _editCorners;
  late int _editRotation;

  bool get _isEditMode => widget.editPage != null;

  @override
  void initState() {
    super.initState();
    if (_isEditMode) {
      _editCorners = widget.editPage!.corners;
      _editRotation = widget.editPage!.rotationDeg;
      _loadImageSize(widget.editPage!.rawPath);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final drafts = context.read<ScanSessionProvider>().drafts;
        if (drafts.isNotEmpty) {
          _loadImageSize(drafts.first.sourcePath);
        }
      });
    }
  }

  Future<void> _loadImageSize(String path) async {
    if (_loadedPath == path && _imageSize != null) return;
    _loadedPath = path;
    if (mounted && _imageSize != null) {
      setState(() => _imageSize = null);
    }
    try {
      final bytes = await File(path).readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final img = frame.image;
      if (mounted && _loadedPath == path) {
        setState(() {
          _imageSize = Size(img.width.toDouble(), img.height.toDouble());
        });
      }
      img.dispose();
      codec.dispose();
    } catch (e) {
      if (mounted && _loadedPath == path) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể đọc kích thước ảnh: $e')),
        );
      }
    }
  }

  Rect _computeContainedRect(Size containerSize, Size imgSize, int rotationDeg) {
    final rotated = (rotationDeg % 180) != 0;
    final iw = rotated ? imgSize.height : imgSize.width;
    final ih = rotated ? imgSize.width : imgSize.height;

    final scale = (containerSize.width / iw).clamp(0.0, double.infinity);
    final scaleH = (containerSize.height / ih).clamp(0.0, double.infinity);
    final fitScale = scale < scaleH ? scale : scaleH;

    final w = iw * fitScale;
    final h = ih * fitScale;
    final left = (containerSize.width - w) / 2;
    final top = (containerSize.height - h) / 2;
    return Rect.fromLTWH(left, top, w, h);
  }

  Future<void> _autoDetect(String path, int rotationDeg) async {
    setState(() => _isBusy = true);
    try {
      final detected = await ScannerIsolate.detectCorners(
        path,
        rotationDeg: rotationDeg,
      );
      if (!mounted) return;
      if (_isEditMode) {
        setState(() => _editCorners = detected);
      } else {
        context.read<ScanSessionProvider>().updateCorners(_currentIndex, detected);
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _proceed() async {
    if (_isEditMode) {
      Navigator.pop(
        context,
        widget.editPage!.copyWith(
          corners: _editCorners,
          rotationDeg: _editRotation,
        ),
      );
      return;
    }

    final savedDocId = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => FilterScreen(
          existingDocId: widget.existingDocId,
          targetFolderId: widget.targetFolderId,
        ),
      ),
    );
    if (savedDocId != null && mounted) {
      Navigator.pop(context, savedDocId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = _isEditMode ? null : context.watch<ScanSessionProvider>();
    final drafts = session?.drafts ?? const [];

    if (!_isEditMode && drafts.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(title: const Text('Cắt viền')),
        body: const Center(
          child: Text('Không có ảnh nào', style: TextStyle(color: Colors.white)),
        ),
      );
    }

    if (!_isEditMode && _currentIndex >= drafts.length) {
      _currentIndex = drafts.length - 1;
    }

    final currentPath =
        _isEditMode ? widget.editPage!.rawPath : drafts[_currentIndex].sourcePath;
    final currentCorners =
        _isEditMode ? _editCorners : drafts[_currentIndex].corners;
    final currentRotation =
        _isEditMode ? _editRotation : drafts[_currentIndex].rotationDeg;
    final isDetecting =
        _isBusy || (!_isEditMode && drafts[_currentIndex].isDetecting);

    if (_loadedPath != currentPath) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadImageSize(currentPath);
      });
    }

    return Theme(
      data: AppTheme.darkScanner(),
      child: Scaffold(
        backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          _isEditMode
              ? 'Cắt lại trang'
              : 'Cắt viền (${_currentIndex + 1}/${drafts.length})',
        ),
        actions: [
          if (!_isEditMode && drafts.length > 1)
            IconButton(
              tooltip: 'Xóa trang này',
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Xóa trang này?'),
                    content: Text(
                      'Xóa trang ${_currentIndex + 1} khỏi phiên chụp hiện tại?',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Hủy'),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.red,
                        ),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Xóa'),
                      ),
                    ],
                  ),
                );
                if (ok == true && mounted) {
                  session!.removeDraft(_currentIndex);
                  if (_currentIndex > 0) {
                    setState(() => _currentIndex--);
                  }
                }
              },
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final containerSize = constraints.biggest;
                  final imgRect = _imageSize != null
                      ? _computeContainedRect(
                          containerSize,
                          _imageSize!,
                          currentRotation,
                        )
                      : Rect.fromLTWH(
                          0,
                          0,
                          containerSize.width,
                          containerSize.height,
                        );

                  return Stack(
                    children: [
                      Positioned.fromRect(
                        rect: imgRect,
                        child: RotatedBox(
                          quarterTurns: (currentRotation ~/ 90) % 4,
                          child: Image.file(
                            File(currentPath),
                            fit: BoxFit.fill,
                            errorBuilder: (_, _, _) => const Center(
                              child: Icon(
                                Icons.broken_image_outlined,
                                color: Colors.white54,
                                size: 48,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (_imageSize != null)
                        CropOverlay(
                          corners: currentCorners,
                          imageRect: imgRect,
                          onChanged: (updated) {
                            if (_isEditMode) {
                              setState(() => _editCorners = updated);
                            } else {
                              session!.updateCorners(_currentIndex, updated);
                            }
                          },
                        ),
                      if (isDetecting)
                        const Center(
                          child: CircularProgressIndicator(color: AppTheme.teal),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),

          if (!_isEditMode && drafts.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left, color: Colors.white),
                    onPressed: _currentIndex > 0
                        ? () => setState(() => _currentIndex--)
                        : null,
                  ),
                  Text(
                    'Trang ${_currentIndex + 1} / ${drafts.length}',
                    style: const TextStyle(color: Colors.white70),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right, color: Colors.white),
                    onPressed: _currentIndex < drafts.length - 1
                        ? () => setState(() => _currentIndex++)
                        : null,
                  ),
                ],
              ),
            ),

          SafeArea(
            top: false,
            child: Container(
              color: AppTheme.darkSurface,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _ToolButton(
                    icon: Icons.auto_fix_high_rounded,
                    label: 'Tự động',
                    onTap: () => _autoDetect(currentPath, currentRotation),
                  ),
                  _ToolButton(
                    icon: Icons.crop_free_rounded,
                    label: 'Toàn ảnh',
                    onTap: () {
                      if (_isEditMode) {
                        setState(() => _editCorners = QuadCorners.fullImage);
                      } else {
                        session!.updateCorners(
                          _currentIndex,
                          QuadCorners.fullImage,
                        );
                      }
                    },
                  ),
                  _ToolButton(
                    icon: Icons.rotate_right_rounded,
                    label: 'Xoay 90°',
                    onTap: () {
                      if (_isEditMode) {
                        setState(() {
                          _editRotation = (_editRotation + 90) % 360;
                          _editCorners = _editCorners.rotate90Clockwise();
                        });
                      } else {
                        session!.rotateDraft(_currentIndex);
                      }
                    },
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.teal,
                      foregroundColor: AppTheme.navy,
                    ),
                    onPressed: _proceed,
                    icon: const Icon(Icons.check_rounded),
                    label: Text(_isEditMode ? 'Lưu' : 'Tiếp'),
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

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 22),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
