import 'package:flutter/material.dart';

import 'alarm.dart';
import 'strings.dart';

String dayName(BuildContext context, int isoDay) => S.of(context).dayNames[isoDay - 1];

String formatTime(BuildContext context, int hour, int minute) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay(hour: hour, minute: minute),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );

String formatDay(BuildContext context, DateTime date) {
  final s = S.of(context);
  final today = DateUtils.dateOnly(DateTime.now());
  if (DateUtils.isSameDay(date, today)) return s.today;
  if (DateUtils.isSameDay(date, DateUtils.addDaysToDate(today, 1))) return s.tomorrow;
  if (DateUtils.isSameDay(date, DateUtils.addDaysToDate(today, -1))) return s.yesterday;
  final text = MaterialLocalizations.of(context).formatMediumDate(date);
  return date.year == today.year ? text : '$text ${date.year}';
}

String repeatSummary(BuildContext context, Set<int> days) {
  final s = S.of(context);
  if (days.length == 7) return s.everyDay;
  if (days.length == 5 && days.every((d) => d <= 5)) return s.weekdays;
  if (days.length == 2 && days.containsAll({6, 7})) return s.weekends;
  return (days.toList()..sort()).map((d) => dayName(context, d)).join(', ');
}

String scheduleSummary(BuildContext context, Alarm alarm) {
  if (alarm.repeating) return repeatSummary(context, alarm.days);
  return alarm.date == null ? S.of(context).once : formatDay(context, alarm.date!);
}

/// "in 2 h 5 min" / "2 sa 5 dk sonra"; minutes are left out once it's a day or more away.
String untilText(BuildContext context, DateTime time) {
  final s = S.of(context);
  final seconds = time.difference(DateTime.now()).inSeconds;
  if (seconds < 60) return s.inLessThanAMinute;
  final minutes = (seconds / 60).ceil();
  final days = minutes ~/ (60 * 24);
  return s.inDuration(days, (minutes ~/ 60) % 24, days > 0 ? 0 : minutes % 60);
}

/// "08:00, 14:00, 20:00".
String timesSummary(BuildContext context, List<int> minutesOfDay) =>
    minutesOfDay.map((m) => formatTime(context, m ~/ 60, m % 60)).join(', ');
