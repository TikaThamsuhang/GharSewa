import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import 'gharsewa_button.dart';
import 'gharsewa_circle_back_button.dart';

/// Interactive circular profile photo cropper with pan, zoom, and final
/// circular preview before returning cropped PNG bytes.
class ProfilePhotoEditorScreen extends StatefulWidget {
  const ProfilePhotoEditorScreen({
    super.key,
    required this.imageBytes,
  });

  final Uint8List imageBytes;

  @override
  State<ProfilePhotoEditorScreen> createState() =>
      _ProfilePhotoEditorScreenState();
}

class _ProfilePhotoEditorScreenState extends State<ProfilePhotoEditorScreen> {
  final GlobalKey _cropBoundaryKey = GlobalKey();
  final TransformationController _transformCtrl = TransformationController();

  double _zoom = 1.0;
  bool _previewMode = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _transformCtrl.dispose();
    super.dispose();
  }

  void _setZoom(double targetZoom) {
    final clamped = targetZoom.clamp(1.0, 4.0);
    final current = _transformCtrl.value.clone();
    final currentScale = current.getMaxScaleOnAxis();
    if (currentScale > 0) {
      final ratio = clamped / currentScale;
      current.scaleByDouble(ratio, ratio, 1.0, 1.0);
      _transformCtrl.value = current;
    }
    setState(() => _zoom = clamped);
  }

  Future<Uint8List?> _captureCroppedPng() async {
    final boundary = _cropBoundaryKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
  }

  void _togglePreview() {
    setState(() {
      _previewMode = !_previewMode;
      _error = null;
    });
  }

  Future<void> _save() async {
    if (_previewMode) {
      setState(() => _previewMode = false);
      await WidgetsBinding.instance.endOfFrame;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final bytes = await _captureCroppedPng();
      if (!mounted) return;
      if (bytes == null || bytes.isEmpty) {
        setState(() {
          _busy = false;
          _error = 'Failed to crop image. Please adjust and retry.';
        });
        return;
      }
      Navigator.of(context).pop<Uint8List>(bytes);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Could not export cropped photo.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cropSize = math.min(MediaQuery.sizeOf(context).width - 48, 300.0);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leadingWidth: 56,
        leading: Center(
          child: GharSewaCircleBackButton(
            onPressed: () => Navigator.of(context).pop<Uint8List?>(null),
          ),
        ),
        title: const Text('Adjust Profile Photo'),
        actions: [
          TextButton(
            onPressed: _busy ? null : _togglePreview,
            child: Text(_previewMode ? 'Edit Crop' : 'Preview'),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _previewMode
                    ? 'Preview your circular profile photo before saving.'
                    : 'Drag to reposition and zoom to center your face inside the circle.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.lg),
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.errorSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: AppColors.error, fontSize: 13),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              Center(
                child: _previewMode
                    ? Container(
                        width: cropSize * 0.72,
                        height: cropSize * 0.72,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.hearth,
                          border: Border.all(color: AppColors.primary, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.hearth.withValues(alpha: 0.14),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: FittedBox(
                          fit: BoxFit.cover,
                          child: SizedBox(
                            width: cropSize,
                            height: cropSize,
                            child: Transform(
                              transform: _transformCtrl.value,
                              child: Image.memory(
                                widget.imageBytes,
                                fit: BoxFit.cover,
                                width: cropSize,
                                height: cropSize,
                              ),
                            ),
                          ),
                        ),
                      )
                    : Container(
                        width: cropSize,
                        height: cropSize,
                        decoration: BoxDecoration(
                          color: AppColors.hearth,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.borderSoft),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            RepaintBoundary(
                              key: _cropBoundaryKey,
                              child: ClipOval(
                                child: InteractiveViewer(
                                  transformationController: _transformCtrl,
                                  minScale: 1.0,
                                  maxScale: 4.0,
                                  boundaryMargin: const EdgeInsets.all(140),
                                  onInteractionEnd: (_) {
                                    setState(() {
                                      _zoom = _transformCtrl.value
                                          .getMaxScaleOnAxis()
                                          .clamp(1.0, 4.0);
                                    });
                                  },
                                  child: Image.memory(
                                    widget.imageBytes,
                                    fit: BoxFit.cover,
                                    width: cropSize,
                                    height: cropSize,
                                    errorBuilder: (_, _, _) => const Center(
                                      child: Text(
                                        'Unsupported or corrupted image file',
                                        style: TextStyle(color: Colors.white),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            IgnorePointer(
                              child: CustomPaint(
                                painter: _CircularCropMaskPainter(),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (!_previewMode) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.borderSoft),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Zoom',
                            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                  fontFamily: AppFontFamily.display,
                                  color: AppColors.hearth,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          Text(
                            '${_zoom.toStringAsFixed(1)}x',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Zoom out',
                            icon: const Icon(Icons.zoom_out_rounded),
                            onPressed: _zoom > 1.0 ? () => _setZoom(_zoom - 0.25) : null,
                          ),
                          Expanded(
                            child: Slider(
                              value: _zoom,
                              min: 1.0,
                              max: 4.0,
                              activeColor: AppColors.primary,
                              onChanged: _setZoom,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Zoom in',
                            icon: const Icon(Icons.zoom_in_rounded),
                            onPressed: _zoom < 4.0 ? () => _setZoom(_zoom + 0.25) : null,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              Row(
                children: [
                  Expanded(
                    child: GharSewaButton(
                      label: 'Cancel',
                      variant: GharSewaButtonVariant.outlined,
                      onPressed: _busy
                          ? null
                          : () => Navigator.of(context).pop<Uint8List?>(null),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GharSewaButton(
                      label: 'Save',
                      isLoading: _busy,
                      onPressed: _save,
                    ),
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

class _CircularCropMaskPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;

    final scrimPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addOval(Rect.fromCircle(center: center, radius: radius))
      ..fillType = PathFillType.evenOdd;

    canvas.drawPath(
      scrimPath,
      Paint()..color = AppColors.hearth.withValues(alpha: 0.55),
    );

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
