import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/app_strings.dart';
import '../services/background_corrector.dart';

Uint8List _runBgWorker(Map<String, Object?> args) {
  return BackgroundCorrector.apply(
    BackgroundRequest(
      sourceBytes: args['bytes'] as Uint8List,
      mode: BackgroundMode.values[args['mode'] as int],
      tolerance: args['tolerance'] as double,
      softEdges: args['softEdges'] as bool,
      seedNormX: args['seedX'] as double?,
      seedNormY: args['seedY'] as double?,
      maxDimension: args['maxDim'] as int,
    ),
  );
}

class BackgroundScreen extends StatefulWidget {
  const BackgroundScreen({
    super.key,
    required this.imageBytes,
    required this.strings,
  });

  final Uint8List imageBytes;
  final AppStrings strings;

  @override
  State<BackgroundScreen> createState() => _BackgroundScreenState();
}

class _BackgroundScreenState extends State<BackgroundScreen> {
  BackgroundMode _mode = BackgroundMode.white;
  double _tolerance = 36;
  bool _softEdges = true;
  double? _seedX;
  double? _seedY;

  Uint8List? _previewBytes;
  bool _updating = false;
  bool _applying = false;
  bool _showOriginal = false;
  int _jobToken = 0;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _schedulePreview();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _schedulePreview({bool immediate = false}) {
    _debounce?.cancel();
    if (immediate) {
      _generatePreview();
    } else {
      _debounce = Timer(const Duration(milliseconds: 140), _generatePreview);
    }
  }

  Future<void> _generatePreview() async {
    final token = ++_jobToken;
    if (_mode == BackgroundMode.original) {
      if (mounted) {
        setState(() {
          _previewBytes = widget.imageBytes;
          _updating = false;
        });
      }
      return;
    }

    if (mounted) setState(() => _updating = true);
    try {
      final result = await compute(_runBgWorker, <String, Object?>{
        'bytes': widget.imageBytes,
        'mode': _mode.index,
        'tolerance': _tolerance,
        'softEdges': _softEdges,
        'seedX': _seedX,
        'seedY': _seedY,
        'maxDim': 460,
      });
      if (!mounted || token != _jobToken) return;
      setState(() {
        _previewBytes = result;
        _updating = false;
      });
    } catch (_) {
      if (!mounted || token != _jobToken) return;
      setState(() => _updating = false);
    }
  }

  Future<void> _applyFullRes() async {
    if (_mode == BackgroundMode.original) {
      Navigator.pop(context, widget.imageBytes);
      return;
    }
    setState(() => _applying = true);
    try {
      final result = await compute(_runBgWorker, <String, Object?>{
        'bytes': widget.imageBytes,
        'mode': _mode.index,
        'tolerance': _tolerance,
        'softEdges': _softEdges,
        'seedX': _seedX,
        'seedY': _seedY,
        'maxDim': 1600,
      });
      if (mounted) Navigator.pop(context, result);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Background correction failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _applying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final shownBytes =
        _showOriginal ? widget.imageBytes : (_previewBytes ?? widget.imageBytes);

    return Scaffold(
      backgroundColor: const Color(0xFF101817),
      appBar: AppBar(
        backgroundColor: const Color(0xFF101817),
        foregroundColor: Colors.white,
        title: Text(s.bgTitle),
        actions: [
          if (_seedX != null && _seedY != null)
            TextButton(
              onPressed: () {
                setState(() {
                  _seedX = null;
                  _seedY = null;
                });
                _schedulePreview(immediate: true);
              },
              child: Text(
                s.bgResetSeed,
                style: const TextStyle(color: Colors.tealAccent, fontSize: 12),
              ),
            ),
          GestureDetector(
            onTapDown: (_) => setState(() => _showOriginal = true),
            onTapUp: (_) => setState(() => _showOriginal = false),
            onTapCancel: () => setState(() => _showOriginal = false),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _showOriginal ? Icons.visibility : Icons.compare,
                      size: 20,
                      color: Colors.tealAccent,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            child: Text(
              _showOriginal ? s.bgOriginal : s.bgTapHint,
              style: const TextStyle(color: Colors.white70, fontSize: 12.5),
              textAlign: TextAlign.center,
            ),
          ),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        GestureDetector(
                          onTapUp: (details) {
                            final box = context.findRenderObject() as RenderBox?;
                            if (box == null) return;
                            final local = details.localPosition;
                            final nx = (local.dx / box.size.width).clamp(0.0, 1.0);
                            final ny = (local.dy / box.size.height).clamp(0.0, 1.0);
                            setState(() {
                              _seedX = nx;
                              _seedY = ny;
                              if (_mode == BackgroundMode.original) {
                                _mode = BackgroundMode.white;
                              }
                            });
                            _schedulePreview(immediate: true);
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.2),
                              ),
                              color: Colors.white,
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(11),
                              child: Image.memory(
                                shownBytes,
                                fit: BoxFit.contain,
                                gaplessPlayback: true,
                              ),
                            ),
                          ),
                        ),
                        if (_updating)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.tealAccent,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  s.bgProcessing,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            decoration: const BoxDecoration(
              color: Color(0xFF192423),
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _BgChoiceChip(
                          label: s.bgWhite,
                          swatch: Colors.white,
                          selected: _mode == BackgroundMode.white,
                          onTap: () {
                            setState(() => _mode = BackgroundMode.white);
                            _schedulePreview(immediate: true);
                          },
                        ),
                        const SizedBox(width: 8),
                        _BgChoiceChip(
                          label: s.bgBrighten,
                          swatch: const Color(0xFFFFFBEB),
                          icon: Icons.wb_sunny_outlined,
                          selected: _mode == BackgroundMode.brighten,
                          onTap: () {
                            setState(() => _mode = BackgroundMode.brighten);
                            _schedulePreview(immediate: true);
                          },
                        ),
                        const SizedBox(width: 8),
                        _BgChoiceChip(
                          label: s.bgLightBlue,
                          swatch: const Color(0xFFD6E8F8),
                          selected: _mode == BackgroundMode.lightBlue,
                          onTap: () {
                            setState(() => _mode = BackgroundMode.lightBlue);
                            _schedulePreview(immediate: true);
                          },
                        ),
                        const SizedBox(width: 8),
                        _BgChoiceChip(
                          label: s.bgLightGrey,
                          swatch: const Color(0xFFE5E7EB),
                          selected: _mode == BackgroundMode.lightGrey,
                          onTap: () {
                            setState(() => _mode = BackgroundMode.lightGrey);
                            _schedulePreview(immediate: true);
                          },
                        ),
                        const SizedBox(width: 8),
                        _BgChoiceChip(
                          label: s.bgOriginal,
                          swatch: Colors.transparent,
                          icon: Icons.block,
                          selected: _mode == BackgroundMode.original,
                          onTap: () {
                            setState(() => _mode = BackgroundMode.original);
                            _schedulePreview(immediate: true);
                          },
                        ),
                      ],
                    ),
                  ),
                  if (_mode != BackgroundMode.original) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Text(
                          s.bgStrength,
                          style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                        ),
                        Expanded(
                          child: Slider(
                            value: _tolerance,
                            min: 12,
                            max: 75,
                            activeColor: Colors.tealAccent,
                            onChanged: (v) {
                              setState(() => _tolerance = v);
                              _schedulePreview();
                            },
                          ),
                        ),
                        SizedBox(
                          width: 30,
                          child: Text(
                            _tolerance.round().toString(),
                            textAlign: TextAlign.end,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_mode != BackgroundMode.brighten)
                      Row(
                        children: [
                          Text(
                            s.bgEdgeSoft,
                            style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                          ),
                          const Spacer(),
                          Switch(
                            value: _softEdges,
                            activeThumbColor: Colors.tealAccent,
                            onChanged: (v) {
                              setState(() => _softEdges = v);
                              _schedulePreview(immediate: true);
                            },
                          ),
                        ],
                      ),
                  ],
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: _applying ? null : _applyFullRes,
                      icon: _applying
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.auto_fix_high),
                      label: Text(s.bgApply),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BgChoiceChip extends StatelessWidget {
  const _BgChoiceChip({
    required this.label,
    required this.swatch,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final Color swatch;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? Colors.teal.shade700 : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: selected ? Colors.tealAccent : Colors.white24,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: swatch,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.black26),
              ),
              child: icon != null
                  ? Icon(icon, size: 11, color: Colors.black87)
                  : null,
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
