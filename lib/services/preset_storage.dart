import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/exam_preset.dart';

class PresetStorage {
  static const _customPresetsKey = 'photofit_custom_presets_v1';
  static const _isMalayalamKey = 'photofit_is_malayalam_v1';

  static Future<List<ExamPreset>> loadCustomPresets() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_customPresetsKey) ?? const [];
    final results = <ExamPreset>[];
    for (final entry in raw) {
      try {
        final map = jsonDecode(entry) as Map<String, dynamic>;
        results.add(ExamPreset.fromJson(map));
      } catch (_) {
        // Skip malformed legacy entries.
      }
    }
    return results;
  }

  static Future<void> saveCustomPresets(List<ExamPreset> presets) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = presets.map((p) => jsonEncode(p.toJson())).toList();
    await prefs.setStringList(_customPresetsKey, encoded);
  }

  static Future<bool> loadIsMalayalam() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_isMalayalamKey) ?? false;
  }

  static Future<void> saveIsMalayalam(bool isMl) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_isMalayalamKey, isMl);
  }
}
