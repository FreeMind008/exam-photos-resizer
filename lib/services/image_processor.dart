import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/exam_preset.dart';
import 'dpi_metadata.dart';

class ProcessRequest {
  const ProcessRequest({
    required this.sourceBytes,
    required this.targetWidthPx,
    required this.targetHeightPx,
    required this.dpi,
    required this.minKb,
    required this.maxKb,
    required this.format,
    required this.colorMode,
    this.baseName = 'exam_photo',
    this.isPreCropped = false,
  });

  final Uint8List sourceBytes;
  final int targetWidthPx;
  final int targetHeightPx;
  final int dpi;
  final int minKb;
  final int maxKb;
  final OutputFormat format;
  final ColorMode colorMode;
  final String baseName;
  final bool isPreCropped;
}

class ProcessResult {
  const ProcessResult({
    required this.bytes,
    required this.format,
    required this.widthPx,
    required this.heightPx,
    required this.requestedDpi,
    required this.embeddedDpi,
    required this.minKb,
    required this.maxKb,
    required this.suggestedFileName,
    this.qualityUsed,
    this.previewImageBytes,
  });

  final Uint8List bytes;
  final OutputFormat format;
  final int widthPx;
  final int heightPx;
  final int requestedDpi;
  final int? embeddedDpi;
  final int minKb;
  final int maxKb;
  final String suggestedFileName;
  final int? qualityUsed;

  /// Raster image preview bytes (useful when output format is PDF).
  final Uint8List? previewImageBytes;

  int get fileSizeBytes => bytes.length;
  double get fileSizeKb => bytes.length / 1024.0;

  bool get meetsMaxKb => maxKb <= 0 || bytes.length <= maxKb * 1024;
  bool get meetsMinKb => minKb <= 0 || bytes.length >= minKb * 1024;
  bool get meetsDpi =>
      format == OutputFormat.pdf || embeddedDpi == requestedDpi;
  bool get meetsAll => meetsMaxKb && meetsMinKb && meetsDpi;
}

class ImageProcessor {
  static Future<ProcessResult> process(ProcessRequest request) async {
    final decoded = img.decodeImage(request.sourceBytes);
    if (decoded == null) {
      throw const FormatException('Could not decode the selected image.');
    }

    var working = img.bakeOrientation(decoded);

    final targetW = math.max(16, request.targetWidthPx);
    final targetH = math.max(16, request.targetHeightPx);
    final targetRatio = targetW / targetH;

    // Flatten transparent PNGs onto pure white (important for JPG/PDF exam uploads).
    if (working.hasAlpha) {
      working = _flattenOnWhite(working);
    }

    // Center-crop to target aspect ratio if the user hasn't already cropped interactively.
    if (!request.isPreCropped) {
      working = _centerCropToRatio(working, targetRatio);
    }

    // Downscale large photos using average interpolation for sharper text/edges.
    final isLargeDownscale =
        working.width > targetW * 2 || working.height > targetH * 2;
    working = img.copyResize(
      working,
      width: targetW,
      height: targetH,
      interpolation:
          isLargeDownscale ? img.Interpolation.average : img.Interpolation.cubic,
    );

    // Apply color mode.
    if (request.colorMode == ColorMode.grayscale) {
      working = img.grayscale(working);
    } else if (request.colorMode == ColorMode.blackWhite) {
      working = _toHighContrastBlackWhite(working);
    }

    final safeBase = request.baseName
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final fileName =
        '${safeBase.isEmpty ? 'photofit' : safeBase}_${targetW}x${targetH}_${request.dpi}dpi.${request.format.extension}';

    switch (request.format) {
      case OutputFormat.jpg:
        return _encodeJpgWithTargetSize(
          working: working,
          request: request,
          targetW: targetW,
          targetH: targetH,
          fileName: fileName,
        );
      case OutputFormat.png:
        return _encodePngWithDpi(
          working: working,
          request: request,
          targetW: targetW,
          targetH: targetH,
          fileName: fileName,
        );
      case OutputFormat.pdf:
        return _encodePdfWithTargetSize(
          working: working,
          request: request,
          targetW: targetW,
          targetH: targetH,
          fileName: fileName,
        );
    }
  }

  static img.Image _flattenOnWhite(img.Image src) {
    final canvas = img.Image(width: src.width, height: src.height);
    img.fill(canvas, color: img.ColorRgb8(255, 255, 255));
    return img.compositeImage(canvas, src);
  }

  static img.Image _centerCropToRatio(img.Image src, double targetRatio) {
    final srcRatio = src.width / src.height;
    if ((srcRatio - targetRatio).abs() < 0.005) return src;

    int cropW;
    int cropH;
    if (srcRatio > targetRatio) {
      cropH = src.height;
      cropW = (cropH * targetRatio).round().clamp(1, src.width);
    } else {
      cropW = src.width;
      cropH = (cropW / targetRatio).round().clamp(1, src.height);
    }
    final offsetX = ((src.width - cropW) / 2).round();
    final offsetY = ((src.height - cropH) / 2).round();
    return img.copyCrop(src, x: offsetX, y: offsetY, width: cropW, height: cropH);
  }

  /// Cleans signature/document scans into crisp black ink on pure white background.
  static img.Image _toHighContrastBlackWhite(img.Image src) {
    final gray = img.grayscale(src);
    final out = img.Image(width: gray.width, height: gray.height);

    // Compute adaptive mean luminance so slightly shadowy phone photos stay clean.
    num sum = 0;
    final count = gray.width * gray.height;
    for (final p in gray) {
      sum += p.r;
    }
    final mean = count > 0 ? sum / count : 180;
    final threshold = (mean * 0.80).clamp(90, 210);

    for (final p in gray) {
      final v = p.r < threshold ? 0 : 255;
      out.setPixelRgb(p.x, p.y, v, v, v);
    }
    return out;
  }

  static ProcessResult _encodeJpgWithTargetSize({
    required img.Image working,
    required ProcessRequest request,
    required int targetW,
    required int targetH,
    required String fileName,
  }) {
    final maxBytes = request.maxKb > 0 ? request.maxKb * 1024 : 0;

    Uint8List encodeAt(int q) =>
        DpiMetadata.setJpegDpi(img.encodeJpg(working, quality: q), request.dpi);

    var chosenQuality = 95;
    var bestBytes = encodeAt(chosenQuality);

    if (maxBytes > 0 && bestBytes.length > maxBytes) {
      // Binary search for the highest JPEG quality that stays <= maxBytes.
      var low = 10;
      var high = 95;
      Uint8List? bestFit;
      var bestFitQ = 10;

      while (low <= high) {
        final mid = (low + high) ~/ 2;
        final candidate = encodeAt(mid);
        if (candidate.length <= maxBytes) {
          bestFit = candidate;
          bestFitQ = mid;
          low = mid + 1;
        } else {
          high = mid - 1;
        }
      }

      if (bestFit != null) {
        bestBytes = bestFit;
        chosenQuality = bestFitQ;
      } else {
        bestBytes = encodeAt(10);
        chosenQuality = 10;
      }
    } else if (request.minKb > 0 && bestBytes.length < request.minKb * 1024) {
      // Try quality 100 to get as close to minKb as lossless JPEG quality allows.
      final q100 = encodeAt(100);
      if (maxBytes == 0 || q100.length <= maxBytes) {
        bestBytes = q100;
        chosenQuality = 100;
      }
    }

    return ProcessResult(
      bytes: bestBytes,
      format: OutputFormat.jpg,
      widthPx: targetW,
      heightPx: targetH,
      requestedDpi: request.dpi,
      embeddedDpi: DpiMetadata.readJpegDpi(bestBytes),
      minKb: request.minKb,
      maxKb: request.maxKb,
      suggestedFileName: fileName,
      qualityUsed: chosenQuality,
      previewImageBytes: bestBytes,
    );
  }

  static ProcessResult _encodePngWithDpi({
    required img.Image working,
    required ProcessRequest request,
    required int targetW,
    required int targetH,
    required String fileName,
  }) {
    final encoded = img.encodePng(working, level: 9);
    final withDpi = DpiMetadata.setPngDpi(encoded, request.dpi);

    return ProcessResult(
      bytes: withDpi,
      format: OutputFormat.png,
      widthPx: targetW,
      heightPx: targetH,
      requestedDpi: request.dpi,
      embeddedDpi: DpiMetadata.readPngDpi(withDpi),
      minKb: request.minKb,
      maxKb: request.maxKb,
      suggestedFileName: fileName,
      previewImageBytes: withDpi,
    );
  }

  static Future<ProcessResult> _encodePdfWithTargetSize({
    required img.Image working,
    required ProcessRequest request,
    required int targetW,
    required int targetH,
    required String fileName,
  }) async {
    final safeDpi = math.max(36, request.dpi);
    final pageWidthPt = (targetW / safeDpi) * PdfPageFormat.inch;
    final pageHeightPt = (targetH / safeDpi) * PdfPageFormat.inch;
    final pageFormat = PdfPageFormat(pageWidthPt, pageHeightPt, marginAll: 0);
    final maxBytes = request.maxKb > 0 ? request.maxKb * 1024 : 0;

    Future<({Uint8List pdfBytes, Uint8List jpgBytes})> buildPdf(int q) async {
      final jpgBytes = DpiMetadata.setJpegDpi(
        img.encodeJpg(working, quality: q),
        safeDpi,
      );
      final doc = pw.Document();
      final memImage = pw.MemoryImage(jpgBytes);
      doc.addPage(
        pw.Page(
          pageFormat: pageFormat,
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Center(
            child: pw.Image(memImage, fit: pw.BoxFit.fill),
          ),
        ),
      );
      final pdfBytes = await doc.save();
      return (pdfBytes: pdfBytes, jpgBytes: jpgBytes);
    }

    var chosenQ = 90;
    var best = await buildPdf(chosenQ);

    if (maxBytes > 0 && best.pdfBytes.length > maxBytes) {
      var low = 12;
      var high = 88;
      ({Uint8List pdfBytes, Uint8List jpgBytes})? bestFit;
      var bestFitQ = 12;

      while (low <= high) {
        final mid = (low + high) ~/ 2;
        final candidate = await buildPdf(mid);
        if (candidate.pdfBytes.length <= maxBytes) {
          bestFit = candidate;
          bestFitQ = mid;
          low = mid + 1;
        } else {
          high = mid - 1;
        }
      }

      if (bestFit != null) {
        best = bestFit;
        chosenQ = bestFitQ;
      } else {
        best = await buildPdf(12);
        chosenQ = 12;
      }
    }

    return ProcessResult(
      bytes: best.pdfBytes,
      format: OutputFormat.pdf,
      widthPx: targetW,
      heightPx: targetH,
      requestedDpi: safeDpi,
      embeddedDpi: safeDpi,
      minKb: request.minKb,
      maxKb: request.maxKb,
      suggestedFileName: fileName,
      qualityUsed: chosenQ,
      previewImageBytes: best.jpgBytes,
    );
  }
}
