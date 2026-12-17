import 'package:flutter/material.dart';

import 'alarm.dart';
import 'format.dart';
import 'history_page.dart';
import 'native.dart';
import 'strings.dart';

/// Creates or edits a medicine. Pops with a message for the list page to show, or null.
class MedicineEditPage extends StatefulWidget {
  const MedicineEditPage({super.key, this.medicine});

  final Alarm? medicine;

  @override
  State<MedicineEditPage> createState() => _MedicineEditPageState();
}

class _MedicineEditPageState extends State<MedicineEditPage> {
  late final TextEditingController _name;
  late final TextEditingController _dose;
  late final TextEditingController _notes;

  /// Minutes after midnight, earliest first.
  late List<int> _times;
  late Set<int> _days;
  late bool _enabled;
  late final String _initial;
  bool _saving = false;

  bool get _isNew => widget.medicine == null;

  @override
  void initState() {
    super.initState();
    final m = widget.medicine;
    _name = TextEditingController(text: m?.medicine ?? '');
    _dose = TextEditingController(text: m?.dose ?? '');
    _notes = TextEditingController(text: m?.text ?? '');
    _times = m?.timesOfDay ?? [8 * 60];
    _days = m == null ? {1, 2, 3, 4, 5, 6, 7} : {...m.days};
    _enabled = m?.enabled ?? true;
    _initial = _snapshot();
  }

  @override
  void dispose() {
    _name.dispose();
    _dose.dispose();
    _notes.dispose();
    super.dispose();
  }

  String _snapshot() =>
      [_name.text, _dose.text, _notes.text, _times.join(','), (_days.toList()..sort()).join(','), _enabled].join('|');

  bool get _changed => _snapshot() != _initial;

  /// Changes the time at [index], or adds one when [index] is null.
  Future<void> _pickTime(int? index) async {
    final current = index == null ? (_times.isEmpty ? 8 * 60 : (_times.last + 4 * 60) % (24 * 60)) : _times[index];
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked == null) return;
    setState(() {
      final minutes = picked.hour * 60 + picked.minute;
      if (index != null) _times.removeAt(index);
      _times = ({..._times, minutes}.toList()..sort());
    });
  }

  Future<void> _save() async {
    final s = S.of(context);
    final problem = _name.text.trim().isEmpty ? s.nameRequired : (_days.isEmpty ? s.pickADay : null);
    if (problem != null) {
      _snack(problem);
      return;
    }
    setState(() => _saving = true);
    try {
      final saved = await Native.save(
        Alarm(
          id: widget.medicine?.id ?? 0,
          text: _notes.text,
          hour: _times.first ~/ 60,
          minute: _times.first % 60,
          days: _days,
          enabled: _enabled,
          medicine: _name.text.trim(),
          dose: _dose.text.trim(),
          extraTimes: _times.skip(1).toList(),
        ),
      );
      if (!mounted) return;
      final next = saved.nextTrigger;
      Navigator.pop(context, next == null ? s.medicineSaved : s.medicineSet(untilText(context, next)));
    } catch (e) {
      setState(() => _saving = false);
      _snack(s.couldNotSave(e));
    }
  }

  Future<void> _delete() async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.deleteMedicineQuestion),
        content: Text(s.deleteMedicineBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(s.delete)),
        ],
      ),
    );
    if (ok != true) return;
    await Native.delete(widget.medicine!.id);
    if (mounted) Navigator.pop(context, s.medicineDeleted);
  }

  Future<bool> _confirmDiscard() async {
    final s = S.of(context);
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(s.discardQuestion),
            content: Text(s.discardBody),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s.keepEditing)),
              TextButton(onPressed: () => Navigator.pop(context, true), child: Text(s.discard)),
            ],
          ),
        ) ??
        false;
  }

  void _snack(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = S.of(context);
    final big = theme.textTheme.titleLarge;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (!_changed || await _confirmDiscard()) {
          if (context.mounted) Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isNew ? s.newMedicine : s.editMedicine),
          actions: [
            if (!_isNew) ...[
              IconButton(
                icon: const Icon(Icons.history),
                tooltip: s.history,
                onPressed: () =>
                    Navigator.push(context, MaterialPageRoute(builder: (_) => HistoryPage(medicine: widget.medicine))),
              ),
              IconButton(icon: const Icon(Icons.delete_outline), tooltip: s.delete, onPressed: _delete),
            ],
            TextButton(onPressed: _saving ? null : _save, child: Text(s.save)),
            const SizedBox(width: 4),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            TextField(
              controller: _name,
              style: big,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: s.medicineName,
                hintText: s.medicineNameHint,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _dose,
              style: big,
              decoration: InputDecoration(
                labelText: s.doseLabel,
                hintText: s.doseHint,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            Text(s.timesLabel, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, time) in _times.indexed)
                  InputChip(
                    label: Text(formatTime(context, time ~/ 60, time % 60), style: big),
                    onPressed: () => _pickTime(i),
                    onDeleted: _times.length > 1 ? () => setState(() => _times.removeAt(i)) : null,
                    deleteButtonTooltipMessage: s.remove,
                  ),
                ActionChip(
                  avatar: const Icon(Icons.add),
                  label: Text(s.addTime, style: theme.textTheme.titleMedium),
                  onPressed: () => _pickTime(null),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(s.daysLabel, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var d = 1; d <= 7; d++)
                  FilterChip(
                    label: Text(dayName(context, d)),
                    selected: _days.contains(d),
                    onSelected: (on) => setState(() => on ? _days.add(d) : _days.remove(d)),
                  ),
              ],
            ),
            if (_days.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(repeatSummary(context, _days), style: theme.textTheme.bodyMedium),
              ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.remindMe, style: theme.textTheme.titleMedium),
              subtitle: Text(s.remindMeBody),
              value: _enabled,
              onChanged: (on) => setState(() => _enabled = on),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notes,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              minLines: 3,
              maxLines: null,
              decoration: InputDecoration(
                labelText: s.notesLabel,
                hintText: s.notesHint,
                alignLabelWithHint: true,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.check),
              label: Text(s.save),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            ),
          ],
        ),
      ),
    );
  }
}
