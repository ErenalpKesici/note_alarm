import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'alarm.dart';
import 'format.dart';
import 'native.dart';
import 'strings.dart';

/// Creates or edits an alarm. Pops with a message for the list page to show, or null.
class EditPage extends StatefulWidget {
  const EditPage({super.key, this.alarm});

  final Alarm? alarm;

  @override
  State<EditPage> createState() => _EditPageState();
}

class _EditPageState extends State<EditPage> {
  late TimeOfDay _time;
  late DateTime _date;
  late Set<int> _days;
  late final TextEditingController _text;

  /// Until the user picks a date, it follows the time: today if still ahead, otherwise tomorrow.
  bool _datePicked = false;
  bool _saving = false;

  bool get _isNew => widget.alarm == null;

  @override
  void initState() {
    super.initState();
    final a = widget.alarm;
    if (a == null) {
      final next = DateTime.now().add(const Duration(hours: 1));
      _time = TimeOfDay(hour: next.hour, minute: 0);
      _days = {};
    } else {
      _time = TimeOfDay(hour: a.hour, minute: a.minute);
      _days = {...a.days};
      final date = a.date;
      _datePicked = !a.repeating && date != null && _at(date, _time).isAfter(DateTime.now());
      if (_datePicked) _date = date!;
    }
    if (!_datePicked) _date = _autoDate(_time);
    _text = TextEditingController(text: a?.text ?? '');
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  static DateTime _at(DateTime date, TimeOfDay time) =>
      DateTime(date.year, date.month, date.day, time.hour, time.minute);

  static DateTime _autoDate(TimeOfDay time) {
    final today = DateUtils.dateOnly(DateTime.now());
    return _at(today, time).isAfter(DateTime.now()) ? today : DateUtils.addDaysToDate(today, 1);
  }

  bool get _changed {
    final a = widget.alarm;
    if (a == null) return _text.text.trim().isNotEmpty;
    return _text.text != a.text ||
        _time.hour != a.hour ||
        _time.minute != a.minute ||
        !setEquals(_days, a.days) ||
        (_days.isEmpty && (a.date == null || !DateUtils.isSameDay(_date, a.date)));
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked == null) return;
    setState(() {
      _time = picked;
      if (!_datePicked) _date = _autoDate(picked);
    });
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(today) ? today : _date,
      firstDate: today,
      lastDate: DateTime(today.year + 5),
    );
    if (picked == null) return;
    setState(() {
      _date = picked;
      _datePicked = true;
    });
  }

  Future<void> _save() async {
    final once = _days.isEmpty;
    if (once && !_at(_date, _time).isAfter(DateTime.now())) {
      _snack(S.of(context).timePassed);
      return;
    }
    setState(() => _saving = true);
    try {
      final saved = await Native.save(
        Alarm(
          id: widget.alarm?.id ?? 0,
          text: _text.text,
          hour: _time.hour,
          minute: _time.minute,
          date: once ? _date : null,
          days: _days,
        ),
      );
      if (!mounted) return;
      final s = S.of(context);
      final next = saved.nextTrigger;
      Navigator.pop(context, next == null ? s.alarmSaved : s.alarmSet(untilText(context, next)));
    } catch (e) {
      setState(() => _saving = false);
      _snack(S.of(context).couldNotSave(e));
    }
  }

  Future<void> _delete() async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.deleteAlarmQuestion),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(s.delete)),
        ],
      ),
    );
    if (ok != true) return;
    await Native.delete(widget.alarm!.id);
    if (mounted) Navigator.pop(context, s.alarmDeleted);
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

  void _snack(String message) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = S.of(context);
    return PopScope(
      // Long texts are precious: ask before throwing them away.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (!_changed || await _confirmDiscard()) {
          if (context.mounted) Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isNew ? s.newAlarm : s.editAlarm),
          actions: [
            if (!_isNew)
              IconButton(icon: const Icon(Icons.delete_outline), tooltip: s.delete, onPressed: _delete),
            TextButton(onPressed: _saving ? null : _save, child: Text(s.save)),
            const SizedBox(width: 4),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Center(
              child: TextButton(
                onPressed: _pickTime,
                child: Text(
                  formatTime(context, _time.hour, _time.minute),
                  style: theme.textTheme.displayLarge?.copyWith(color: theme.colorScheme.primary),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(s.repeat, style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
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
            const SizedBox(height: 4),
            if (_days.isEmpty)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event),
                title: Text(formatDay(context, _date)),
                subtitle: Text(s.ringsOnce),
                onTap: _pickDate,
              )
            else
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.repeat),
                title: Text(repeatSummary(context, _days)),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: _text,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              minLines: 8,
              maxLines: null,
              decoration: InputDecoration(
                labelText: s.reminderText,
                hintText: s.reminderHint,
                alignLabelWithHint: true,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.alarm_on),
              label: Text(s.save),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            ),
          ],
        ),
      ),
    );
  }
}
