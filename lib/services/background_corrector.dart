import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

enum BackgroundMode {
  original,
  white,
  lightBlue,
  lightGrey,
  brighten,
}

extension BackgroundModeX on BackgroundMode {
  (int r, int g, int b)? get rgb {
    switch (this) {
      case BackgroundMode.original:
      case BackgroundMode.brighten:
        return null;
      case BackgroundMode.white:
        return (255, 255, 255);
      case BackgroundMode.lightBlue:
        return (214, 232, 248);
      case BackgroundMode.lightGrey:
        return (229, 231, 235);
    }
  }
}

class BackgroundRequest {
  const BackgroundRequest({
    required this.sourceBytes,
    required this.mode,
    this.tolerance = 36,
    this.softEdges = true,
    this.seedNormX,
    this.seedNormY,
    this.maxDimension = 1600,
  });

  final Uint8List sourceBytes;
  final BackgroundMode mode;

  /// Perceptual color distance tolerance (recommended range 12–80).
  final double tolerance;

  /// Smoothly feathers edges around hair/shoulders.
  final bool softEdges;

  /// Optional normalized (0..1) tap point chosen by user as background color seed.
  final double? seedNormX;
  final double? seedNormY;

  /// Caps the working long side for fast mobile execution (480 for preview, 1600 for export).
  final int maxDimension;
}

/// 100% offline, on-device background correction for ID/exam photos.
/// Uses border-seeded perceptual BFS flood-fill so internal foreground features
/// (eyes, teeth, white shirts) remain protected.
class BackgroundCorrector {
  static Uint8List apply(BackgroundRequest request) {
    if (request.mode == BackgroundMode.original) {
      return request.sourceBytes;
    }

    final decoded = img.decodeImage(request.sourceBytes);
    if (decoded == null) {
      throw const FormatException('Could not decode image for background fix.');
    }

    var working = img.bakeOrientation(decoded);
    final longSide = math.max(working.width, working.height);
    if (request.maxDimension > 0 && longSide > request.maxDimension) {
      final scale = request.maxDimension / longSide;
      working = img.copyResize(
        working,
        width: math.max(16, (working.width * scale).round()),
        height: math.max(16, (working.height * scale).round()),
        interpolation: img.Interpolation.linear,
      );
    }

    final w = working.width;
    final h = working.height;

    // Collect RGB buffer once for fast inner loops.
    final rgb = Uint8List(w * h * 3);
    var idx = 0;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final p = working.getPixel(x, y);
        rgb[idx++] = p.r.toInt().clamp(0, 255);
        rgb[idx++] = p.g.toInt().clamp(0, 255);
        rgb[idx++] = p.b.toInt().clamp(0, 255);
      }
    }

    if (request.mode == BackgroundMode.brighten) {
      final out = _brightenWallBackground(
        rgb: rgb,
        width: w,
        height: h,
        strength: (request.tolerance / 80.0).clamp(0.1, 1.0),
        seedNormX: request.seedNormX,
        seedNormY: request.seedNormY,
      );
      return Uint8List.fromList(img.encodePng(out));
    }

    final targetRgb = request.mode.rgb!;
    final seedColor = _determineSeedColor(
      rgb: rgb,
      width: w,
      height: h,
      seedNormX: request.seedNormX,
      seedNormY: request.seedNormY,
    );

    final mask = _computeBackgroundMask(
      rgb: rgb,
      width: w,
      height: h,
      seedR: seedColor.$1,
      seedG: seedColor.$2,
      seedB: seedColor.$3,
      tolerance: request.tolerance,
      seedNormX: request.seedNormX,
      seedNormY: request.seedNormY,
    );

    final alphaMask = request.softEdges ? _featherMask(mask, w, h) : mask;

    final out = img.Image(width: w, height: h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = y * w + x;
        final pi = i * 3;
        final a = alphaMask[i] / 255.0;
        final r = (rgb[pi] * (1.0 - a) + targetRgb.$1 * a).round().clamp(0, 255);
        final g =
            (rgb[pi + 1] * (1.0 - a) + targetRgb.$2 * a).round().clamp(0, 255);
        final b =
            (rgb[pi + 2] * (1.0 - a) + targetRgb.$3 * a).round().clamp(0, 255);
        out.setPixelRgb(x, y, r, g, b);
      }
    }

    return Uint8List.fromList(img.encodePng(out));
  }

  /// Auto-detects backdrop color using median of top edge & upper side borders,
  /// or uses the user's tapped point when provided.
  static (int, int, int) _determineSeedColor({
    required Uint8List rgb,
    required int width,
    required int height,
    double? seedNormX,
    double? seedNormY,
  }) {
    final rs = <int>[];
    final gs = <int>[];
    final bs = <int>[];

    void addSample(int x, int y) {
      final sx = x.clamp(0, width - 1);
      final sy = y.clamp(0, height - 1);
      final pi = (sy * width + sx) * 3;
      rs.add(rgb[pi]);
      gs.add(rgb[pi + 1]);
      bs.add(rgb[pi + 2]);
    }

    if (seedNormX != null && seedNormY != null) {
      final cx = (seedNormX * (width - 1)).round();
      final cy = (seedNormY * (height - 1)).round();
      for (var dy = -2; dy <= 2; dy++) {
        for (var dx = -2; dx <= 2; dx++) {
          addSample(cx + dx, cy + dy);
        }
      }
    } else {
      final stepX = math.max(1, width ~/ 24);
      for (var x = 0; x < width; x += stepX) {
        addSample(x, 0);
        addSample(x, math.min(height - 1, 2));
      }
      final upperH = (height * 0.55).round();
      final stepY = math.max(1, upperH ~/ 16);
      for (var y = 0; y < upperH; y += stepY) {
        addSample(0, y);
        addSample(width - 1, y);
      }
    }

    rs.sort();
    gs.sort();
    bs.sort();
    final mid = rs.length ~/ 2;
    return (rs[mid], gs[mid], bs[mid]);
  }

  /// Flood-fills background connected to image borders (and optional user tap point)
  /// using weighted perceptual RGB distance plus gentle neighbor continuity for shadows.
  static Uint8List _computeBackgroundMask({
    required Uint8List rgb,
    required int width,
    required int height,
    required int seedR,
    required int seedG,
    required int seedB,
    required double tolerance,
    double? seedNormX,
    double? seedNormY,
  }) {
    final total = width * height;
    final mask = Uint8List(total);
    final visited = Uint8List(total);
    final queue = ListQueue<int>();

    // Scale user tolerance (12..80) to redmean perceptual RGB distance (~0..765).
    final seedThreshold = tolerance * 3.1;
    final neighborThreshold = tolerance * 1.45;

    void tryEnqueue(int x, int y, int refR, int refG, int refB) {
      if (x < 0 || x >= width || y < 0 || y >= height) return;
      final idx = y * width + x;
      if (visited[idx] != 0) return;

      final pi = idx * 3;
      final r = rgb[pi];
      final g = rgb[pi + 1];
      final b = rgb[pi + 2];

      final distToSeed = _colorDistance(r, g, b, seedR, seedG, seedB);
      final distToNeighbor = _colorDistance(r, g, b, refR, refG, refB);

      if (distToSeed <= seedThreshold && distToNeighbor <= neighborThreshold) {
        visited[idx] = 1;
        mask[idx] = 255;
        queue.addLast(idx);
      }
    }

    // Seed from top edge and upper 82% of left/right edges (avoids shirt corners).
    final sideLimit = (height * 0.82).round();
    for (var x = 0; x < width; x++) {
      final topIdx = x;
      final pi = topIdx * 3;
      if (_colorDistance(rgb[pi], rgb[pi + 1], rgb[pi + 2], seedR, seedG, seedB) <=
          seedThreshold * 1.15) {
        visited[topIdx] = 1;
        mask[topIdx] = 255;
        queue.addLast(topIdx);
      }
    }
    for (var y = 0; y < sideLimit; y++) {
      final leftIdx = y * width;
      final lpi = leftIdx * 3;
      if (visited[leftIdx] == 0 &&
          _colorDistance(rgb[lpi], rgb[lpi + 1], rgb[lpi + 2], seedR, seedG, seedB) <=
              seedThreshold * 1.15) {
        visited[leftIdx] = 1;
        mask[leftIdx] = 255;
        queue.addLast(leftIdx);
      }

      final rightIdx = y * width + (width - 1);
      final rpi = rightIdx * 3;
      if (visited[rightIdx] == 0 &&
          _colorDistance(rgb[rpi], rgb[rpi + 1], rgb[rpi + 2], seedR, seedG, seedB) <=
              seedThreshold * 1.15) {
        visited[rightIdx] = 1;
        mask[rightIdx] = 255;
        queue.addLast(rightIdx);
      }
    }

    // Also seed from the explicit tap point if the user tapped an isolated background patch.
    if (seedNormX != null && seedNormY != null) {
      final sx = (seedNormX * (width - 1)).round().clamp(0, width - 1);
      final sy = (seedNormY * (height - 1)).round().clamp(0, height - 1);
      final sIdx = sy * width + sx;
      if (visited[sIdx] == 0) {
        visited[sIdx] = 1;
        mask[sIdx] = 255;
        queue.addLast(sIdx);
      }
    }

    while (queue.isNotEmpty) {
      final idx = queue.removeFirst();
      final x = idx % width;
      final y = idx ~/ width;
      final pi = idx * 3;
      final r = rgb[pi];
      final g = rgb[pi + 1];
      final b = rgb[pi + 2];

      tryEnqueue(x + 1, y, r, g, b);
      tryEnqueue(x - 1, y, r, g, b);
      tryEnqueue(x, y + 1, r, g, b);
      tryEnqueue(x, y - 1, r, g, b);
    }

    return mask;
  }

  /// Softens mask borders with a fast 3×3 separable box blur so hair/shoulder edges look natural.
  static Uint8List _featherMask(Uint8List mask, int width, int height) {
    final temp = Uint8List(mask.length);
    final out = Uint8List(mask.length);

    // Horizontal pass.
    for (var y = 0; y < height; y++) {
      final row = y * width;
      for (var x = 0; x < width; x++) {
        final x0 = x > 0 ? x - 1 : x;
        final x2 = x + 1 < width ? x + 1 : x;
        temp[row + x] =
            ((mask[row + x0] + mask[row + x] * 2 + mask[row + x2]) >> 2);
      }
    }

    // Vertical pass.
    for (var y = 0; y < height; y++) {
      final y0 = y > 0 ? y - 1 : y;
      final y2 = y + 1 < height ? y + 1 : y;
      for (var x = 0; x < width; x++) {
        out[y * width + x] =
            ((temp[y0 * width + x] + temp[y * width + x] * 2 + temp[y2 * width + x]) >>
                2);
      }
    }

    return out;
  }

  /// Gently brightens dim/yellowish off-white walls using the sampled backdrop color
  /// as white point, without harsh cutouts.
  static img.Image _brightenWallBackground({
    required Uint8List rgb,
    required int width,
    required int height,
    required double strength,
    double? seedNormX,
    double? seedNormY,
  }) {
    final seed = _determineSeedColor(
      rgb: rgb,
      width: width,
      height: height,
      seedNormX: seedNormX,
      seedNormY: seedNormY,
    );
    final whitePointR = math.max(120, seed.$1);
    final whitePointG = math.max(120, seed.$2);
    final whitePointB = math.max(120, seed.$3);

    final gainR = (252.0 / whitePointR).clamp(1.0, 1.45);
    final gainG = (252.0 / whitePointG).clamp(1.0, 1.45);
    final gainB = (252.0 / whitePointB).clamp(1.0, 1.45);

    // Blend gains conservatively on midtones so skin tones stay natural.
    final out = img.Image(width: width, height: height);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final pi = (y * width + x) * 3;
        final r = rgb[pi];
        final g = rgb[pi + 1];
        final b = rgb[pi + 2];

        final lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0;
        // Stronger lift on bright/wall tones, minimal shift on darker hair/clothes.
        final w = ((lum - 0.35) / 0.55).clamp(0.0, 1.0) * strength;

        final nr = (r * (1.0 + (gainR - 1.0) * w)).round().clamp(0, 255);
        final ng = (g * (1.0 + (gainG - 1.0) * w)).round().clamp(0, 255);
        final nb = (b * (1.0 + (gainB - 1.0) * w)).round().clamp(0, 255);
        out.setPixelRgb(x, y, nr, ng, nb);
      }
    }
    return out;
  }

  /// Redmean perceptual color distance (0..~765).
  static double _colorDistance(
    int r1,
    int g1,
    int b1,
    int r2,
    int g2,
    int b2,
  ) {
    final rMean = (r1 + r2) * 0.5;
    final dr = r1 - r2;
    final dg = g1 - g2;
    final db = b1 - b2;
    return math.sqrt(
      (2.0 + rMean / 256.0) * dr * dr +
          4.0 * dg * dg +
          (2.0 + (255.0 - rMean) / 256.0) * db * db,
    );
  }
}
