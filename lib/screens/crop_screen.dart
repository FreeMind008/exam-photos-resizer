import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import '../data/app_strings.dart';

/// Pure-Dart crop helper (runs safely in a background isolate with zero GPU readback).
/// Guarantees zero Impeller/Vulkan framebuffer corruption on Android devices.
Uint8List cropImageBytes({
  required Uint8List sourceBytes,
  required int x,
  required int y,
  required int width,
  required int height,
  int maxOutputSide = 1800,
}) {
  final decoded = img.decodeImage(sourceBytes);
  if (decoded == null) {
    throw const FormatException('Could not decode image for cropping.');
  }
  final oriented = img.bakeOrientation(decoded);

  final safeX = x.clamp(0, oriented.width - 1);
  final safeY = y.clamp(0, oriented.height - 1);
  final safeW = width.clamp(1, oriented.width - safeX);
  final safeH = height.clamp(1, oriented.height - safeY);

  var cropped = img.copyCrop(
    oriented,
    x: safeX,
    y: safeY,
    width: safeW,
    height: safeH,
  );

  // Flatten alpha onto pure white for clean exam uploads.
  if (cropped.hasAlpha) {
    final bg = img.Image(width: cropped.width, height: cropped.height);
    img.fill(bg, color: img.ColorRgb8(255, 255, 255));
    cropped = img.compositeImage(bg, cropped);
  }

  final longSide = math.max(cropped.width, cropped.height);
  if (maxOutputSide > 0 && longSide > maxOutputSide) {
    final scale = maxOutputSide / longSide;
    cropped = img.copyResize(
      cropped,
      width: math.max(16, (cropped.width * scale).round()),
      height: math.max(16, (cropped.height * scale).round()),
      interpolation: img.Interpolation.average,
    );
  }

  return Uint8List.fromList(img.encodePng(cropped));
}

Map<String, Object> _prepareImageWorker(Uint8List rawBytes) {
  final decoded = img.decodeImage(rawBytes);
  if (decoded == null) {
    throw const FormatException('Could not decode image.');
  }
  final oriented = img.bakeOrientation(decoded);
  // Normalize large photos once (max 2000px) so pan/zoom & cropping stay fast and exact.
  final longSide = math.max(oriented.width, oriented.height);
  final prepared = longSide > 2000
      ? img.copyResize(
          oriented,
          width: oriented.width >= oriented.height
              ? 2000
              : (oriented.width * 2000 / oriented.height).round(),
          height: oriented.height > oriented.width
              ? 2000
              : (oriented.height * 2000 / oriented.width).round(),
          interpolation: img.Interpolation.average,
        )
      : oriented;

  final bytes = Uint8List.fromList(img.encodePng(prepared));
  return {
    'bytes': bytes,
    'width': prepared.width,
    'height': prepared.height,
  };
}

Uint8List _cropWorker(Map<String, Object> args) {
  return cropImageBytes(
    sourceBytes: args['bytes'] as Uint8List,
    x: args['x'] as int,
    y: args['y'] as int,
    width: args['w'] as int,
    height: args['h'] as int,
    maxOutputSide: 1800,
  );
}

/// Interactive pan/zoom crop screen locked to the preset's exact aspect ratio.
/// Uses 100% pure-Dart CPU cropping (never ui.Picture.toImage) to avoid GPU artifacts.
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
  Uint8List? _orientedBytes;
  int _imgWidth = 0;
  int _imgHeight = 0;
  Size _cropBoxSize = Size.zero;
  Size _baseImageDisplaySize = Size.zero;
  bool _saving = false;
  bool _initialCentered = false;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  Future<void> _loadImage() async {
    try {
      final result = await compute(_prepareImageWorker, widget.imageBytes);
      if (!mounted) return;
      setState(() {
        _orientedBytes = result['bytes'] as Uint8List;
        _imgWidth = result['width'] as int;
        _imgHeight = result['height'] as int;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open image: $e')),
      );
      Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    _txController.dispose();
    super.dispose();
  }

  void _centerInitialImage(Size box, Size disp) {
    final dx = (box.width - disp.width) / 2.0;
    final dy = (box.height - disp.height) / 2.0;
    _txController.value = Matrix4.translationValues(dx, dy, 0);
  }

  Future<void> _applyCrop() async {
    final bytes = _orientedBytes;
    if (bytes == null ||
        _imgWidth == 0 ||
        _imgHeight == 0 ||
        _cropBoxSize == Size.zero ||
        _baseImageDisplaySize == Size.zero) {
      return;
    }
    setState(() => _saving = true);

    try {
      // Map the crop box (0,0 -> cropBoxSize) back through InteractiveViewer's matrix
      // into the unscaled child widget coordinate space.
      final inv = Matrix4.inverted(_txController.value);
      final topLeftInChild = MatrixUtils.transformPoint(inv, Offset.zero);
      final bottomRightInChild = MatrixUtils.transformPoint(
        inv,
        Offset(_cropBoxSize.width, _cropBoxSize.height),
      );

      final scaleX = _imgWidth / _baseImageDisplaySize.width;
      final scaleY = _imgHeight / _baseImageDisplaySize.height;

      var srcLeft = (topLeftInChild.dx * scaleX).clamp(0.0, _imgWidth.toDouble());
      var srcTop = (topLeftInChild.dy * scaleY).clamp(0.0, _imgHeight.toDouble());
      var srcRight =
          (bottomRightInChild.dx * scaleX).clamp(0.0, _imgWidth.toDouble());
      var srcBottom =
          (bottomRightInChild.dy * scaleY).clamp(0.0, _imgHeight.toDouble());

      if (srcRight - srcLeft < 4) {
        srcLeft = 0;
        srcRight = _imgWidth.toDouble();
      }
      if (srcBottom - srcTop < 4) {
        srcTop = 0;
        srcBottom = _imgHeight.toDouble();
      }

      final croppedBytes = await compute(_cropWorker, <String, Object>{
        'bytes': bytes,
        'x': srcLeft.round(),
        'y': srcTop.round(),
        'w': (srcRight - srcLeft).round(),
        'h': (srcBottom - srcTop).round(),
      });

      if (mounted) {
        Navigator.pop(context, croppedBytes);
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
    final bytes = _orientedBytes;

    return Scaffold(
      backgroundColor: const Color(0xFF101817),
      appBar: AppBar(
        backgroundColor: const Color(0xFF101817),
        foregroundColor: Colors.white,
        title: Text(s.cropTitle),
        actions: [
          TextButton(
            onPressed: () {
              if (_cropBoxSize != Size.zero && _baseImageDisplaySize != Size.zero) {
                _centerInitialImage(_cropBoxSize, _baseImageDisplaySize);
              }
            },
            child: Text(s.reset, style: const TextStyle(color: Colors.tealAccent)),
          ),
        ],
      ),
      body: bytes == null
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
                      final imgRatio = _imgWidth / _imgHeight;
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

                      if (!_initialCentered) {
                        _initialCentered = true;
                        _centerInitialImage(_cropBoxSize, _baseImageDisplaySize);
                      }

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
                                    child: Image.memory(
                                      bytes,
                                      fit: BoxFit.fill,
                                      gaplessPlayback: true,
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
