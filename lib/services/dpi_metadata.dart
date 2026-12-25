import 'dart:typed_data';

/// Reads and writes true DPI metadata headers for JPEG (JFIF APP0) and PNG (pHYs).
/// Many government portals (e.g. PAN Card NSDL/UTIITSL) validate these headers.
class DpiMetadata {
  /// Updates or inserts a JFIF APP0 density segment with [dpi] (dots per inch).
  static Uint8List setJpegDpi(Uint8List bytes, int dpi) {
    if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) {
      return bytes;
    }
    final safeDpi = dpi.clamp(1, 65535);
    final hi = (safeDpi >> 8) & 0xFF;
    final lo = safeDpi & 0xFF;

    // Look for an existing JFIF APP0 segment right after SOI (and possibly other markers before SOS).
    var offset = 2;
    while (offset + 4 < bytes.length && bytes[offset] == 0xFF) {
      final marker = bytes[offset + 1];
      if (marker == 0xDA || marker == 0xD9) {
        // Start of Scan or End of Image — stop scanning.
        break;
      }
      if (marker == 0xD8 || (marker >= 0xD0 && marker <= 0xD7)) {
        offset += 2;
        continue;
      }
      final segLen = (bytes[offset + 2] << 8) | bytes[offset + 3];
      if (segLen < 2 || offset + 2 + segLen > bytes.length) break;

      if (marker == 0xE0 &&
          segLen >= 16 &&
          bytes[offset + 4] == 0x4A && // 'J'
          bytes[offset + 5] == 0x46 && // 'F'
          bytes[offset + 6] == 0x49 && // 'I'
          bytes[offset + 7] == 0x46 && // 'F'
          bytes[offset + 8] == 0x00) {
        final copy = Uint8List.fromList(bytes);
        copy[offset + 11] = 0x01; // units = pixels per inch
        copy[offset + 12] = hi;
        copy[offset + 13] = lo;
        copy[offset + 14] = hi;
        copy[offset + 15] = lo;
        return copy;
      }
      offset += 2 + segLen;
    }

    // No JFIF APP0 found — insert a fresh 18-byte APP0 segment right after SOI.
    final app0 = Uint8List.fromList([
      0xFF, 0xE0, // APP0 marker
      0x00, 0x10, // length = 16
      0x4A, 0x46, 0x49, 0x46, 0x00, // "JFIF\0"
      0x01, 0x01, // version 1.01
      0x01, // units = pixels per inch
      hi, lo, // X density
      hi, lo, // Y density
      0x00, 0x00, // thumbnail 0x0
    ]);

    final out = BytesBuilder(copy: false);
    out.add(bytes.sublist(0, 2));
    out.add(app0);
    out.add(bytes.sublist(2));
    return out.toBytes();
  }

  /// Reads DPI from JFIF APP0 header, or returns null if absent / unitless.
  static int? readJpegDpi(Uint8List bytes) {
    if (bytes.length < 20 || bytes[0] != 0xFF || bytes[1] != 0xD8) {
      return null;
    }
    var offset = 2;
    while (offset + 4 < bytes.length && bytes[offset] == 0xFF) {
      final marker = bytes[offset + 1];
      if (marker == 0xDA || marker == 0xD9) break;
      final segLen = (bytes[offset + 2] << 8) | bytes[offset + 3];
      if (segLen < 2 || offset + 2 + segLen > bytes.length) break;

      if (marker == 0xE0 &&
          segLen >= 16 &&
          bytes[offset + 4] == 0x4A &&
          bytes[offset + 5] == 0x46 &&
          bytes[offset + 6] == 0x49 &&
          bytes[offset + 7] == 0x46 &&
          bytes[offset + 8] == 0x00) {
        final units = bytes[offset + 11];
        final xDensity = (bytes[offset + 12] << 8) | bytes[offset + 13];
        if (units == 1 && xDensity > 0) return xDensity;
        if (units == 2 && xDensity > 0) return (xDensity * 2.54).round();
        return null;
      }
      offset += 2 + segLen;
    }
    return null;
  }

  /// Updates or inserts a PNG pHYs chunk with [dpi] (converted to pixels per meter).
  static Uint8List setPngDpi(Uint8List bytes, int dpi) {
    const pngSig = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
    if (bytes.length < 33) return bytes;
    for (var i = 0; i < 8; i++) {
      if (bytes[i] != pngSig[i]) return bytes;
    }

    final ppm = (dpi.clamp(1, 65535) / 0.0254).round();
    final physChunk = _buildPngPhysChunk(ppm, ppm);

    final out = BytesBuilder(copy: false);
    out.add(bytes.sublist(0, 8));

    var offset = 8;
    var inserted = false;
    while (offset + 8 <= bytes.length) {
      final length = _readUint32(bytes, offset);
      final chunkEnd = offset + 12 + length;
      if (chunkEnd > bytes.length) {
        out.add(bytes.sublist(offset));
        return out.toBytes();
      }
      final type = String.fromCharCodes(bytes.sublist(offset + 4, offset + 8));

      if (type == 'pHYs') {
        // Replace existing pHYs chunk.
        if (!inserted) {
          out.add(physChunk);
          inserted = true;
        }
        offset = chunkEnd;
        continue;
      }
      if (type == 'IDAT' && !inserted) {
        out.add(physChunk);
        inserted = true;
      }
      out.add(bytes.sublist(offset, chunkEnd));
      offset = chunkEnd;
    }

    return out.toBytes();
  }

  /// Reads DPI from a PNG pHYs chunk, or returns null if absent / unspecified.
  static int? readPngDpi(Uint8List bytes) {
    if (bytes.length < 33) return null;
    var offset = 8;
    while (offset + 12 <= bytes.length) {
      final length = _readUint32(bytes, offset);
      final chunkEnd = offset + 12 + length;
      if (chunkEnd > bytes.length) break;
      final type = String.fromCharCodes(bytes.sublist(offset + 4, offset + 8));
      if (type == 'pHYs' && length == 9) {
        final ppmX = _readUint32(bytes, offset + 8);
        final unit = bytes[offset + 16];
        if (unit == 1 && ppmX > 0) {
          return (ppmX * 0.0254).round();
        }
        return null;
      }
      if (type == 'IDAT') break;
      offset = chunkEnd;
    }
    return null;
  }

  static Uint8List _buildPngPhysChunk(int ppmX, int ppmY) {
    final data = Uint8List(13);
    data[0] = 0x70; // 'p'
    data[1] = 0x48; // 'H'
    data[2] = 0x59; // 'Y'
    data[3] = 0x73; // 's'
    _writeUint32(data, 4, ppmX);
    _writeUint32(data, 8, ppmY);
    data[12] = 0x01; // unit specifier = meter

    final crc = _crc32(data);
    final chunk = Uint8List(4 + 13 + 4);
    _writeUint32(chunk, 0, 9);
    chunk.setRange(4, 17, data);
    _writeUint32(chunk, 17, crc);
    return chunk;
  }

  static int _readUint32(Uint8List b, int o) =>
      ((b[o] << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3]) &
      0xFFFFFFFF;

  static void _writeUint32(Uint8List b, int o, int v) {
    b[o] = (v >> 24) & 0xFF;
    b[o + 1] = (v >> 16) & 0xFF;
    b[o + 2] = (v >> 8) & 0xFF;
    b[o + 3] = v & 0xFF;
  }

  static final List<int> _crcTable = List<int>.generate(256, (n) {
    var c = n;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? (0xEDB88320 ^ (c >>> 1)) : (c >>> 1);
    }
    return c;
  });

  static int _crc32(Uint8List data) {
    var c = 0xFFFFFFFF;
    for (final byte in data) {
      c = _crcTable[(c ^ byte) & 0xFF] ^ (c >>> 8);
    }
    return (c ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  }
}
