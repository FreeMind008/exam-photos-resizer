import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../data/app_strings.dart';

/// Interactive pan/zoom crop screen locked to the preset's exact aspect ratio.
/// Crops directly from the full-resolution source image (no blurry screenshot capture).
class CropScreen extends StatefulWidget {
  const CropScreen({
    super.key,
    required this.imageBytes,
    required this.aspectRatio,
    required this.strings,
  });

  final Uint8List imageBytes;
  final double aspectRatio;
  final AppStrings strings;

  @override
  State<CropScreen> createState() => _CropScreenState();
}

class _CropScreenState extends State<CropScreen> {
  final TransformationController _txController = TransformationController();
  ui.Image? _decodedImage;
  Size _cropBoxSize = Size.zero;
  Size _baseImageDisplaySize = Size.zero;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  Future<void> _loadImage() async {
    final codec = await ui.instantiateImageCodec(widget.imageBytes);
    final frame = await codec.getNextFrame();
    if (!mounted) {
      frame.image.dispose();
      return;
    }
    setState(() {
      _decodedImage = frame.image;
    });
  }

  @override
  void dispose() {
    _txController.dispose();
    _decodedImage?.dispose();
    super.dispose();
  }

  Future<void> _applyCrop() async {
    final img = _decodedImage;
    if (img == null || _cropBoxSize == Size.zero || _baseImageDisplaySize == Size.zero) {
      return;
    }
    setState(() => _saving = true);

    try {
      // Map the crop box (0,0 -> cropBoxSize) back through InteractiveViewer's matrix
      // into the unscaled child widget coordinate space.
      final matrix = _txController.value;
      final inv = Matrix4.inverted(matrix);

      final topLeftInChild =
          MatrixUtils.transformPoint(inv, Offset.zero);
      final bottomRightInChild = MatrixUtils.transformPoint(
        inv,
        Offset(_cropBoxSize.width, _cropBoxSize.height),
      );

      final scaleX = img.width / _baseImageDisplaySize.width;
      final scaleY = img.height / _baseImageDisplaySize.height;

      var srcLeft = (topLeftInChild.dx * scaleX).clamp(0.0, img.width.toDouble());
      var srcTop = (topLeftInChild.dy * scaleY).clamp(0.0, img.height.toDouble());
      var srcRight =
          (bottomRightInChild.dx * scaleX).clamp(0.0, img.width.toDouble());
      var srcBottom =
          (bottomRightInChild.dy * scaleY).clamp(0.0, img.height.toDouble());

      if (srcRight - srcLeft < 2) {
        srcLeft = 0;
        srcRight = img.width.toDouble();
      }
      if (srcBottom - srcTop < 2) {
        srcTop = 0;
        srcBottom = img.height.toDouble();
      }

      final cropW = (srcRight - srcLeft).round().clamp(1, img.width);
      final cropH = (srcBottom - srcTop).round().clamp(1, img.height);

      // Cap intermediate PNG size at 1800px long side for fast mobile processing.
      final maxSide = math.max(cropW, cropH);
      final downscale = maxSide > 1800 ? 1800.0 / maxSide : 1.0;
      final outW = math.max(16, (cropW * downscale).round());
      final outH = math.max(16, (cropH * downscale).round());

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(
        recorder,
        Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble()),
      );
      canvas.drawRect(
        Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble()),
        Paint()..color = Colors.white,
      );
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(srcLeft, srcTop, cropW.toDouble(), cropH.toDouble()),
        Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble()),
        Paint()..filterQuality = FilterQuality.high,
      );

      final picture = recorder.endRecording();
      final croppedImg = await picture.toImage(outW, outH);
      final data =
          await croppedImg.toByteData(format: ui.ImageByteFormat.png);
      croppedImg.dispose();
      picture.dispose();

      if (data != null && mounted) {
        Navigator.pop(context, data.buffer.asUint8List());
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Crop failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final img = _decodedImage;

    return Scaffold(
      backgroundColor: const Color(0xFF101817),
      appBar: AppBar(
        backgroundColor: const Color(0xFF101817),
        foregroundColor: Colors.white,
        title: Text(s.cropTitle),
        actions: [
          TextButton(
            onPressed: () => _txController.value = Matrix4.identity(),
            child: Text(s.reset, style: const TextStyle(color: Colors.tealAccent)),
          ),
        ],
      ),
      body: img == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Text(
                    s.cropInstruction,
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final maxW = constraints.maxWidth - 40;
                      final maxH = constraints.maxHeight - 40;
                      double boxW = maxW;
                      double boxH = boxW / widget.aspectRatio;
                      if (boxH > maxH) {
                        boxH = maxH;
                        boxW = boxH * widget.aspectRatio;
                      }
                      _cropBoxSize = Size(boxW, boxH);

                      // Cover-size the image inside the crop box at scale = 1.0.
                      final imgRatio = img.width / img.height;
                      double dispW;
                      double dispH;
                      if (imgRatio > widget.aspectRatio) {
                        dispH = boxH;
                        dispW = dispH * imgRatio;
                      } else {
                        dispW = boxW;
                        dispH = dispW / imgRatio;
                      }
                      _baseImageDisplaySize = Size(dispW, dispH);

                      return Center(
                        child: Container(
                          width: boxW,
                          height: boxH,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: Colors.tealAccent,
                              width: 2.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.6),
                                blurRadius: 24,
                              ),
                            ],
                          ),
                          child: ClipRect(
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                InteractiveViewer(
                                  transformationController: _txController,
                                  constrained: false,
                                  minScale: 1.0,
                                  maxScale: 5.0,
                                  boundaryMargin: EdgeInsets.zero,
                                  child: SizedBox(
                                    width: dispW,
                                    height: dispH,
                                    child: RawImage(
                                      image: img,
                                      fit: BoxFit.fill,
                                    ),
                                  ),
                                ),
                                IgnorePointer(
                                  child: CustomPaint(
                                    painter: _RuleOfThirdsPainter(),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton.icon(
                        onPressed: _saving ? null : _applyCrop,
                        icon: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.crop),
                        label: Text(s.applyCrop),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _RuleOfThirdsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(size.width / 3, 0),
      Offset(size.width / 3, size.height),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * 2 / 3, 0),
      Offset(size.width * 2 / 3, size.height),
      paint,
    );
    canvas.drawLine(
      Offset(0, size.height / 3),
      Offset(size.width, size.height / 3),
      paint,
    );
    canvas.drawLine(
      Offset(0, size.height * 2 / 3),
      Offset(size.width, size.height * 2 / 3),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
