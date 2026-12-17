import 'dart:async';

import 'package:flutter/material.dart';

import 'alarm.dart';
import 'dose.dart';
import 'edit_page.dart';
import 'format.dart';
import 'history_page.dart';
import 'medicine_edit_page.dart';
import 'medicines_view.dart';
import 'native.dart';
import 'setup_page.dart';
import 'strings.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  /// Plain alarms; medicines are in [_medicines].
  List<Alarm> _alarms = [];
  List<Alarm> _medicines = [];
  List<Dose> _doses = [];
  SetupStatus? _status;
  bool _loading = true;

  /// 0 = Medicines, 1 = Alarms.
  int _tab = 0;
  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Keeps "rings in ..." current.
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    _firstLoad();
  }

  @override
  void dispose() {
    _ticker.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Alarms change while the app is in the background (they ring, get snoozed or dismissed).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _firstLoad() async {
    await _load();
    // Someone who only uses plain alarms lands on them.
    if (mounted && _medicines.isEmpty && _alarms.isNotEmpty) setState(() => _tab = 1);
    if (_status != null && !_status!.notifications) {
      await Native.requestNotifications();
      await _load();
    }
  }

  Future<void> _load() async {
    final all = await Native.list();
    final doses = await Native.doses();
    final status = await SetupStatus.load();
    final alarms = all.where((a) => !a.isMedicine).toList()..sort(_compare);
    final medicines = all.where((a) => a.isMedicine).toList()
      ..sort((a, b) {
        final byTime = a.timesOfDay.first.compareTo(b.timesOfDay.first);
        return byTime != 0 ? byTime : a.medicine.toLowerCase().compareTo(b.medicine.toLowerCase());
      });
    if (!mounted) return;
    setState(() {
      _alarms = alarms;
      _medicines = medicines;
      _doses = doses;
      _status = status;
      _loading = false;
    });
  }

  /// Soonest first; alarms that won't ring go last, by time of day.
  static int _compare(Alarm a, Alarm b) {
    final at = a.nextTrigger, bt = b.nextTrigger;
    if (at != null && bt != null) return at.compareTo(bt);
    if (at != null) return -1;
    if (bt != null) return 1;
    return (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute);
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _edit(Alarm? alarm) async {
    final message = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => EditPage(alarm: alarm)),
    );
    await _load();
    if (message != null && mounted) _snack(message);
  }

  Future<void> _editMedicine(Alarm? medicine) async {
    final message = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => MedicineEditPage(medicine: medicine)),
    );
    await _load();
    if (message != null && mounted) _snack(message);
  }

  Future<void> _openHistory() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const HistoryPage()));
    await _load();
  }

  Future<void> _openSetup() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const SetupPage()));
    await _load();
  }

  Future<void> _toggle(Alarm alarm, bool enabled) async {
    final updated = await Native.setEnabled(alarm.id, enabled);
    await _load();
    final next = updated?.nextTrigger;
    if (!enabled || next == null || !mounted) return;
    _snack(S.of(context).alarmSet(untilText(context, next)));
  }

  Future<bool> _confirmDelete() async {
    final s = S.of(context);
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(s.deleteAlarmQuestion),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s.cancel)),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(s.delete)),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _pickLanguage() async {
    final s = S.of(context);
    final current = await Native.getLanguage();
    if (!mounted) return;
    final picked = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(s.language),
        children: [
          for (final (code, label) in [('', s.phoneLanguage), ('en', 'English'), ('tr', 'Türkçe')])
            _Choice(label: label, selected: code == current, onPressed: () => Navigator.pop(context, code)),
        ],
      ),
    );
    if (picked != null && picked != current) await Native.setLanguage(picked);
  }

  Future<void> _pickSnooze() async {
    final s = S.of(context);
    final current = await Native.getSnoozeMinutes();
    if (!mounted) return;
    final picked = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(s.snoozeLength),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(s.snoozeLengthHint, style: Theme.of(context).textTheme.bodySmall),
          ),
          for (final minutes in const [5, 10, 15, 30, 60, 120, 180])
            _Choice(
              label: s.duration(minutes),
              selected: minutes == current,
              onPressed: () => Navigator.pop(context, minutes),
            ),
        ],
      ),
    );
    if (picked == null || picked == current) return;
    await Native.setSnoozeMinutes(picked);
    if (mounted) _snack(s.snoozeSetTo(s.duration(picked)));
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final issues = _status?.issueCount ?? 0;
    return Scaffold(
      appBar: AppBar(
        title: Text(s.appName),
        actions: [
          if (_tab == 0) IconButton(tooltip: s.history, onPressed: _openHistory, icon: const Icon(Icons.history)),
          IconButton(tooltip: s.snoozeLength, onPressed: _pickSnooze, icon: const Icon(Icons.snooze)),
          // The per-app language needs Android 13+.
          if ((_status?.sdk ?? 0) >= 33)
            IconButton(tooltip: s.language, onPressed: _pickLanguage, icon: const Icon(Icons.translate)),
          IconButton(
            tooltip: s.setup,
            onPressed: _openSetup,
            icon: Badge(
              isLabelVisible: issues > 0,
              label: Text('$issues'),
              child: const Icon(Icons.tune),
            ),
          ),
        ],
      ),
      floatingActionButton: _tab == 0
          ? FloatingActionButton.extended(
              onPressed: () => _editMedicine(null),
              icon: const Icon(Icons.medication),
              label: Text(s.addMedicine),
            )
          : FloatingActionButton.extended(
              onPressed: () => _edit(null),
              icon: const Icon(Icons.add_alarm),
              label: Text(s.newAlarm),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.medication_outlined),
            selectedIcon: const Icon(Icons.medication),
            label: s.medicines,
          ),
          NavigationDestination(
            icon: const Icon(Icons.alarm_outlined),
            selectedIcon: const Icon(Icons.alarm),
            label: s.alarms,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _tab == 0
          ? MedicinesView(
              medicines: _medicines,
              doses: _doses,
              header: [if (issues > 0) _IssueBanner(count: issues, onTap: _openSetup)],
              onEdit: _editMedicine,
              onChanged: _load,
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
              children: [
                if (issues > 0) _IssueBanner(count: issues, onTap: _openSetup),
                if (_alarms.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 96),
                    child: Center(child: Text(s.noAlarms, textAlign: TextAlign.center)),
                  ),
                for (final alarm in _alarms)
                  Dismissible(
                    key: ValueKey(alarm.id),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 24),
                      child: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
                    ),
                    confirmDismiss: (_) => _confirmDelete(),
                    onDismissed: (_) async {
                      setState(() => _alarms.remove(alarm));
                      await Native.delete(alarm.id);
                      _load();
                    },
                    child: _AlarmCard(
                      alarm: alarm,
                      onTap: () => _edit(alarm),
                      onToggle: (on) => _toggle(alarm, on),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// One option in a picker dialog, with a check mark on the current one.
class _Choice extends StatelessWidget {
  const _Choice({required this.label, required this.selected, required this.onPressed});

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SimpleDialogOption(
    onPressed: onPressed,
    child: Row(
      children: [
        Expanded(child: Text(label)),
        if (selected) const Icon(Icons.check),
      ],
    ),
  );
}

class _IssueBanner extends StatelessWidget {
  const _IssueBanner({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: colors.errorContainer,
      child: ListTile(
        leading: Icon(Icons.warning_amber_rounded, color: colors.onErrorContainer),
        title: Text(
          s.settingsNeedAttention(count),
          style: TextStyle(color: colors.onErrorContainer),
        ),
        subtitle: Text(
          s.tapToFix,
          style: TextStyle(color: colors.onErrorContainer),
        ),
        onTap: onTap,
      ),
    );
  }
}

class _AlarmCard extends StatelessWidget {
  const _AlarmCard({required this.alarm, required this.onTap, required this.onToggle});

  final Alarm alarm;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggle;

  String _subtitle(BuildContext context) {
    final s = S.of(context);
    final snoozed = alarm.snoozedUntil;
    final next = alarm.nextTrigger;
    return [
      scheduleSummary(context, alarm),
      if (alarm.enabled && snoozed != null && snoozed.isAfter(DateTime.now()))
        s.snoozedUntil(formatTime(context, snoozed.hour, snoozed.minute))
      else if (alarm.enabled && next != null)
        untilText(context, next)
      else if (!alarm.enabled)
        s.off,
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.45);
    final text = alarm.text.trim();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formatTime(context, alarm.hour, alarm.minute),
                          style: theme.textTheme.displaySmall?.copyWith(color: alarm.enabled ? null : muted),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _subtitle(context),
                          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  Switch(value: alarm.enabled, onChanged: onToggle),
                ],
              ),
              if (text.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  text,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge?.copyWith(color: alarm.enabled ? null : muted),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
