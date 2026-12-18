import 'dart:io';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../providers/scan_session_provider.dart';
import '../theme/app_theme.dart';
import 'crop_screen.dart';

class CameraScreen extends StatefulWidget {
  const CameraScreen({
    super.key,
    this.existingDocId,
    this.targetFolderId,
  });

  final String? existingDocId;
  final String? targetFolderId;

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  Future<void>? _disposeFuture;
  int _lifecycleEpoch = 0;
  bool _isInitializing = true;
  bool _initInProgress = false;
  bool _isCapturing = false;
  bool _batchMode = false;
  bool _permissionPermanentlyDenied = false;
  FlashMode _flashMode = FlashMode.off;
  String? _errorMessage;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  @override
  void dispose() {
    _lifecycleEpoch++;
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _lifecycleEpoch++;
      final controller = _controller;
      _controller = null;
      if (controller != null) {
        _disposeFuture = controller.dispose();
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_controller == null && !_initInProgress) {
        _initCamera();
      }
    }
  }

  Future<void> _initCamera() async {
    if (_initInProgress) return;
    _initInProgress = true;
    final epoch = ++_lifecycleEpoch;
    if (mounted) {
      setState(() {
        _isInitializing = true;
        _errorMessage = null;
        _permissionPermanentlyDenied = false;
      });
    }
    try {
      if (_disposeFuture != null) {
        await _disposeFuture;
        _disposeFuture = null;
      }
      if (!mounted || epoch != _lifecycleEpoch) return;

      final status = await Permission.camera.request();
      if (!mounted || epoch != _lifecycleEpoch) return;
      if (!status.isGranted) {
        setState(() {
          _permissionPermanentlyDenied = status.isPermanentlyDenied;
          _errorMessage = status.isPermanentlyDenied
              ? 'Quyền Camera đang bị tắt trong Cài đặt. Vui lòng cấp quyền để quét tài liệu.'
              : 'Cần cấp quyền Camera để quét tài liệu.';
          _isInitializing = false;
        });
        return;
      }

      final cameras = await availableCameras();
      if (!mounted || epoch != _lifecycleEpoch) return;
      if (cameras.isEmpty) {
        setState(() {
          _errorMessage = 'Không tìm thấy camera trên thiết bị.';
          _isInitializing = false;
        });
        return;
      }

      final backCamera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      final ctrl = CameraController(
        backCamera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await ctrl.initialize();
      if (!mounted || epoch != _lifecycleEpoch) {
        await ctrl.dispose();
        return;
      }
      try {
        await ctrl.setFlashMode(_flashMode);
      } catch (_) {}

      if (!mounted || epoch != _lifecycleEpoch) {
        await ctrl.dispose();
        return;
      }
      setState(() {
        _controller = ctrl;
        _isInitializing = false;
      });
    } catch (e) {
      if (mounted && epoch == _lifecycleEpoch) {
        setState(() {
          _errorMessage = 'Lỗi khởi tạo camera: $e';
          _isInitializing = false;
        });
      }
    } finally {
      _initInProgress = false;
    }
  }

  Future<void> _handleClose() async {
    final draftCount = context.read<ScanSessionProvider>().drafts.length;
    if (draftCount == 0) {
      Navigator.pop(context);
      return;
    }
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hủy phiên chụp?'),
        content: Text('Bạn đang có $draftCount trang chưa lưu. Hủy bỏ toàn bộ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Tiếp tục'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hủy bỏ'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _toggleFlash() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    final next = switch (_flashMode) {
      FlashMode.off => FlashMode.auto,
      FlashMode.auto => FlashMode.torch,
      _ => FlashMode.off,
    };
    try {
      await ctrl.setFlashMode(next);
      setState(() => _flashMode = next);
    } catch (_) {}
  }

  Future<void> _capture() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized || _isCapturing) return;

    setState(() => _isCapturing = true);
    try {
      final xFile = await ctrl.takePicture();
      if (!mounted) return;
      final session = context.read<ScanSessionProvider>();
      await session.addImage(xFile.path);
      if (!mounted) return;

      if (!_batchMode) {
        await _proceedToCrop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi chụp ảnh: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isCapturing = false);
    }
  }

  Future<void> _pickGallery() async {
    try {
      final images = await _picker.pickMultiImage();
      if (images.isEmpty || !mounted) return;
      final session = context.read<ScanSessionProvider>();
      for (final img in images) {
        await session.addImage(img.path);
      }
      if (!mounted) return;
      await _proceedToCrop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể mở thư viện ảnh: $e')),
        );
      }
    }
  }

  Future<void> _proceedToCrop() async {
    final savedDocId = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => CropScreen.session(
          existingDocId: widget.existingDocId,
          targetFolderId: widget.targetFolderId,
        ),
      ),
    );
    if (savedDocId != null && mounted) {
      Navigator.pop(context, savedDocId);
    }
  }

  IconData get _flashIcon => switch (_flashMode) {
        FlashMode.off => Icons.flash_off_rounded,
        FlashMode.auto => Icons.flash_auto_rounded,
        _ => Icons.flashlight_on_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final session = context.watch<ScanSessionProvider>();
    final draftCount = session.drafts.length;

    return PopScope(
      canPop: draftCount == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleClose();
        }
      },
      child: Theme(
        data: AppTheme.darkScanner(),
        child: Scaffold(
        backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: _handleClose,
                  ),
                  const Spacer(),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Đơn')),
                      ButtonSegment(value: true, label: Text('Hàng loạt')),
                    ],
                    selected: {_batchMode},
                    onSelectionChanged: (s) =>
                        setState(() => _batchMode = s.first),
                    style: ButtonStyle(
                      foregroundColor: WidgetStateProperty.resolveWith(
                        (s) => s.contains(WidgetState.selected)
                            ? AppTheme.navy
                            : Colors.white,
                      ),
                      backgroundColor: WidgetStateProperty.resolveWith(
                        (s) => s.contains(WidgetState.selected)
                            ? AppTheme.teal
                            : AppTheme.darkChipBg,
                      ),
                      side: WidgetStateProperty.all(
                        const BorderSide(color: AppTheme.darkChipBorder),
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: Icon(_flashIcon, color: Colors.white),
                    onPressed: _toggleFlash,
                  ),
                ],
              ),
            ),

            Expanded(
              child: Center(
                child: _isInitializing
                    ? const CircularProgressIndicator(color: AppTheme.teal)
                    : _errorMessage != null
                        ? Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _errorMessage!,
                                  style: const TextStyle(color: Colors.white),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 16),
                                FilledButton(
                                  onPressed: _permissionPermanentlyDenied
                                      ? openAppSettings
                                      : _initCamera,
                                  child: Text(
                                    _permissionPermanentlyDenied
                                        ? 'Mở Cài đặt'
                                        : 'Thử lại',
                                  ),
                                ),
                              ],
                            ),
                          )
                        : _controller != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: CameraPreview(_controller!),
                              )
                            : const SizedBox.shrink(),
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: _pickGallery,
                    icon: const Icon(
                      Icons.photo_library_outlined,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                  GestureDetector(
                    onTap: _isCapturing ? null : _capture,
                    child: Container(
                      width: 74,
                      height: 74,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 4),
                      ),
                      padding: const EdgeInsets.all(5),
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _isCapturing ? Colors.grey : AppTheme.teal,
                        ),
                      ),
                    ),
                  ),
                  if (draftCount > 0)
                    GestureDetector(
                      onTap: _proceedToCrop,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(
                              File(session.drafts.last.sourcePath),
                              width: 48,
                              height: 58,
                              fit: BoxFit.cover,
                              cacheWidth: 120,
                            ),
                          ),
                          Positioned(
                            right: -6,
                            top: -6,
                            child: CircleAvatar(
                              radius: 12,
                              backgroundColor: AppTheme.teal,
                              child: Text(
                                '$draftCount',
                                style: const TextStyle(
                                  color: AppTheme.navy,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    const SizedBox(width: 48),
                ],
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
