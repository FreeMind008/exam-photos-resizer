import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Renders a studio-clean white Name & Date strip at the bottom of a photo
/// (commonly required for Kerala PSC Thulasi uploads).
class StampRenderer {
  static Future<Uint8List> applyNameDateStamp({
    required Uint8List sourceImageBytes,
    required int targetWidthPx,
    required int targetHeightPx,
    required String name,
    required String dateText,
    bool uppercase = true,
  }) async {
    // Render at a high working resolution (at least 600px wide) so text stays crisp
    // before the final resize/compression step.
    final scale = math.max(1.0, 600.0 / math.max(1, targetWidthPx));
    final canvasW = (targetWidthPx * scale).round();
    final canvasH = (targetHeightPx * scale).round();

    final codec = await ui.instantiateImageCodec(sourceImageBytes);
    final frame = await codec.getNextFrame();
    final srcImage = frame.image;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, canvasW.toDouble(), canvasH.toDouble()),
    );

    // Pure white background.
    canvas.drawRect(
      Rect.fromLTWH(0, 0, canvasW.toDouble(), canvasH.toDouble()),
      Paint()..color = Colors.white,
    );

    final hasName = name.trim().isNotEmpty;
    final hasDate = dateText.trim().isNotEmpty;
    final stripFraction = (hasName && hasDate) ? 0.21 : 0.14;
    final stripHeight = (canvasH * stripFraction).roundToDouble();
    final photoHeight = canvasH - stripHeight;

    // Cover-fit photo inside top area without stretching.
    final srcRect = _coverSourceRect(
      srcWidth: srcImage.width.toDouble(),
      srcHeight: srcImage.height.toDouble(),
      dstWidth: canvasW.toDouble(),
      dstHeight: photoHeight,
    );
    final dstRect = Rect.fromLTWH(0, 0, canvasW.toDouble(), photoHeight);
    canvas.drawImageRect(
      srcImage,
      srcRect,
      dstRect,
      Paint()..filterQuality = FilterQuality.high,
    );

    // Thin subtle divider line between photo and white text band.
    canvas.drawLine(
      Offset(0, photoHeight),
      Offset(canvasW.toDouble(), photoHeight),
      Paint()
        ..color = Colors.black87
        ..strokeWidth = math.max(1.5, canvasW * 0.003),
    );

    final displayName =
        uppercase ? name.trim().toUpperCase() : name.trim();
    final displayDate = dateText.trim();

    final padX = canvasW * 0.05;
    final availW = canvasW - padX * 2;
    final baseFont = hasName && hasDate
        ? stripHeight * 0.34
        : stripHeight * 0.44;

    TextPainter layoutFitted(String text, FontWeight weight, double maxFont) {
      var fontSize = maxFont;
      TextPainter tp;
      do {
        tp = TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(
              color: Colors.black,
              fontSize: fontSize,
              fontWeight: weight,
              height: 1.1,
              letterSpacing: 0.3,
            ),
          ),
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
          maxLines: 1,
        )..layout();
        if (tp.width <= availW || fontSize <= 10) break;
        fontSize -= 1.0;
      } while (fontSize >= 10);
      return tp;
    }

    if (hasName && hasDate) {
      final nameTp = layoutFitted(displayName, FontWeight.w700, baseFont);
      final dateTp =
          layoutFitted(displayDate, FontWeight.w600, baseFont * 0.90);
      final gap = stripHeight * 0.08;
      final totalH = nameTp.height + gap + dateTp.height;
      final startY = photoHeight + (stripHeight - totalH) / 2;

      nameTp.paint(canvas, Offset((canvasW - nameTp.width) / 2, startY));
      dateTp.paint(
        canvas,
        Offset((canvasW - dateTp.width) / 2, startY + nameTp.height + gap),
      );
    } else if (hasName || hasDate) {
      final single = hasName ? displayName : displayDate;
      final tp = layoutFitted(single, FontWeight.w700, baseFont);
      final startY = photoHeight + (stripHeight - tp.height) / 2;
      tp.paint(canvas, Offset((canvasW - tp.width) / 2, startY));
    }

    final picture = recorder.endRecording();
    final finalImg = await picture.toImage(canvasW, canvasH);
    final byteData = await finalImg.toByteData(format: ui.ImageByteFormat.png);
    srcImage.dispose();
    finalImg.dispose();
    picture.dispose();

    if (byteData == null) {
      throw StateError('Failed to render Name & Date stamp.');
    }
    return byteData.buffer.asUint8List();
  }

  static Rect _coverSourceRect({
    required double srcWidth,
    required double srcHeight,
    required double dstWidth,
    required double dstHeight,
  }) {
    final srcRatio = srcWidth / srcHeight;
    final dstRatio = dstWidth / dstHeight;
    if (srcRatio > dstRatio) {
      final cropW = srcHeight * dstRatio;
      final left = (srcWidth - cropW) / 2;
      return Rect.fromLTWH(left, 0, cropW, srcHeight);
    } else {
      final cropH = srcWidth / dstRatio;
      final top = (srcHeight - cropH) / 2;
      return Rect.fromLTWH(0, top, srcWidth, cropH);
    }
  }
}
