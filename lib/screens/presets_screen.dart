import 'package:flutter/material.dart';

import '../data/app_strings.dart';
import '../models/exam_preset.dart';

class PresetsScreen extends StatelessWidget {
  const PresetsScreen({
    super.key,
    required this.strings,
    required this.builtInPresets,
    required this.customPresets,
    required this.onDeleteCustom,
  });

  final AppStrings strings;
  final List<ExamPreset> builtInPresets;
  final List<ExamPreset> customPresets;
  final Future<void> Function(String id) onDeleteCustom;

  @override
  Widget build(BuildContext context) {
    final s = strings;
    return Scaffold(
      appBar: AppBar(title: Text(s.managePresets)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            s.customPresets,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (customPresets.isEmpty)
            Card(
              elevation: 0,
              color: Colors.grey.shade100,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  s.noCustomPresets,
                  style: TextStyle(color: Colors.grey.shade700),
                ),
              ),
            )
          else
            ...customPresets.map(
              (p) => _PresetTile(
                preset: p,
                isMl: s.isMl,
                onTap: () => Navigator.pop(context, p),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                  onPressed: () async {
                    await onDeleteCustom(p.id);
                    if (context.mounted) {
                      Navigator.pop(context);
                    }
                  },
                ),
              ),
            ),
          const SizedBox(height: 20),
          Text(
            s.builtInPresets,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ...builtInPresets.map(
            (p) => _PresetTile(
              preset: p,
              isMl: s.isMl,
              onTap: () => Navigator.pop(context, p),
            ),
          ),
        ],
      ),
    );
  }
}

class _PresetTile extends StatelessWidget {
  const _PresetTile({
    required this.preset,
    required this.isMl,
    required this.onTap,
    this.trailing,
  });

  final ExamPreset preset;
  final bool isMl;
  final VoidCallback onTap;
  final Widget? trailing;

  IconData _icon() {
    switch (preset.category) {
      case PresetCategory.photo:
        return Icons.badge_outlined;
      case PresetCategory.signature:
        return Icons.draw_outlined;
      case PresetCategory.thumb:
        return Icons.fingerprint;
      case PresetCategory.document:
        return Icons.description_outlined;
      case PresetCategory.custom:
        return Icons.tune;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.teal.shade50,
          foregroundColor: Colors.teal.shade800,
          child: Icon(_icon(), size: 20),
        ),
        title: Text(
          preset.localizedName(isMl),
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        subtitle: Text(
          '${preset.dimensionSummary} • ${preset.dpi} DPI • ${preset.sizeSummary} • ${preset.format.label}',
          style: const TextStyle(fontSize: 12),
        ),
        trailing: trailing ?? const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
