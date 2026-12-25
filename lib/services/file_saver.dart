import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/exam_preset.dart';
import 'image_processor.dart';

class FileSaver {
  static const MethodChannel _channel =
      MethodChannel('com.examphotos.resizer/file_saver');

  /// Saves directly into the top-level public `Downloads/` folder via MediaStore
  /// on Android 10+ so the file appears immediately in Files, Downloads, Gallery,
  /// and browser upload pickers.
  static Future<String> saveToDownloads(ProcessResult result) async {
    if (Platform.isAndroid) {
      final label = await _channel.invokeMethod<String>(
        'saveToDownloads',
        <String, Object>{
          'bytes': result.bytes,
          'fileName': result.suggestedFileName,
          'mimeType': result.format.mimeType,
        },
      );
      if (label != null && label.isNotEmpty) {
        return label;
      }
    }

    // Fallback for non-Android platforms.
    final docs = await getApplicationDocumentsDirectory();
    final target = await _uniqueFile(docs, result.suggestedFileName);
    await target.writeAsBytes(result.bytes, flush: true);
    return target.path;
  }

  /// Opens the native system "Save As" dialog so the user can choose the exact
  /// folder and filename. Returns null if the user cancels.
  static Future<String?> saveWithPicker(ProcessResult result) async {
    if (Platform.isAndroid) {
      return _channel.invokeMethod<String>(
        'saveWithPicker',
        <String, Object>{
          'bytes': result.bytes,
          'fileName': result.suggestedFileName,
          'mimeType': result.format.mimeType,
        },
      );
    }
    return saveToDownloads(result);
  }

  /// Opens the Android Downloads viewer so the user can locate their file instantly.
  static Future<bool> openDownloads() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('openDownloads') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Writes to a temporary file and opens the native share sheet.
  static Future<void> shareResult(ProcessResult result) async {
    final tempDir = await getTemporaryDirectory();
    final tempFile = File('${tempDir.path}/${result.suggestedFileName}');
    await tempFile.writeAsBytes(result.bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(
            tempFile.path,
            mimeType: result.format.mimeType,
            name: result.suggestedFileName,
          ),
        ],
        text:
            'Resized with Exam Photos Resizer (${result.widthPx}×${result.heightPx} px, '
            '${result.fileSizeKb.toStringAsFixed(1)} KB)',
      ),
    );
  }

  static Future<File> _uniqueFile(Directory dir, String fileName) async {
    var candidate = File('${dir.path}/$fileName');
    if (!await candidate.exists()) return candidate;

    final dot = fileName.lastIndexOf('.');
    final base = dot > 0 ? fileName.substring(0, dot) : fileName;
    final ext = dot > 0 ? fileName.substring(dot) : '';
    var i = 1;
    while (await candidate.exists()) {
      candidate = File('${dir.path}/${base}_$i$ext');
      i++;
    }
    return candidate;
  }
}
