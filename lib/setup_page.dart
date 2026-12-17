import 'package:flutter/material.dart';

import 'native.dart';
import 'strings.dart';

/// What the phone allows; read from MainActivity.kt.
class SetupStatus {
  SetupStatus(this._raw);

  final Map<String, dynamic> _raw;

  static Future<SetupStatus> load() async => SetupStatus(await Native.status());

  int get sdk => _raw['sdk'] as int? ?? 0;
  String get _manufacturer => _raw['manufacturer'] as String? ?? '';
  String get _brand => _raw['brand'] as String? ?? '';
  bool get notifications => _raw['notifications'] == true;
  bool get fullScreen => _raw['fullScreen'] == true;
  bool get overlay => _raw['overlay'] == true;
  bool get battery => _raw['battery'] == true;
  bool get exactAlarm => _raw['exactAlarm'] == true;
  bool get alarmVolumeOn => (_raw['alarmVolume'] as int? ?? 1) > 0;
  bool? get miuiLockScreen => _raw['miuiLockScreen'] as bool?;
  bool? get miuiBackgroundStart => _raw['miuiBackgroundStart'] as bool?;

  /// Whether the phone let the app start by itself after the last restart; null = not known yet.
  bool? get startsAfterRestart => _raw['startsAfterRestart'] as bool?;

  bool get isXiaomi => _manufacturer == 'xiaomi' || {'redmi', 'poco'}.contains(_brand);
  bool get isRealmeFamily => {'realme', 'oppo', 'oneplus'}.contains(_manufacturer);

  /// Settings we can read that are known to be wrong.
  int get issueCount => [
    notifications,
    fullScreen,
    overlay,
    battery,
    exactAlarm,
    alarmVolumeOn,
    miuiLockScreen ?? true,
    miuiBackgroundStart ?? true,
    startsAfterRestart ?? true,
  ].where((ok) => !ok).length;
}

class SetupPage extends StatefulWidget {
  const SetupPage({super.key});

  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> with WidgetsBindingObserver {
  SetupStatus? _status;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reload();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Coming back from a settings screen: show what changed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _reload();
  }

  Future<void> _reload() async {
    final status = await SetupStatus.load();
    if (mounted) setState(() => _status = status);
  }

  Future<void> _test(int seconds) async {
    await Native.test(seconds);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(S.of(context).testStarted(seconds))));
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final status = _status;
    return Scaffold(
      appBar: AppBar(title: Text(s.setup)),
      body: status == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 32),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
                  child: Text(s.setupIntro, style: Theme.of(context).textTheme.bodyMedium),
                ),
                _SetupItem(
                  ok: status.notifications,
                  title: s.notificationsTitle,
                  body: s.notificationsBody,
                  onFix: () async {
                    if (!await Native.requestNotifications()) await Native.open('notifications');
                    _reload();
                  },
                ),
                if (status.sdk >= 34)
                  _SetupItem(
                    ok: status.fullScreen,
                    title: s.fullScreenTitle,
                    body: s.fullScreenBody,
                    onFix: () => Native.open('fullScreen'),
                  ),
                _SetupItem(
                  ok: status.overlay,
                  title: s.overlayTitle,
                  body: s.overlayBody,
                  onFix: () => Native.open('overlay'),
                ),
                _SetupItem(
                  ok: status.battery,
                  title: s.batteryTitle,
                  body: s.batteryBody,
                  onFix: () => Native.open('battery'),
                ),
                _SetupItem(
                  ok: status.startsAfterRestart,
                  title: s.restartTitle,
                  body: switch (status.startsAfterRestart) {
                    true => s.restartOk,
                    false => s.restartBlocked,
                    null => s.restartUnknown,
                  },
                  onFix: () => Native.open(status.isXiaomi ? 'xiaomiAutostart' : 'appInfo'),
                ),
                if (!status.exactAlarm)
                  _SetupItem(
                    ok: false,
                    title: s.exactAlarmTitle,
                    body: s.exactAlarmBody,
                    onFix: () => Native.open('exactAlarm'),
                  ),
                _SetupItem(
                  ok: status.alarmVolumeOn,
                  title: s.volumeTitle,
                  body: status.alarmVolumeOn ? s.volumeOn : s.volumeOff,
                  onFix: () => Native.open('sound'),
                ),
                if (status.isXiaomi) ...[
                  _SetupItem(
                    ok: status.miuiLockScreen,
                    title: s.xiaomiLockScreenTitle,
                    body: s.xiaomiLockScreenBody,
                    onFix: () => Native.open('xiaomiPermissions'),
                  ),
                  _SetupItem(
                    ok: status.miuiBackgroundStart,
                    title: s.xiaomiPopupTitle,
                    body: s.xiaomiPopupBody,
                    onFix: () => Native.open('xiaomiPermissions'),
                  ),
                  _SetupItem(
                    ok: null,
                    title: s.xiaomiAutostartTitle,
                    body: s.xiaomiAutostartBody,
                    onFix: () => Native.open('xiaomiAutostart'),
                  ),
                ],
                if (status.isRealmeFamily)
                  _SetupItem(
                    ok: null,
                    title: s.realmeTitle,
                    body: s.realmeBody,
                    onFix: () => Native.open('appInfo'),
                  ),
                _SetupItem(ok: null, title: s.recentsTitle, body: s.recentsBody),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.testTitle, style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 6),
                        Text(s.testBody),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton(onPressed: () => _test(10), child: Text(s.ringIn10s)),
                            OutlinedButton(onPressed: () => _test(60), child: Text(s.ringIn1min)),
                          ],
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

class _SetupItem extends StatelessWidget {
  const _SetupItem({required this.ok, required this.title, required this.body, this.onFix});

  /// null = can't be read on this phone; the user has to check it.
  final bool? ok;
  final String title;
  final String body;
  final VoidCallback? onFix;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final colors = Theme.of(context).colorScheme;
    final (icon, color) = switch (ok) {
      true => (Icons.check_circle, Colors.green),
      false => (Icons.error, colors.error),
      null => (Icons.help_outline, colors.onSurfaceVariant),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text(body, style: Theme.of(context).textTheme.bodySmall),
                  if (ok == null)
                    Text(
                      s.checkYourself,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: colors.primary),
                    ),
                ],
              ),
            ),
            if (onFix != null && ok != true) ...[
              const SizedBox(width: 8),
              ok == false
                  ? FilledButton.tonal(onPressed: onFix, child: Text(s.fix))
                  : TextButton(onPressed: onFix, child: Text(s.open)),
            ],
          ],
        ),
      ),
    );
  }
}
