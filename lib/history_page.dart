import 'package:flutter/material.dart';

import 'alarm.dart';
import 'dose.dart';
import 'format.dart';
import 'medicines_view.dart';
import 'native.dart';
import 'strings.dart';

/// Every taken or skipped dose, newest first, by day. Only [medicine]'s when it is given.
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key, this.medicine});

  final Alarm? medicine;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  List<Dose>? _doses;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final medId = widget.medicine?.id;
    final doses = (await Native.doses()).where((d) => medId == null || d.medId == medId).toList().reversed.toList();
    if (mounted) setState(() => _doses = doses);
  }

  Future<void> _remove(Dose dose) async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.removeEntryQuestion),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(s.remove)),
        ],
      ),
    );
    if (ok != true) return;
    await Native.unlogDose(dose);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final doses = _doses;
    final name = widget.medicine?.medicine;
    return Scaffold(
      appBar: AppBar(title: Text(name == null ? s.history : '${s.history} · $name')),
      body: switch (doses) {
        null => const Center(child: CircularProgressIndicator()),
        [] => Center(
          child: Text(s.noHistory, textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
        ),
        _ => ListView(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 32),
          children: [
            for (final (i, dose) in doses.indexed) ...[
              if (i == 0 || !DateUtils.isSameDay(doses[i - 1].at, dose.at))
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
                  child: Text(formatDay(context, dose.at), style: theme.textTheme.titleLarge),
                ),
              _HistoryTile(dose: dose, onLongPress: () => _remove(dose)),
            ],
          ],
        ),
      },
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.dose, required this.onLongPress});

  final Dose dose;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final time = formatTime(context, dose.at.hour, dose.at.minute);
    final due = dose.dueAt;
    final title = [dose.medicine, dose.dose].where((t) => t.trim().isNotEmpty).join(' · ');
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
        leading: dose.skipped
            ? Icon(Icons.remove_circle_outline, size: 36, color: theme.colorScheme.onSurfaceVariant)
            : Icon(Icons.check_circle, size: 36, color: takenColor(context)),
        title: Text(title, style: theme.textTheme.titleMedium),
        subtitle: Text(
          [
            dose.skipped ? s.skippedAt(time) : s.takenAt(time),
            due == null ? s.extraDose : s.forDose(formatTime(context, due.hour, due.minute)),
          ].join(' · '),
          style: theme.textTheme.bodyLarge,
        ),
        onLongPress: onLongPress,
      ),
    );
  }
}
