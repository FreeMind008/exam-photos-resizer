import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/exam_preset.dart';
import 'image_processor.dart';

class FileSaver {
  /// Saves processed bytes to a user-accessible PhotoFit folder when permitted,
  /// falling back to the app documents directory.
  static Future<String> saveToDevice(ProcessResult result) async {
    final fileName = result.suggestedFileName;
    final candidates = <Directory>[];

    if (Platform.isAndroid) {
      candidates.add(Directory('/storage/emulated/0/Download/ExamPhotos'));
      final ext = await getExternalStorageDirectory();
      if (ext != null) {
        candidates.add(Directory('${ext.path}/ExamPhotos'));
      }
    }
    final docs = await getApplicationDocumentsDirectory();
    candidates.add(Directory('${docs.path}/ExamPhotos'));

    Object? lastError;
    for (final dir in candidates) {
      try {
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
        final target = await _uniqueFile(dir, fileName);
        await target.writeAsBytes(result.bytes, flush: true);
        return target.path;
      } catch (e) {
        lastError = e;
      }
    }
    throw lastError ?? FileSystemException('Unable to save file');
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
        text: 'Resized with Exam Photos Resizer (${result.widthPx}×${result.heightPx} px, '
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
