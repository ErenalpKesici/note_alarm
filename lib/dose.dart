import 'alarm.dart';

/// A taken (or skipped) dose, as recorded natively (DoseLog.kt).
class Dose {
  const Dose({
    required this.medId,
    required this.medicine,
    required this.dose,
    required this.dueAt,
    required this.at,
    required this.skipped,
  });

  final int medId;
  final String medicine;
  final String dose;

  /// The scheduled time this dose was for; null for a dose that wasn't on the schedule.
  final DateTime? dueAt;

  /// When it was taken or skipped.
  final DateTime at;
  final bool skipped;

  factory Dose.fromJson(Map<String, dynamic> json) => Dose(
    medId: json['medId'] as int,
    medicine: json['medicine'] as String? ?? '',
    dose: json['dose'] as String? ?? '',
    dueAt: json['dueAt'] is int ? DateTime.fromMillisecondsSinceEpoch(json['dueAt'] as int) : null,
    at: DateTime.fromMillisecondsSinceEpoch(json['at'] as int),
    skipped: json['skipped'] as bool? ?? false,
  );
}

/// One dose on today's schedule, and what was done about it.
class PlannedDose {
  const PlannedDose(this.medicine, this.dueAt, this.record);

  final Alarm medicine;
  final DateTime dueAt;

  /// null while it hasn't been taken or skipped.
  final Dose? record;
}

/// Today's doses of every medicine that is on, earliest first.
List<PlannedDose> todaysDoses(List<Alarm> medicines, List<Dose> log) {
  final now = DateTime.now();
  final planned = <PlannedDose>[];
  for (final med in medicines) {
    if (!med.enabled || !med.days.contains(now.weekday)) continue;
    for (final time in med.timesOfDay) {
      final dueAt = DateTime(now.year, now.month, now.day, time ~/ 60, time % 60);
      final record = log.where((d) => d.medId == med.id && d.dueAt == dueAt).lastOrNull;
      planned.add(PlannedDose(med, dueAt, record));
    }
  }
  planned.sort((a, b) {
    final byTime = a.dueAt.compareTo(b.dueAt);
    return byTime != 0 ? byTime : a.medicine.medicine.compareTo(b.medicine.medicine);
  });
  return planned;
}

/// The last time [medId] was taken (skipped doses don't count), or null.
DateTime? lastTaken(int medId, List<Dose> log) => log
    .where((d) => d.medId == medId && !d.skipped)
    .map((d) => d.at)
    .fold<DateTime?>(null, (latest, at) => latest == null || at.isAfter(latest) ? at : latest);
