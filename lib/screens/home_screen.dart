import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../data/app_strings.dart';
import '../data/default_presets.dart';
import '../models/exam_preset.dart';
import '../services/image_processor.dart';
import '../services/preset_storage.dart';
import '../services/stamp_renderer.dart';
import '../widgets/result_sheet.dart';
import '../widgets/stamp_dialog.dart';
import 'background_screen.dart';
import 'crop_screen.dart';
import 'presets_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.isMalayalam,
    required this.onToggleLanguage,
  });

  final bool isMalayalam;
  final VoidCallback onToggleLanguage;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ImagePicker _picker = ImagePicker();

  final _widthCtrl = TextEditingController();
  final _heightCtrl = TextEditingController();
  final _dpiCtrl = TextEditingController();
  final _minKbCtrl = TextEditingController();
  final _maxKbCtrl = TextEditingController();

  List<ExamPreset> _customPresets = [];
  late ExamPreset _selectedPreset;
  DimensionUnit _unit = DimensionUnit.px;
  OutputFormat _format = OutputFormat.jpg;
  ColorMode _colorMode = ColorMode.color;

  bool _stampEnabled = false;
  StampConfig _stampConfig = StampConfig(
    name: '',
    dateText: DateFormat('dd-MM-yyyy').format(DateTime.now()),
  );

  Uint8List? _originalBytes;
  Uint8List? _croppedBytes;
  Uint8List? _bgBytes;
  bool _processing = false;

  List<ExamPreset> get _allPresets => [..._customPresets, ...kDefaultPresets];

  @override
  void initState() {
    super.initState();
    _selectedPreset = kDefaultPresets.first; // Kerala PSC Photo by default
    _applyPreset(_selectedPreset, keepPhoto: true);
    _loadCustomPresets();
  }

  @override
  void dispose() {
    _widthCtrl.dispose();
    _heightCtrl.dispose();
    _dpiCtrl.dispose();
    _minKbCtrl.dispose();
    _maxKbCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCustomPresets() async {
    final loaded = await PresetStorage.loadCustomPresets();
    if (!mounted) return;
    setState(() {
      _customPresets = loaded;
    });
  }

  void _applyPreset(ExamPreset preset, {bool keepPhoto = true}) {
    _selectedPreset = preset;
    _widthCtrl.text =
        preset.width % 1 == 0 ? preset.width.toInt().toString() : preset.width.toString();
    _heightCtrl.text = preset.height % 1 == 0
        ? preset.height.toInt().toString()
        : preset.height.toString();
    _unit = preset.unit;
    _dpiCtrl.text = preset.dpi.toString();
    _minKbCtrl.text = preset.minKb > 0 ? preset.minKb.toString() : '';
    _maxKbCtrl.text = preset.maxKb > 0 ? preset.maxKb.toString() : '';
    _format = preset.format;
    _colorMode = preset.colorMode;
    _stampEnabled = preset.requiresNameDate;
    if (!keepPhoto) {
      _originalBytes = null;
      _croppedBytes = null;
      _bgBytes = null;
    } else {
      // Aspect ratio may have changed, reset interactive crop so user doesn't get stretched output.
      _croppedBytes = null;
      _bgBytes = null;
    }
  }

  int get _parsedWidthPx {
    final w = double.tryParse(_widthCtrl.text.trim()) ?? 0;
    final dpi = int.tryParse(_dpiCtrl.text.trim()) ?? 100;
    if (w <= 0) return 0;
    return dimensionToPixels(w, _unit, dpi);
  }

  int get _parsedHeightPx {
    final h = double.tryParse(_heightCtrl.text.trim()) ?? 0;
    final dpi = int.tryParse(_dpiCtrl.text.trim()) ?? 100;
    if (h <= 0) return 0;
    return dimensionToPixels(h, _unit, dpi);
  }

  int get _parsedDpi => int.tryParse(_dpiCtrl.text.trim()) ?? 0;
  int get _parsedMinKb => int.tryParse(_minKbCtrl.text.trim()) ?? 0;
  int get _parsedMaxKb => int.tryParse(_maxKbCtrl.text.trim()) ?? 0;

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source, imageQuality: 100);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _originalBytes = bytes;
        _croppedBytes = null;
        _bgBytes = null;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not pick photo: $e')),
      );
    }
  }

  Future<void> _openCropper() async {
    final src = _originalBytes;
    final s = AppStrings(widget.isMalayalam);
    if (src == null) return;

    final w = _parsedWidthPx;
    final h = _parsedHeightPx;
    if (w <= 0 || h <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.invalidDimensions)),
      );
      return;
    }

    // Reserve space for the Name & Date strip when cropping for stamped photos.
    final hasStampText = _stampEnabled &&
        (_stampConfig.name.trim().isNotEmpty ||
            _stampConfig.dateText.trim().isNotEmpty);
    final stripFraction = (_stampConfig.name.trim().isNotEmpty &&
            _stampConfig.dateText.trim().isNotEmpty)
        ? 0.21
        : 0.14;
    final effectiveHeight = hasStampText ? h * (1 - stripFraction) : h.toDouble();
    final ratio = w / effectiveHeight;

    final cropped = await Navigator.push<Uint8List>(
      context,
      MaterialPageRoute(
        builder: (_) => CropScreen(
          imageBytes: src,
          aspectRatio: ratio,
          strings: s,
        ),
      ),
    );
    if (cropped != null && mounted) {
      setState(() {
        _croppedBytes = cropped;
        _bgBytes = null;
      });
    }
  }

  Future<void> _openBackgroundEditor() async {
    final src = _croppedBytes ?? _originalBytes;
    final s = AppStrings(widget.isMalayalam);
    if (src == null) return;

    final updated = await Navigator.push<Uint8List>(
      context,
      MaterialPageRoute(
        builder: (_) => BackgroundScreen(
          imageBytes: src,
          strings: s,
        ),
      ),
    );
    if (updated != null && mounted) {
      setState(() => _bgBytes = updated);
    }
  }

  Future<void> _editStamp() async {
    final s = AppStrings(widget.isMalayalam);
    final updated = await showDialog<StampConfig>(
      context: context,
      builder: (_) => StampDialog(strings: s, initial: _stampConfig),
    );
    if (updated != null && mounted) {
      setState(() {
        _stampConfig = updated;
        _stampEnabled = true;
      });
    }
  }

  Future<void> _saveCurrentAsPreset() async {
    final s = AppStrings(widget.isMalayalam);
    final w = double.tryParse(_widthCtrl.text.trim()) ?? 0;
    final h = double.tryParse(_heightCtrl.text.trim()) ?? 0;
    final dpi = _parsedDpi;
    if (w <= 0 || h <= 0 || dpi < 36) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.invalidDimensions)),
      );
      return;
    }

    final nameCtrl = TextEditingController();
    final chosenName = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(s.saveAsPreset),
        content: TextField(
          controller: nameCtrl,
          autofocus: true,
          decoration: InputDecoration(
            labelText: s.presetName,
            hintText: 'e.g. College ID Photo',
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, nameCtrl.text.trim()),
            child: Text(s.save),
          ),
        ],
      ),
    );
    nameCtrl.dispose();

    if (chosenName == null || chosenName.isEmpty) return;

    final preset = ExamPreset(
      id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
      nameEn: chosenName,
      nameMl: chosenName,
      category: PresetCategory.custom,
      width: w,
      height: h,
      unit: _unit,
      dpi: dpi,
      minKb: _parsedMinKb,
      maxKb: _parsedMaxKb,
      format: _format,
      colorMode: _colorMode,
      requiresNameDate: _stampEnabled,
      isCustom: true,
    );

    final updated = [preset, ..._customPresets];
    await PresetStorage.saveCustomPresets(updated);
    if (!mounted) return;
    setState(() {
      _customPresets = updated;
      _selectedPreset = preset;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(s.presetSaved)),
    );
  }

  Future<void> _openPresetsManager() async {
    final s = AppStrings(widget.isMalayalam);
    final chosen = await Navigator.push<ExamPreset>(
      context,
      MaterialPageRoute(
        builder: (_) => PresetsScreen(
          strings: s,
          builtInPresets: kDefaultPresets,
          customPresets: _customPresets,
          onDeleteCustom: (id) async {
            final updated = _customPresets.where((p) => p.id != id).toList();
            await PresetStorage.saveCustomPresets(updated);
            if (mounted) {
              setState(() {
                _customPresets = updated;
                if (_selectedPreset.id == id) {
                  _applyPreset(kDefaultPresets.first);
                }
              });
            }
          },
        ),
      ),
    );
    if (chosen != null && mounted) {
      setState(() => _applyPreset(chosen));
    }
  }

  Future<void> _convert() async {
    final s = AppStrings(widget.isMalayalam);
    final activeBytes = _bgBytes ?? _croppedBytes ?? _originalBytes;
    if (activeBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.pickPhotoFirst)),
      );
      return;
    }

    final w = _parsedWidthPx;
    final h = _parsedHeightPx;
    final dpi = _parsedDpi;
    if (w <= 0 || h <= 0 || dpi < 36) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.invalidDimensions)),
      );
      return;
    }

    setState(() => _processing = true);
    try {
      var inputBytes = activeBytes;
      var preCropped = _croppedBytes != null;

      if (_stampEnabled &&
          (_stampConfig.name.trim().isNotEmpty ||
              _stampConfig.dateText.trim().isNotEmpty)) {
        inputBytes = await StampRenderer.applyNameDateStamp(
          sourceImageBytes: activeBytes,
          targetWidthPx: w,
          targetHeightPx: h,
          name: _stampConfig.name,
          dateText: _stampConfig.dateText,
          uppercase: _stampConfig.uppercase,
        );
        preCropped = true;
      }

      final result = await ImageProcessor.process(
        ProcessRequest(
          sourceBytes: inputBytes,
          targetWidthPx: w,
          targetHeightPx: h,
          dpi: dpi,
          minKb: _parsedMinKb,
          maxKb: _parsedMaxKb,
          format: _format,
          colorMode: _colorMode,
          baseName: _selectedPreset.id,
          isPreCropped: preCropped,
        ),
      );

      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => ResultSheet(result: result, strings: s),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  IconData _categoryIcon(PresetCategory cat) {
    switch (cat) {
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

  String _summaryLine() {
    final w = _parsedWidthPx;
    final h = _parsedHeightPx;
    final dpi = _parsedDpi;
    final kbPart = _parsedMaxKb > 0
        ? (_parsedMinKb > 0 ? '$_parsedMinKb–$_parsedMaxKb KB' : '≤ $_parsedMaxKb KB')
        : 'Auto KB';
    return '$w×$h px • $dpi DPI • $kbPart • ${_format.label}';
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(widget.isMalayalam);
    final activeBytes = _bgBytes ?? _croppedBytes ?? _originalBytes;
    final presetNote = _selectedPreset.localizedNote(widget.isMalayalam);
    final targetW = _parsedWidthPx;
    final targetH = _parsedHeightPx;
    final aspect = (targetW > 0 && targetH > 0) ? (targetW / targetH) : 0.75;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.appTitle,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
            ),
            Text(
              s.appSubtitle,
              style: TextStyle(fontSize: 11.5, color: Colors.teal.shade800),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: s.managePresets,
            icon: const Icon(Icons.bookmarks_outlined),
            onPressed: _openPresetsManager,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ActionChip(
              avatar: const Icon(Icons.translate, size: 15),
              label: Text(
                widget.isMalayalam ? 'EN' : 'മല',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
              ),
              onPressed: widget.onToggleLanguage,
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
        children: [
          // Privacy banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.teal.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.teal.shade100),
            ),
            child: Row(
              children: [
                Icon(Icons.shield_outlined, color: Colors.teal.shade800, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${s.offlineBadge} — ${s.privacyHint}',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Colors.teal.shade900,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // STEP 1: Exam Preset Dropdown
          _SectionCard(
            title: s.step1Preset,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _allPresets.any((p) => p.id == _selectedPreset.id)
                      ? _selectedPreset.id
                      : _allPresets.first.id,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: s.presetDropdownLabel,
                    border: const OutlineInputBorder(),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 14,
                    ),
                  ),
                  items: _allPresets
                      .map(
                        (p) => DropdownMenuItem<String>(
                          value: p.id,
                          child: Row(
                            children: [
                              Icon(
                                _categoryIcon(p.category),
                                size: 18,
                                color: Colors.teal.shade700,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  p.localizedName(widget.isMalayalam),
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 14),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (id) {
                    if (id == null) return;
                    final found = _allPresets.firstWhere((p) => p.id == id);
                    setState(() => _applyPreset(found));
                  },
                ),
                const SizedBox(height: 10),
                if (presetNote.isNotEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F6F5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      presetNote,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade800,
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
                Text(
                  s.verifyNotice,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // STEP 2: Pick & Preview Photo
          _SectionCard(
            title: s.step2Photo,
            child: Column(
              children: [
                if (activeBytes == null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF6F9F8),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.teal.withValues(alpha: 0.25),
                        style: BorderStyle.solid,
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.add_photo_alternate_outlined,
                          size: 46,
                          color: Colors.teal.shade600,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          s.pickPhotoHint,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.grey.shade700,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Column(
                    children: [
                      Center(
                        child: Container(
                          constraints: const BoxConstraints(maxHeight: 220),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: Colors.teal.shade300,
                              width: 1.5,
                            ),
                            color: Colors.white,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8.5),
                            child: AspectRatio(
                              aspectRatio: aspect.clamp(0.3, 4.0),
                              child: Column(
                                children: [
                                  Expanded(
                                    child: Image.memory(
                                      activeBytes,
                                      width: double.infinity,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  if (_stampEnabled &&
                                      (_stampConfig.name.isNotEmpty ||
                                          _stampConfig.dateText.isNotEmpty))
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 4,
                                      ),
                                      decoration: const BoxDecoration(
                                        color: Colors.white,
                                        border: Border(
                                          top: BorderSide(
                                            color: Colors.black87,
                                            width: 1,
                                          ),
                                        ),
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (_stampConfig.name.isNotEmpty)
                                            Text(
                                              _stampConfig.uppercase
                                                  ? _stampConfig.name.toUpperCase()
                                                  : _stampConfig.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 9,
                                                fontWeight: FontWeight.w800,
                                                color: Colors.black,
                                                height: 1.1,
                                              ),
                                            ),
                                          if (_stampConfig.dateText.isNotEmpty)
                                            Text(
                                              _stampConfig.dateText,
                                              maxLines: 1,
                                              style: const TextStyle(
                                                fontSize: 8.5,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.black,
                                                height: 1.1,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _openCropper,
                            icon: Icon(
                              _croppedBytes != null
                                  ? Icons.check_circle
                                  : Icons.crop,
                              size: 18,
                            ),
                            label: Text(
                              _croppedBytes != null
                                  ? '${s.cropAndZoom} (${s.cropApplied})'
                                  : s.cropAndZoom,
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _openBackgroundEditor,
                            icon: Icon(
                              _bgBytes != null
                                  ? Icons.check_circle
                                  : Icons.auto_fix_high,
                              size: 18,
                            ),
                            label: Text(
                              _bgBytes != null ? s.bgApplied : s.bgCorrect,
                            ),
                          ),
                          if (_croppedBytes != null || _bgBytes != null)
                            TextButton.icon(
                              onPressed: () {
                                setState(() {
                                  _croppedBytes = null;
                                  _bgBytes = null;
                                });
                              },
                              icon: const Icon(Icons.restore, size: 17),
                              label: Text(s.resetPhotoEdits),
                            ),
                        ],
                      ),
                    ],
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () => _pickImage(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: Text(s.gallery),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () => _pickImage(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: Text(s.camera),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // STEP 3: Editable Dimensions, DPI, KB, Format, Color & Name/Date Stamp
          _SectionCard(
            title: s.step3Criteria,
            trailing: TextButton.icon(
              onPressed: _saveCurrentAsPreset,
              icon: const Icon(Icons.bookmark_add_outlined, size: 17),
              label: Text(
                s.saveAsPreset,
                style: const TextStyle(fontSize: 12),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _widthCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: s.width,
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _heightCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: s.height,
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<DimensionUnit>(
                        initialValue: _unit,
                        decoration: InputDecoration(
                          labelText: s.unit,
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: DimensionUnit.values
                            .map(
                              (u) => DropdownMenuItem(
                                value: u,
                                child: Text(u.label),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _unit = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _dpiCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: s.dpi,
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _minKbCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: s.minKb,
                          hintText: '0',
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _maxKbCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: s.maxKb,
                          hintText: '30',
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [100, 150, 200, 300, 600]
                      .map(
                        (d) => ChoiceChip(
                          label: Text('$d DPI', style: const TextStyle(fontSize: 11)),
                          selected: _parsedDpi == d,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => setState(() => _dpiCtrl.text = '$d'),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 14),
                Text(
                  s.outputFormat,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<OutputFormat>(
                    segments: const [
                      ButtonSegment(
                        value: OutputFormat.jpg,
                        label: Text('JPG'),
                        icon: Icon(Icons.image_outlined, size: 17),
                      ),
                      ButtonSegment(
                        value: OutputFormat.png,
                        label: Text('PNG'),
                        icon: Icon(Icons.photo_outlined, size: 17),
                      ),
                      ButtonSegment(
                        value: OutputFormat.pdf,
                        label: Text('PDF'),
                        icon: Icon(Icons.picture_as_pdf_outlined, size: 17),
                      ),
                    ],
                    selected: {_format},
                    onSelectionChanged: (sel) =>
                        setState(() => _format = sel.first),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  s.colorMode,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ColorMode>(
                    segments: [
                      ButtonSegment(
                        value: ColorMode.color,
                        label: Text(s.color, style: const TextStyle(fontSize: 12)),
                      ),
                      ButtonSegment(
                        value: ColorMode.grayscale,
                        label: Text(s.grayscale, style: const TextStyle(fontSize: 12)),
                      ),
                      ButtonSegment(
                        value: ColorMode.blackWhite,
                        label: Text(s.blackWhite, style: const TextStyle(fontSize: 12)),
                      ),
                    ],
                    selected: {_colorMode},
                    onSelectionChanged: (sel) =>
                        setState(() => _colorMode = sel.first),
                  ),
                ),
                const Divider(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  s.nameDateStamp,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                              if (_selectedPreset.requiresNameDate) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.amber.shade100,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    s.requiredTag,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.amber.shade900,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _stampEnabled &&
                                    (_stampConfig.name.isNotEmpty ||
                                        _stampConfig.dateText.isNotEmpty)
                                ? '${_stampConfig.name.isEmpty ? "—" : _stampConfig.name}  •  ${_stampConfig.dateText}'
                                : s.nameDateHint,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_stampEnabled)
                      TextButton(
                        onPressed: _editStamp,
                        child: Text(s.editStamp),
                      ),
                    Switch(
                      value: _stampEnabled,
                      onChanged: (v) {
                        setState(() => _stampEnabled = v);
                        if (v && _stampConfig.name.isEmpty) {
                          _editStamp();
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 12,
                offset: const Offset(0, -3),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _summaryLine(),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.teal.shade800,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton.icon(
                  onPressed: _processing ? null : _convert,
                  icon: _processing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.auto_fix_high_rounded),
                  label: Text(
                    _processing ? s.processing : s.convertButton,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}
