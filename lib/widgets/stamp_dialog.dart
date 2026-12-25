import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/app_strings.dart';

class StampConfig {
  const StampConfig({
    required this.name,
    required this.dateText,
    this.uppercase = true,
  });

  final String name;
  final String dateText;
  final bool uppercase;
}

class StampDialog extends StatefulWidget {
  const StampDialog({
    super.key,
    required this.strings,
    required this.initial,
  });

  final AppStrings strings;
  final StampConfig initial;

  @override
  State<StampDialog> createState() => _StampDialogState();
}

class _StampDialogState extends State<StampDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _dateCtrl;
  late bool _uppercase;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initial.name);
    _dateCtrl = TextEditingController(
      text: widget.initial.dateText.isNotEmpty
          ? widget.initial.dateText
          : DateFormat('dd-MM-yyyy').format(DateTime.now()),
    );
    _uppercase = widget.initial.uppercase;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _dateCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year + 1),
    );
    if (picked != null) {
      setState(() {
        _dateCtrl.text = DateFormat('dd-MM-yyyy').format(picked);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    return AlertDialog(
      title: Text(s.nameDateStamp),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: s.fullName,
                hintText: 'e.g. ARJUN K P',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _dateCtrl,
              decoration: InputDecoration(
                labelText: s.photoDate,
                hintText: 'DD-MM-YYYY',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.calendar_today),
                  onPressed: _pickDate,
                ),
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.uppercase),
              value: _uppercase,
              onChanged: (v) => setState(() => _uppercase = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            StampConfig(
              name: _nameCtrl.text.trim(),
              dateText: _dateCtrl.text.trim(),
              uppercase: _uppercase,
            ),
          ),
          child: Text(s.save),
        ),
      ],
    );
  }
}
