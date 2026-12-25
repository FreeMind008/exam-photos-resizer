import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

Uint8List _stampWorker(Map<String, Object> args) {
  return StampRenderer.applyNameDateStampSync(
    sourceImageBytes: args['bytes'] as Uint8List,
    targetWidthPx: args['w'] as int,
    targetHeightPx: args['h'] as int,
    name: args['name'] as String,
    dateText: args['date'] as String,
    uppercase: args['upper'] as bool,
  );
}

/// Renders a crisp white Name & Date strip at the bottom of a photo using
/// 100% pure-Dart CPU rendering (no GPU Picture.toImage readback bugs on Android).
class StampRenderer {
  static Future<Uint8List> applyNameDateStamp({
    required Uint8List sourceImageBytes,
    required int targetWidthPx,
    required int targetHeightPx,
    required String name,
    required String dateText,
    bool uppercase = true,
  }) {
    return compute(_stampWorker, <String, Object>{
      'bytes': sourceImageBytes,
      'w': targetWidthPx,
      'h': targetHeightPx,
      'name': name,
      'date': dateText,
      'upper': uppercase,
    });
  }

  static Uint8List applyNameDateStampSync({
    required Uint8List sourceImageBytes,
    required int targetWidthPx,
    required int targetHeightPx,
    required String name,
    required String dateText,
    bool uppercase = true,
  }) {
    final decoded = img.decodeImage(sourceImageBytes);
    if (decoded == null) {
      throw const FormatException('Could not decode photo for stamp.');
    }
    var src = img.bakeOrientation(decoded);
    if (src.hasAlpha) {
      final flat = img.Image(width: src.width, height: src.height);
      img.fill(flat, color: img.ColorRgb8(255, 255, 255));
      src = img.compositeImage(flat, src);
    }

    // Work at >= 600px wide so text stays crisp before final downscale.
    final scale = math.max(1.0, 600.0 / math.max(1, targetWidthPx));
    final canvasW = math.max(60, (targetWidthPx * scale).round());
    final canvasH = math.max(60, (targetHeightPx * scale).round());

    final canvas = img.Image(width: canvasW, height: canvasH);
    img.fill(canvas, color: img.ColorRgb8(255, 255, 255));

    final hasName = name.trim().isNotEmpty;
    final hasDate = dateText.trim().isNotEmpty;
    final stripFraction = (hasName && hasDate) ? 0.21 : 0.14;
    final stripHeight = math.max(24, (canvasH * stripFraction).round());
    final photoHeight = math.max(24, canvasH - stripHeight);

    // Cover-crop photo into the top region without distortion.
    final srcRatio = src.width / src.height;
    final dstRatio = canvasW / photoHeight;
    int cropX = 0;
    int cropY = 0;
    int cropW = src.width;
    int cropH = src.height;
    if (srcRatio > dstRatio) {
      cropW = (src.height * dstRatio).round().clamp(1, src.width);
      cropX = ((src.width - cropW) / 2).round();
    } else {
      cropH = (src.width / dstRatio).round().clamp(1, src.height);
      cropY = ((src.height - cropH) / 2).round();
    }

    final cropped = img.copyCrop(src, x: cropX, y: cropY, width: cropW, height: cropH);
    final resizedPhoto = img.copyResize(
      cropped,
      width: canvasW,
      height: photoHeight,
      interpolation: img.Interpolation.cubic,
    );
    img.compositeImage(canvas, resizedPhoto, dstX: 0, dstY: 0);

    // Thin black divider line separating photo and white strip.
    final dividerThickness = math.max(2, (canvasW * 0.004).round());
    img.fillRect(
      canvas,
      x1: 0,
      y1: photoHeight,
      x2: canvasW - 1,
      y2: math.min(canvasH - 1, photoHeight + dividerThickness - 1),
      color: img.ColorRgb8(20, 20, 20),
    );

    final displayName = uppercase ? name.trim().toUpperCase() : name.trim();
    final displayDate = dateText.trim();
    final textColor = img.ColorRgb8(0, 0, 0);

    final stripTop = photoHeight + dividerThickness;
    final availStripH = math.max(16, canvasH - stripTop);
    final maxTextW = math.max(40, (canvasW * 0.90).round());

    void drawCenteredFittedLine(String text, int slotTop, int slotH) {
      if (text.isEmpty) return;
      // Render cleanly on a white strip using arial48, then resize proportionally to fit.
      final estW = math.max(canvasW, text.length * 42 + 40);
      final lineCanvas = img.Image(width: estW, height: 70);
      img.fill(lineCanvas, color: img.ColorRgb8(255, 255, 255));
      img.drawString(
        lineCanvas,
        text,
        font: img.arial48,
        y: 10,
        color: textColor,
      );

      // Trim whitespace around rendered glyphs for exact centering & scaling.
      int minX = lineCanvas.width;
      int maxX = 0;
      int minY = lineCanvas.height;
      int maxY = 0;
      for (var py = 0; py < lineCanvas.height; py++) {
        for (var px = 0; px < lineCanvas.width; px++) {
          final p = lineCanvas.getPixel(px, py);
          if (p.r < 245 || p.g < 245 || p.b < 245) {
            if (px < minX) minX = px;
            if (px > maxX) maxX = px;
            if (py < minY) minY = py;
            if (py > maxY) maxY = py;
          }
        }
      }
      if (minX > maxX || minY > maxY) return;

      final glyphW = maxX - minX + 1;
      final glyphH = maxY - minY + 1;
      final tight = img.copyCrop(
        lineCanvas,
        x: minX,
        y: minY,
        width: glyphW,
        height: glyphH,
      );

      final maxH = math.max(8, (slotH * 0.78).round());
      final sX = maxTextW / glyphW;
      final sY = maxH / glyphH;
      final fitScale = math.min(sX, sY);
      final drawW = math.max(1, (glyphW * fitScale).round());
      final drawH = math.max(1, (glyphH * fitScale).round());

      final fitted = img.copyResize(
        tight,
        width: drawW,
        height: drawH,
        interpolation: img.Interpolation.average,
      );
      final dstX = ((canvasW - drawW) / 2).round();
      final dstY = slotTop + ((slotH - drawH) / 2).round();
      img.compositeImage(canvas, fitted, dstX: dstX, dstY: dstY);
    }

    if (hasName && hasDate) {
      final topHalf = (availStripH * 0.54).round();
      final botHalf = availStripH - topHalf;
      drawCenteredFittedLine(displayName, stripTop, topHalf);
      drawCenteredFittedLine(displayDate, stripTop + topHalf, botHalf);
    } else if (hasName || hasDate) {
      drawCenteredFittedLine(hasName ? displayName : displayDate, stripTop, availStripH);
    }

    return Uint8List.fromList(img.encodePng(canvas));
  }
}
