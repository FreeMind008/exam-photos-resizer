import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:photofit/models/exam_preset.dart';
import 'package:photofit/screens/crop_screen.dart';
import 'package:photofit/services/background_corrector.dart';
import 'package:photofit/services/dpi_metadata.dart';
import 'package:photofit/services/image_processor.dart';
import 'package:photofit/services/stamp_renderer.dart';

Uint8List _makeTestPhoto({int width = 800, int height = 1000}) {
  final photo = img.Image(width: width, height: height);
  final rng = math.Random(42);
  for (final p in photo) {
    // Rich textured gradient + noise so JPEG compression has realistic bytes.
    final r = ((p.x * 255) ~/ width + rng.nextInt(40)).clamp(0, 255);
    final g = ((p.y * 255) ~/ height + rng.nextInt(40)).clamp(0, 255);
    final b = (120 + rng.nextInt(80)).clamp(0, 255);
    p.setRgb(r, g, b);
  }
  return Uint8List.fromList(img.encodeJpg(photo, quality: 92));
}

void main() {
  group('dimensionToPixels', () {
    test('converts px, cm, mm, and inch accurately', () {
      expect(dimensionToPixels(150, DimensionUnit.px, 100), 150);
      expect(dimensionToPixels(3.5, DimensionUnit.cm, 300), 413);
      expect(dimensionToPixels(4.5, DimensionUnit.cm, 300), 531);
      expect(dimensionToPixels(35, DimensionUnit.mm, 300), 413);
      expect(dimensionToPixels(4, DimensionUnit.inch, 300), 1200);
    });
  });

  group('DpiMetadata', () {
    test('writes and reads JFIF DPI metadata in JPEG', () {
      final raw = _makeTestPhoto(width: 200, height: 200);
      final updated = DpiMetadata.setJpegDpi(raw, 300);
      expect(DpiMetadata.readJpegDpi(updated), 300);
      // Confirm image remains decodable.
      final decoded = img.decodeJpg(updated);
      expect(decoded, isNotNull);
      expect(decoded!.width, 200);
      expect(decoded.height, 200);
    });

    test('writes and reads pHYs DPI metadata in PNG', () {
      final photo = img.Image(width: 120, height: 120);
      img.fill(photo, color: img.ColorRgb8(20, 120, 110));
      final png = Uint8List.fromList(img.encodePng(photo));
      final updated = DpiMetadata.setPngDpi(png, 600);
      expect(DpiMetadata.readPngDpi(updated), closeTo(600, 1));
      final decoded = img.decodePng(updated);
      expect(decoded, isNotNull);
      expect(decoded!.width, 120);
    });
  });

  group('ImageProcessor', () {
    test('resizes Kerala PSC photo to 150x200 px, 100 DPI, <= 30 KB JPG', () async {
      final source = _makeTestPhoto(width: 900, height: 1200);
      final result = await ImageProcessor.process(
        ProcessRequest(
          sourceBytes: source,
          targetWidthPx: 150,
          targetHeightPx: 200,
          dpi: 100,
          minKb: 0,
          maxKb: 30,
          format: OutputFormat.jpg,
          colorMode: ColorMode.color,
          baseName: 'kpsc_photo',
        ),
      );
      expect(result.widthPx, 150);
      expect(result.heightPx, 200);
      expect(result.embeddedDpi, 100);
      expect(result.meetsMaxKb, isTrue);
      expect(result.fileSizeBytes, lessThanOrEqualTo(30 * 1024));
      final decoded = img.decodeJpg(result.bytes);
      expect(decoded?.width, 150);
      expect(decoded?.height, 200);
    });

    test('produces PAN UTIITSL signature in B&W with 600 DPI header', () async {
      final source = _makeTestPhoto(width: 800, height: 400);
      final result = await ImageProcessor.process(
        ProcessRequest(
          sourceBytes: source,
          targetWidthPx: 400,
          targetHeightPx: 200,
          dpi: 600,
          minKb: 0,
          maxKb: 60,
          format: OutputFormat.jpg,
          colorMode: ColorMode.blackWhite,
          baseName: 'pan_uti_sign',
        ),
      );
      expect(result.embeddedDpi, 600);
      expect(result.meetsMaxKb, isTrue);
      expect(result.widthPx, 400);
      expect(result.heightPx, 200);
    });

    test('exports valid PDF under requested KB limit', () async {
      final source = _makeTestPhoto(width: 1000, height: 1400);
      final result = await ImageProcessor.process(
        ProcessRequest(
          sourceBytes: source,
          targetWidthPx: 600,
          targetHeightPx: 848,
          dpi: 150,
          minKb: 0,
          maxKb: 150,
          format: OutputFormat.pdf,
          colorMode: ColorMode.color,
          baseName: 'doc_a4',
        ),
      );
      expect(result.format, OutputFormat.pdf);
      expect(String.fromCharCodes(result.bytes.sublist(0, 4)), '%PDF');
      expect(result.meetsMaxKb, isTrue);
    });
  });

  group('BackgroundCorrector', () {
    Uint8List makePortrait() {
      final canvas = img.Image(width: 200, height: 240);
      // Warm cream/off-white wall backdrop.
      img.fill(canvas, color: img.ColorRgb8(215, 205, 185));
      // Centered dark subject (head + torso).
      img.fillRect(
        canvas,
        x1: 65,
        y1: 55,
        x2: 135,
        y2: 239,
        color: img.ColorRgb8(45, 55, 85),
      );
      return Uint8List.fromList(img.encodePng(canvas));
    }

    test('replaces wall background with pure white while keeping subject intact', () {
      final outBytes = BackgroundCorrector.apply(
        BackgroundRequest(
          sourceBytes: makePortrait(),
          mode: BackgroundMode.white,
          tolerance: 36,
          softEdges: false,
          maxDimension: 400,
        ),
      );
      final out = img.decodePng(outBytes)!;
      // Top-left backdrop pixel should now be pure white.
      final corner = out.getPixel(5, 5);
      expect(corner.r, 255);
      expect(corner.g, 255);
      expect(corner.b, 255);
      // Center subject pixel should stay dark.
      final subject = out.getPixel(100, 120);
      expect(subject.r, lessThan(80));
      expect(subject.b, greaterThan(60));
    });

    test('brighten wall mode lifts yellowish wall brightness', () {
      final outBytes = BackgroundCorrector.apply(
        BackgroundRequest(
          sourceBytes: makePortrait(),
          mode: BackgroundMode.brighten,
          tolerance: 50,
          maxDimension: 400,
        ),
      );
      final out = img.decodePng(outBytes)!;
      final corner = out.getPixel(5, 5);
      expect(corner.r, greaterThan(230));
      expect(corner.b, greaterThan(210));
    });
  });

  group('Pure-Dart Crop & Stamp', () {
    test('cropImageBytes returns exact region without corruption', () {
      final canvas = img.Image(width: 400, height: 400);
      img.fill(canvas, color: img.ColorRgb8(255, 0, 0));
      img.fillRect(
        canvas,
        x1: 100,
        y1: 100,
        x2: 299,
        y2: 299,
        color: img.ColorRgb8(0, 180, 90),
      );
      final png = Uint8List.fromList(img.encodePng(canvas));

      final cropped = cropImageBytes(
        sourceBytes: png,
        x: 100,
        y: 100,
        width: 200,
        height: 200,
      );
      final out = img.decodePng(cropped)!;
      expect(out.width, 200);
      expect(out.height, 200);
      final center = out.getPixel(100, 100);
      expect(center.r, 0);
      expect(center.g, 180);
      expect(center.b, 90);
    });

    test('StampRenderer adds crisp white Name & Date strip at bottom', () {
      final src = _makeTestPhoto(width: 600, height: 800);
      final stamped = StampRenderer.applyNameDateStampSync(
        sourceImageBytes: src,
        targetWidthPx: 150,
        targetHeightPx: 200,
        name: 'ARJUN K P',
        dateText: '25-12-2026',
      );
      final out = img.decodePng(stamped)!;
      expect(out.width, 600);
      expect(out.height, 800);
      // Bottom corner must be pure white strip background.
      final stripCorner = out.getPixel(5, out.height - 5);
      expect(stripCorner.r, 255);
      expect(stripCorner.g, 255);
      expect(stripCorner.b, 255);
    });
  });
}
