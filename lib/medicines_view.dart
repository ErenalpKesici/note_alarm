import 'package:flutter/material.dart';

import 'alarm.dart';
import 'dose.dart';
import 'format.dart';
import 'native.dart';
import 'strings.dart';

/// Green that reads well on both light and dark backgrounds.
Color takenColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? Colors.green.shade300 : Colors.green.shade700;

/// The Medicines tab: today's doses to tick off, then every medicine.
class MedicinesView extends StatelessWidget {
  const MedicinesView({
    super.key,
    required this.medicines,
    required this.doses,
    required this.header,
    required this.onEdit,
    required this.onChanged,
  });

  final List<Alarm> medicines;
  final List<Dose> doses;

  /// Shown above everything (the settings banner).
  final List<Widget> header;
  final ValueChanged<Alarm> onEdit;

  /// Called after a dose was recorded or removed, to reload.
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final today = todaysDoses(medicines, doses);
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
      children: [
        ...header,
        if (medicines.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 96),
            child: Center(
              child: Text(s.noMedicines, textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
            ),
          )
        else ...[
          _SectionTitle(s.todaysMedicines),
          if (today.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(s.nothingToday, style: theme.textTheme.bodyLarge),
            ),
          for (final planned in today) _DoseTile(planned: planned, onChanged: onChanged),
          const SizedBox(height: 12),
          _SectionTitle(s.myMedicines),
          for (final med in medicines)
            _MedicineCard(medicine: med, lastTaken: lastTaken(med.id, doses), onTap: () => onEdit(med)),
        ],
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
    child: Text(text, style: Theme.of(context).textTheme.titleLarge),
  );
}

/// One dose on today's list, with a big "I took it" button until it is taken.
class _DoseTile extends StatelessWidget {
  const _DoseTile({required this.planned, required this.onChanged});

  final PlannedDose planned;
  final Future<void> Function() onChanged;

  Future<void> _record(BuildContext context, {required bool skipped}) async {
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final med = planned.medicine;
    await Native.logDose(med.id, planned.dueAt, skipped: skipped);
    await onChanged();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(skipped ? s.markedSkipped(med.medicine) : s.markedTaken(med.medicine)),
          action: SnackBarAction(
            label: s.undo,
            onPressed: () async {
              await Native.unlogDose(
                Dose(medId: med.id, medicine: '', dose: '', dueAt: planned.dueAt, at: DateTime.now(), skipped: skipped),
              );
              await onChanged();
            },
          ),
        ),
      );
  }

  Future<void> _undo(BuildContext context, Dose record) async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.undoDoseQuestion),
        content: Text(s.undoDoseBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(s.remove)),
        ],
      ),
    );
    if (ok != true) return;
    await Native.unlogDose(record);
    await onChanged();
  }

  /// Tapping a dose that isn't recorded yet offers both choices.
  Future<void> _choose(BuildContext context) async {
    final s = S.of(context);
    final skipped = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.check_circle, color: takenColor(context), size: 32),
              title: Text(s.tookIt, style: Theme.of(context).textTheme.titleLarge),
              onTap: () => Navigator.pop(context, false),
            ),
            ListTile(
              leading: const Icon(Icons.remove_circle_outline, size: 32),
              title: Text(s.skipDose, style: Theme.of(context).textTheme.titleMedium),
              onTap: () => Navigator.pop(context, true),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (skipped != null && context.mounted) await _record(context, skipped: skipped);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final green = takenColor(context);
    final med = planned.medicine;
    final record = planned.record;
    final taken = record != null && !record.skipped;
    final overdue = record == null && planned.dueAt.isBefore(DateTime.now());

    final (String status, Color statusColor) = switch (record) {
      Dose(skipped: false, :final at) => (s.takenAt(formatTime(context, at.hour, at.minute)), green),
      Dose(skipped: true, :final at) => (
        s.skippedAt(formatTime(context, at.hour, at.minute)),
        theme.colorScheme.onSurfaceVariant,
      ),
      null when overdue => (s.notTakenYet, theme.colorScheme.error),
      null => (untilText(context, planned.dueAt), theme.colorScheme.onSurfaceVariant),
    };

    return Card(
      color: taken ? green.withValues(alpha: 0.12) : null,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => record != null ? _undo(context, record) : _choose(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(
            children: [
              Text(
                formatTime(context, planned.dueAt.hour, planned.dueAt.minute),
                style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(med.medicine, style: theme.textTheme.titleLarge),
                    if (med.dose.trim().isNotEmpty) Text(med.dose, style: theme.textTheme.bodyLarge),
                    const SizedBox(height: 2),
                    Text(status, style: theme.textTheme.bodyLarge?.copyWith(color: statusColor)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (taken)
                Icon(Icons.check_circle, color: green, size: 44)
              else if (record != null)
                Icon(Icons.remove_circle_outline, color: theme.colorScheme.onSurfaceVariant, size: 40)
              else
                FilledButton(
                  onPressed: () => _record(context, skipped: false),
                  style: FilledButton.styleFrom(
                    backgroundColor: overdue ? green : null,
                    minimumSize: const Size(0, 56),
                    textStyle: theme.textTheme.titleMedium,
                  ),
                  child: Text(s.tookIt),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MedicineCard extends StatelessWidget {
  const _MedicineCard({required this.medicine, required this.lastTaken, required this.onTap});

  final Alarm medicine;
  final DateTime? lastTaken;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final last = lastTaken;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.medication, size: 32, color: medicine.enabled ? theme.colorScheme.primary : muted),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(medicine.medicine, style: theme.textTheme.titleLarge),
                    if (medicine.dose.trim().isNotEmpty) Text(medicine.dose, style: theme.textTheme.bodyLarge),
                    const SizedBox(height: 4),
                    Text(
                      '${timesSummary(context, medicine.timesOfDay)} · ${repeatSummary(context, medicine.days)}',
                      style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                    ),
                    Text(
                      last == null
                          ? s.noDosesYet
                          : s.lastTaken('${formatDay(context, last)} ${formatTime(context, last.hour, last.minute)}'),
                      style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                    ),
                    if (!medicine.enabled)
                      Text(s.remindersOff, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.error)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
