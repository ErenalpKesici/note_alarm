/// Mirror of the native Alarm (android/app/src/main/kotlin/.../Alarm.kt).
/// The native side owns storage and scheduling, so alarms keep working when Flutter isn't running.
class Alarm {
  const Alarm({
    this.id = 0,
    required this.text,
    required this.hour,
    required this.minute,
    this.date,
    this.days = const {},
    this.enabled = true,
    this.snoozedUntil,
    this.nextTrigger,
    this.medicine = '',
    this.dose = '',
    this.extraTimes = const [],
  });

  /// 0 for an alarm that hasn't been saved yet.
  final int id;
  final String text;
  final int hour;
  final int minute;

  /// Day of a one-time alarm; ignored when [days] is not empty.
  final DateTime? date;

  /// ISO weekdays (DateTime.monday = 1 ... DateTime.sunday = 7). Empty means it rings once.
  final Set<int> days;
  final bool enabled;
  final DateTime? snoozedUntil;

  /// When it rings next, as computed natively; null if it won't ring again.
  final DateTime? nextTrigger;

  /// Medicine name; empty for a plain alarm. A medicine's [text] holds its notes ("with food").
  final String medicine;
  final String dose;

  /// More times of day (minutes after midnight) on top of [hour]:[minute].
  final List<int> extraTimes;

  bool get repeating => days.isNotEmpty;
  bool get isMedicine => medicine.trim().isNotEmpty;

  /// Every time of day it rings at, in minutes after midnight, earliest first.
  List<int> get timesOfDay => {hour * 60 + minute, ...extraTimes}.toList()..sort();

  factory Alarm.fromJson(Map<String, dynamic> json) => Alarm(
    id: json['id'] as int,
    text: json['text'] as String? ?? '',
    hour: json['hour'] as int,
    minute: json['minute'] as int,
    date: _parseDate(json['date'] as String?),
    days: {...((json['days'] as List?) ?? const []).cast<int>()},
    enabled: json['enabled'] as bool? ?? true,
    snoozedUntil: _fromMillis(json['snoozedUntil']),
    nextTrigger: _fromMillis(json['nextTrigger']),
    medicine: json['medicine'] as String? ?? '',
    dose: json['dose'] as String? ?? '',
    extraTimes: ((json['extraTimes'] as List?) ?? const []).cast<int>(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    'hour': hour,
    'minute': minute,
    'date': repeating || date == null ? null : _formatDate(date!),
    'days': days.toList()..sort(),
    'enabled': enabled,
    'snoozedUntil': snoozedUntil?.millisecondsSinceEpoch,
    'medicine': medicine,
    'dose': dose,
    'extraTimes': extraTimes,
  };

  static DateTime? _fromMillis(Object? value) =>
      value is int ? DateTime.fromMillisecondsSinceEpoch(value) : null;

  static DateTime? _parseDate(String? value) {
    final parts = value?.split('-').map(int.tryParse).toList();
    if (parts == null || parts.length != 3 || parts.contains(null)) return null;
    return DateTime(parts[0]!, parts[1]!, parts[2]!);
  }

  static String _formatDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
