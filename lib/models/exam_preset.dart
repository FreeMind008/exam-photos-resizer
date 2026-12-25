import 'dart:math' as math;

enum DimensionUnit { px, cm, mm, inch }

enum OutputFormat { jpg, png, pdf }

enum ColorMode { color, grayscale, blackWhite }

enum PresetCategory { photo, signature, thumb, document, custom }

extension DimensionUnitX on DimensionUnit {
  String get label {
    switch (this) {
      case DimensionUnit.px:
        return 'px';
      case DimensionUnit.cm:
        return 'cm';
      case DimensionUnit.mm:
        return 'mm';
      case DimensionUnit.inch:
        return 'in';
    }
  }

  static DimensionUnit fromName(String? value) {
    return DimensionUnit.values.firstWhere(
      (e) => e.name == value,
      orElse: () => DimensionUnit.px,
    );
  }
}

extension OutputFormatX on OutputFormat {
  String get label => name.toUpperCase();
  String get extension => this == OutputFormat.jpg ? 'jpg' : name;
  String get mimeType {
    switch (this) {
      case OutputFormat.jpg:
        return 'image/jpeg';
      case OutputFormat.png:
        return 'image/png';
      case OutputFormat.pdf:
        return 'application/pdf';
    }
  }

  static OutputFormat fromName(String? value) {
    return OutputFormat.values.firstWhere(
      (e) => e.name == value,
      orElse: () => OutputFormat.jpg,
    );
  }
}

extension ColorModeX on ColorMode {
  static ColorMode fromName(String? value) {
    return ColorMode.values.firstWhere(
      (e) => e.name == value,
      orElse: () => ColorMode.color,
    );
  }
}

extension PresetCategoryX on PresetCategory {
  static PresetCategory fromName(String? value) {
    return PresetCategory.values.firstWhere(
      (e) => e.name == value,
      orElse: () => PresetCategory.photo,
    );
  }
}

/// Converts a physical or pixel dimension into integer pixels at [dpi].
int dimensionToPixels(double value, DimensionUnit unit, int dpi) {
  final safeDpi = math.max(36, dpi);
  final double rawPx;
  switch (unit) {
    case DimensionUnit.px:
      rawPx = value;
      break;
    case DimensionUnit.inch:
      rawPx = value * safeDpi;
      break;
    case DimensionUnit.cm:
      rawPx = (value / 2.54) * safeDpi;
      break;
    case DimensionUnit.mm:
      rawPx = (value / 25.4) * safeDpi;
      break;
  }
  return math.max(16, rawPx.round());
}

class ExamPreset {
  const ExamPreset({
    required this.id,
    required this.nameEn,
    required this.nameMl,
    required this.category,
    required this.width,
    required this.height,
    required this.unit,
    required this.dpi,
    this.minKb = 0,
    required this.maxKb,
    this.format = OutputFormat.jpg,
    this.colorMode = ColorMode.color,
    this.requiresNameDate = false,
    this.noteEn = '',
    this.noteMl = '',
    this.isCustom = false,
  });

  final String id;
  final String nameEn;
  final String nameMl;
  final PresetCategory category;
  final double width;
  final double height;
  final DimensionUnit unit;
  final int dpi;
  final int minKb;
  final int maxKb;
  final OutputFormat format;
  final ColorMode colorMode;
  final bool requiresNameDate;
  final String noteEn;
  final String noteMl;
  final bool isCustom;

  int get widthPx => dimensionToPixels(width, unit, dpi);
  int get heightPx => dimensionToPixels(height, unit, dpi);
  double get aspectRatio => widthPx / heightPx;

  String localizedName(bool isMalayalam) =>
      (isMalayalam && nameMl.isNotEmpty) ? nameMl : nameEn;

  String localizedNote(bool isMalayalam) =>
      (isMalayalam && noteMl.isNotEmpty) ? noteMl : noteEn;

  String get dimensionSummary {
    final fmtW = width % 1 == 0 ? width.toInt().toString() : width.toString();
    final fmtH =
        height % 1 == 0 ? height.toInt().toString() : height.toString();
    if (unit == DimensionUnit.px) {
      return '$widthPx × $heightPx px';
    }
    return '$fmtW × $fmtH ${unit.label} ($widthPx × $heightPx px)';
  }

  String get sizeSummary {
    if (maxKb <= 0 && minKb <= 0) return 'No limit';
    if (minKb > 0 && maxKb > 0) return '$minKb–$maxKb KB';
    if (maxKb > 0) return '≤ $maxKb KB';
    return '≥ $minKb KB';
  }

  ExamPreset copyWith({
    String? id,
    String? nameEn,
    String? nameMl,
    PresetCategory? category,
    double? width,
    double? height,
    DimensionUnit? unit,
    int? dpi,
    int? minKb,
    int? maxKb,
    OutputFormat? format,
    ColorMode? colorMode,
    bool? requiresNameDate,
    String? noteEn,
    String? noteMl,
    bool? isCustom,
  }) {
    return ExamPreset(
      id: id ?? this.id,
      nameEn: nameEn ?? this.nameEn,
      nameMl: nameMl ?? this.nameMl,
      category: category ?? this.category,
      width: width ?? this.width,
      height: height ?? this.height,
      unit: unit ?? this.unit,
      dpi: dpi ?? this.dpi,
      minKb: minKb ?? this.minKb,
      maxKb: maxKb ?? this.maxKb,
      format: format ?? this.format,
      colorMode: colorMode ?? this.colorMode,
      requiresNameDate: requiresNameDate ?? this.requiresNameDate,
      noteEn: noteEn ?? this.noteEn,
      noteMl: noteMl ?? this.noteMl,
      isCustom: isCustom ?? this.isCustom,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'nameEn': nameEn,
        'nameMl': nameMl,
        'category': category.name,
        'width': width,
        'height': height,
        'unit': unit.name,
        'dpi': dpi,
        'minKb': minKb,
        'maxKb': maxKb,
        'format': format.name,
        'colorMode': colorMode.name,
        'requiresNameDate': requiresNameDate,
        'noteEn': noteEn,
        'noteMl': noteMl,
        'isCustom': isCustom,
      };

  factory ExamPreset.fromJson(Map<String, dynamic> json) => ExamPreset(
        id: json['id'] as String? ?? 'custom_${DateTime.now().millisecondsSinceEpoch}',
        nameEn: json['nameEn'] as String? ?? 'Custom Preset',
        nameMl: json['nameMl'] as String? ?? '',
        category: PresetCategoryX.fromName(json['category'] as String?),
        width: (json['width'] as num?)?.toDouble() ?? 300,
        height: (json['height'] as num?)?.toDouble() ?? 400,
        unit: DimensionUnitX.fromName(json['unit'] as String?),
        dpi: (json['dpi'] as num?)?.toInt() ?? 200,
        minKb: (json['minKb'] as num?)?.toInt() ?? 0,
        maxKb: (json['maxKb'] as num?)?.toInt() ?? 100,
        format: OutputFormatX.fromName(json['format'] as String?),
        colorMode: ColorModeX.fromName(json['colorMode'] as String?),
        requiresNameDate: json['requiresNameDate'] as bool? ?? false,
        noteEn: json['noteEn'] as String? ?? '',
        noteMl: json['noteMl'] as String? ?? '',
        isCustom: json['isCustom'] as bool? ?? true,
      );
}
