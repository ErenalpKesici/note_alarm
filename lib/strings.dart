import 'package:flutter/widgets.dart';

/// Every text the app shows: English here, Turkish in [_Turkish].
/// The language follows the phone, or the app language picked in the app.
/// The ring screen and notifications are native: see android/app/src/main/res/values*/strings.xml.
class S {
  const S();

  static S of(BuildContext context) =>
      Localizations.localeOf(context).languageCode == 'tr' ? const _Turkish() : const S();

  // General
  String get appName => 'Note Alarm';
  String get cancel => 'Cancel';
  String get delete => 'Delete';
  String get save => 'Save';
  String get deleteAlarmQuestion => 'Delete this alarm?';

  // Days and durations
  List<String> get dayNames => const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  String get today => 'Today';
  String get tomorrow => 'Tomorrow';
  String get yesterday => 'Yesterday';
  String get everyDay => 'Every day';
  String get weekdays => 'Weekdays';
  String get weekends => 'Weekends';
  String get once => 'Once';
  String get inLessThanAMinute => 'in less than a minute';
  String inDuration(int days, int hours, int minutes) => 'in ${[
    if (days > 0) '$days d',
    if (hours > 0) '$hours h',
    if (minutes > 0) '$minutes min',
  ].join(' ')}';

  // Alarm list
  String get setup => 'Setup';
  String get language => 'Language';
  String get phoneLanguage => 'Phone language';
  String get newAlarm => 'New alarm';
  String get noAlarms => 'No alarms yet.\nTap "New alarm" to add one.';
  String alarmSet(String until) => 'Alarm set. It rings $until.';
  String snoozedUntil(String time) => 'Snoozed until $time';
  String get off => 'Off';
  String settingsNeedAttention(int count) =>
      count == 1 ? '1 setting needs attention' : '$count settings need attention';
  String get tapToFix => 'Alarms might not come to the front. Tap to fix.';
  String get snoozeLength => 'Snooze length';
  String get snoozeLengthHint =>
      'The Snooze button uses this. When an alarm rings you can also pick another length there.';
  String duration(int minutes) =>
      minutes >= 60 && minutes % 60 == 0 ? '${minutes ~/ 60} h' : '$minutes min';
  String snoozeSetTo(String length) => 'Snooze set to $length';

  // Editor
  String get editAlarm => 'Edit alarm';
  String get repeat => 'Repeat';
  String get ringsOnce => 'Rings once. Tap to pick another day.';
  String get reminderText => 'Reminder text';
  String get reminderHint => 'Write as much as you need. The whole text is shown when the alarm rings.';
  String get timePassed => 'That time has already passed. Pick a later time or another day.';
  String get alarmSaved => 'Alarm saved';
  String get alarmDeleted => 'Alarm deleted';
  String couldNotSave(Object error) => 'Could not save: $error';
  String get discardQuestion => 'Discard changes?';
  String get discardBody => 'What you wrote here will be lost.';
  String get keepEditing => 'Keep editing';
  String get discard => 'Discard';

  // Setup
  String get setupIntro =>
      'Android and phone makers block alarms in several ways. '
      'Turn everything here on so the alarm always comes to the front.';
  String get checkYourself => 'Check this yourself';
  String get fix => 'Fix';
  String get open => 'Open';
  String get notificationsTitle => 'Notifications';
  String get notificationsBody => 'Needed for the alarm to ring at all.';
  String get fullScreenTitle => 'Full-screen alarms';
  String get fullScreenBody =>
      'Lets the alarm take over the screen when the phone is locked or the screen is off.';
  String get overlayTitle => 'Display over other apps';
  String get overlayBody =>
      'Lets the alarm jump in front of the app you are using. '
      'Without it you only get a banner while you use the phone.';
  String get batteryTitle => 'No battery restrictions';
  String get batteryBody => 'Stops Android from delaying or blocking alarms to save battery.';
  String get restartTitle => 'Starts after a restart';
  String get restartOk => 'After the last restart $appName started by itself and set your alarms again.';
  String get restartBlocked =>
      'After the last restart the phone did not let $appName start, so alarms stayed off until '
      'you opened the app. Turn on auto launch / Autostart, then restart the phone and check here again.';
  String get restartUnknown =>
      'Restart the phone, wait 5 minutes, then come back here to check that $appName started by itself.';
  String get exactAlarmTitle => 'Alarms & reminders';
  String get exactAlarmBody => 'Needed to ring at the exact minute.';
  String get volumeTitle => 'Alarm volume';
  String get volumeOn => 'Alarm volume is on.';
  String get volumeOff => 'Your alarm volume is at 0, so you would not hear the alarm.';
  String get xiaomiLockScreenTitle => 'Show on lock screen (Xiaomi)';
  String get xiaomiLockScreenBody => 'Under "Other permissions", allow "Show on Lock screen".';
  String get xiaomiPopupTitle => 'Pop-up windows (Xiaomi)';
  String get xiaomiPopupBody =>
      'Under "Other permissions", allow "Display pop-up windows while running in the background".';
  String get xiaomiAutostartTitle => 'Autostart (Xiaomi)';
  String get xiaomiAutostartBody =>
      'Turn on Autostart for $appName. Also check App info → Battery saver → "No restrictions".';
  String get realmeTitle => 'Auto launch & background (realme)';
  String get realmeBody =>
      'In App info → Battery usage, turn on all three: "Allow auto launch", '
      '"Allow foreground activity" and "Allow background activity". '
      'Auto launch is what lets alarms come back after a restart.';
  String get recentsTitle => 'Lock the app in Recents';
  String get recentsBody =>
      'Open Recents and lock $appName (long-press or pull down its card), so "clear all" does not '
      'close it. Never use "Force stop": Android then cancels its alarms until you open the app again.';
  String get testTitle => 'Test it';
  String get testBody =>
      'Start a test, then lock the phone or switch to another app. '
      'The alarm should come to the front with the whole text.';
  String get ringIn10s => 'Ring in 10 s';
  String get ringIn1min => 'Ring in 1 min';
  String testStarted(int seconds) =>
      'Test alarm rings in ${seconds < 60 ? '$seconds seconds' : '1 minute'}. '
      'Lock the phone or open another app now.';

  // Medicines
  String get medicines => 'Medicines';
  String get alarms => 'Alarms';
  String get history => 'History';
  String get addMedicine => 'Add medicine';
  String get noMedicines => 'No medicines yet.\nTap "Add medicine" to add one.';
  String get todaysMedicines => "Today's medicines";
  String get nothingToday => 'No medicines to take today.';
  String get myMedicines => 'My medicines';
  String get tookIt => 'I took it';
  String get skipDose => 'Skip this dose';
  String takenAt(String time) => 'Taken at $time';
  String skippedAt(String time) => 'Skipped at $time';
  String get notTakenYet => 'Not taken yet';
  String markedTaken(String name) => 'Marked as taken: $name';
  String markedSkipped(String name) => 'Skipped: $name';
  String get undo => 'Undo';
  String get undoDoseQuestion => 'Mark as not taken?';
  String get undoDoseBody => 'The record for this dose will be removed.';
  String get removeEntryQuestion => 'Remove this entry?';
  String get remove => 'Remove';
  String lastTaken(String when) => 'Last taken: $when';
  String get noDosesYet => 'No doses recorded yet';
  String get remindersOff => 'Reminders off';
  String get noHistory => 'Nothing recorded yet.\nDoses you mark as taken show up here.';
  String forDose(String time) => 'for the $time dose';
  String get extraDose => 'extra dose';
  String get newMedicine => 'New medicine';
  String get editMedicine => 'Edit medicine';
  String get medicineName => 'Medicine name';
  String get medicineNameHint => 'e.g. Aspirin';
  String get doseLabel => 'Dose';
  String get doseHint => 'e.g. 1 pill, 10 drops';
  String get timesLabel => 'Times';
  String get addTime => 'Add a time';
  String get daysLabel => 'Days';
  String get notesLabel => 'Notes (optional)';
  String get notesHint => 'e.g. Take with food. Shown when the reminder rings.';
  String get remindMe => 'Remind me';
  String get remindMeBody => 'Rings like an alarm at each time';
  String get nameRequired => 'Enter the name of the medicine.';
  String get pickADay => 'Pick at least one day.';
  String medicineSet(String until) => 'Saved. Next reminder $until.';
  String get medicineSaved => 'Medicine saved';
  String get deleteMedicineQuestion => 'Delete this medicine?';
  String get deleteMedicineBody => 'Its reminders stop. Its history is kept.';
  String get medicineDeleted => 'Medicine deleted';
}

class _Turkish extends S {
  const _Turkish();

  // General
  @override
  String get appName => 'Not Alarmı';
  @override
  String get cancel => 'İptal';
  @override
  String get delete => 'Sil';
  @override
  String get save => 'Kaydet';
  @override
  String get deleteAlarmQuestion => 'Bu alarm silinsin mi?';

  // Days and durations
  @override
  List<String> get dayNames => const ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
  @override
  String get today => 'Bugün';
  @override
  String get tomorrow => 'Yarın';
  @override
  String get yesterday => 'Dün';
  @override
  String get everyDay => 'Her gün';
  @override
  String get weekdays => 'Hafta içi';
  @override
  String get weekends => 'Hafta sonu';
  @override
  String get once => 'Bir kez';
  @override
  String get inLessThanAMinute => '1 dakika içinde';
  @override
  String inDuration(int days, int hours, int minutes) => '${[
    if (days > 0) '$days g',
    if (hours > 0) '$hours sa',
    if (minutes > 0) '$minutes dk',
  ].join(' ')} sonra';

  // Alarm list
  @override
  String get setup => 'Kurulum';
  @override
  String get language => 'Dil';
  @override
  String get phoneLanguage => 'Telefonun dili';
  @override
  String get newAlarm => 'Yeni alarm';
  @override
  String get noAlarms => 'Henüz alarm yok.\nEklemek için "Yeni alarm" düğmesine dokunun.';
  @override
  String alarmSet(String until) => 'Alarm kuruldu, $until çalacak.';
  @override
  String snoozedUntil(String time) => 'Ertelendi: $time';
  @override
  String get off => 'Kapalı';
  @override
  String settingsNeedAttention(int count) => '$count ayar düzeltilmeli';
  @override
  String get tapToFix => 'Alarmlar öne gelmeyebilir. Düzeltmek için dokunun.';
  @override
  String get snoozeLength => 'Erteleme süresi';
  @override
  String get snoozeLengthHint =>
      'Ertele düğmesi bu süreyi kullanır. Alarm çalarken orada başka bir süre de seçebilirsiniz.';
  @override
  String duration(int minutes) =>
      minutes >= 60 && minutes % 60 == 0 ? '${minutes ~/ 60} sa' : '$minutes dk';
  @override
  String snoozeSetTo(String length) => 'Erteleme süresi: $length';

  // Editor
  @override
  String get editAlarm => 'Alarmı düzenle';
  @override
  String get repeat => 'Tekrar';
  @override
  String get ringsOnce => 'Bir kez çalar. Başka bir gün seçmek için dokunun.';
  @override
  String get reminderText => 'Hatırlatma metni';
  @override
  String get reminderHint => 'İstediğiniz kadar yazın. Alarm çaldığında metnin tamamı gösterilir.';
  @override
  String get timePassed => 'Bu saat geçti. Daha ileri bir saat ya da başka bir gün seçin.';
  @override
  String get alarmSaved => 'Alarm kaydedildi';
  @override
  String get alarmDeleted => 'Alarm silindi';
  @override
  String couldNotSave(Object error) => 'Kaydedilemedi: $error';
  @override
  String get discardQuestion => 'Kaydetmeden çıkılsın mı?';
  @override
  String get discardBody => 'Burada yazdıklarınız kaybolacak.';
  @override
  String get keepEditing => 'Düzenlemeye devam et';
  @override
  String get discard => 'Kaydetmeden çık';

  // Setup
  @override
  String get setupIntro =>
      'Android ve telefon üreticileri alarmları çeşitli şekillerde engelleyebilir. '
      'Alarmın her zaman öne gelmesi için buradaki her şeyi açın.';
  @override
  String get checkYourself => 'Bunu kendiniz kontrol edin';
  @override
  String get fix => 'Düzelt';
  @override
  String get open => 'Aç';
  @override
  String get notificationsTitle => 'Bildirimler';
  @override
  String get notificationsBody => 'Alarmın çalabilmesi için gerekli.';
  @override
  String get fullScreenTitle => 'Tam ekran alarmlar';
  @override
  String get fullScreenBody =>
      'Telefon kilitliyken ya da ekran kapalıyken alarmın tüm ekranı kaplamasını sağlar.';
  @override
  String get overlayTitle => 'Diğer uygulamaların üzerinde göster';
  @override
  String get overlayBody =>
      'Alarmın, kullandığınız uygulamanın önüne gelmesini sağlar. '
      'Bu izin olmadan telefonu kullanırken yalnızca bir bildirim görürsünüz.';
  @override
  String get batteryTitle => 'Pil kısıtlaması olmasın';
  @override
  String get batteryBody =>
      "Android'in pil tasarrufu için alarmları geciktirmesini ya da engellemesini önler.";
  @override
  String get restartTitle => 'Yeniden başlatmadan sonra açılma';
  @override
  String get restartOk =>
      'Son yeniden başlatmadan sonra $appName kendiliğinden açıldı ve alarmlarınızı yeniden kurdu.';
  @override
  String get restartBlocked =>
      'Son yeniden başlatmadan sonra telefon $appName uygulamasının açılmasına izin vermedi; '
      'alarmlar siz uygulamayı açana kadar kapalı kaldı. Otomatik başlatmayı açın, '
      'sonra telefonu yeniden başlatıp buraya tekrar bakın.';
  @override
  String get restartUnknown =>
      'Telefonu yeniden başlatın, 5 dakika bekleyin, sonra $appName uygulamasının '
      'kendiliğinden açıldığını görmek için buraya tekrar bakın.';
  @override
  String get exactAlarmTitle => 'Alarmlar ve hatırlatıcılar';
  @override
  String get exactAlarmBody => 'Alarmın tam dakikasında çalması için gerekli.';
  @override
  String get volumeTitle => 'Alarm sesi';
  @override
  String get volumeOn => 'Alarm sesi açık.';
  @override
  String get volumeOff => 'Alarm sesi sıfırda, alarmı duyamazsınız.';
  @override
  String get xiaomiLockScreenTitle => 'Kilit ekranında göster (Xiaomi)';
  @override
  String get xiaomiLockScreenBody => '"Diğer izinler" altında "Kilit ekranında göster" iznini verin.';
  @override
  String get xiaomiPopupTitle => 'Açılır pencereler (Xiaomi)';
  @override
  String get xiaomiPopupBody =>
      '"Diğer izinler" altında "Arka planda çalışırken açılır pencereleri göster" iznini verin.';
  @override
  String get xiaomiAutostartTitle => 'Otomatik başlatma (Xiaomi)';
  @override
  String get xiaomiAutostartBody =>
      '$appName için Otomatik başlatmayı açın. Ayrıca Uygulama bilgisi → Pil tasarrufu → '
      '"Kısıtlama yok" ayarını kontrol edin.';
  @override
  String get realmeTitle => 'Otomatik başlatma ve arka plan (realme)';
  @override
  String get realmeBody =>
      'Uygulama bilgisi → Pil kullanımı bölümünde üçünü de açın: "Otomatik başlatmaya izin ver", '
      '"Ön plan etkinliğine izin ver" ve "Arka plan etkinliğine izin ver". '
      'Yeniden başlatmadan sonra alarmları geri getiren, otomatik başlatmadır.';
  @override
  String get recentsTitle => 'Son uygulamalarda kilitleyin';
  @override
  String get recentsBody =>
      'Son uygulamalar ekranını açın ve $appName kartını kilitleyin (kartı basılı tutun ya da '
      'aşağı çekin), böylece "Tümünü temizle" uygulamayı kapatmaz. "Durmaya zorla" seçeneğini asla '
      'kullanmayın: Android, uygulamayı tekrar açana kadar alarmlarını iptal eder.';
  @override
  String get testTitle => 'Deneyin';
  @override
  String get testBody =>
      'Bir deneme başlatın, sonra telefonu kilitleyin ya da başka bir uygulamaya geçin. '
      'Alarm, metnin tamamıyla birlikte öne gelmeli.';
  @override
  String get ringIn10s => '10 sn sonra çal';
  @override
  String get ringIn1min => '1 dk sonra çal';
  @override
  String testStarted(int seconds) =>
      'Deneme alarmı ${seconds < 60 ? '$seconds saniye' : '1 dakika'} sonra çalacak. '
      'Şimdi telefonu kilitleyin ya da başka bir uygulama açın.';

  // Medicines
  @override
  String get medicines => 'İlaçlar';
  @override
  String get alarms => 'Alarmlar';
  @override
  String get history => 'Geçmiş';
  @override
  String get addMedicine => 'İlaç ekle';
  @override
  String get noMedicines => 'Henüz ilaç yok.\nEklemek için "İlaç ekle" düğmesine dokunun.';
  @override
  String get todaysMedicines => 'Bugünkü ilaçlar';
  @override
  String get nothingToday => 'Bugün alınacak ilaç yok.';
  @override
  String get myMedicines => 'İlaçlarım';
  @override
  String get tookIt => 'Aldım';
  @override
  String get skipDose => 'Bu dozu atla';
  @override
  String takenAt(String time) => 'Alındı: $time';
  @override
  String skippedAt(String time) => 'Atlandı: $time';
  @override
  String get notTakenYet => 'Henüz alınmadı';
  @override
  String markedTaken(String name) => 'Alındı olarak işaretlendi: $name';
  @override
  String markedSkipped(String name) => 'Atlandı: $name';
  @override
  String get undo => 'Geri al';
  @override
  String get undoDoseQuestion => 'Alınmadı olarak işaretlensin mi?';
  @override
  String get undoDoseBody => 'Bu dozun kaydı silinecek.';
  @override
  String get removeEntryQuestion => 'Bu kayıt silinsin mi?';
  @override
  String get remove => 'Sil';
  @override
  String lastTaken(String when) => 'En son alındı: $when';
  @override
  String get noDosesYet => 'Henüz alınan doz yok';
  @override
  String get remindersOff => 'Hatırlatmalar kapalı';
  @override
  String get noHistory => 'Henüz kayıt yok.\n"Aldım" olarak işaretlediğiniz dozlar burada görünür.';
  @override
  String forDose(String time) => '$time dozu';
  @override
  String get extraDose => 'ek doz';
  @override
  String get newMedicine => 'Yeni ilaç';
  @override
  String get editMedicine => 'İlacı düzenle';
  @override
  String get medicineName => 'İlacın adı';
  @override
  String get medicineNameHint => 'örn. Aspirin';
  @override
  String get doseLabel => 'Doz';
  @override
  String get doseHint => 'örn. 1 tablet, 10 damla';
  @override
  String get timesLabel => 'Saatler';
  @override
  String get addTime => 'Saat ekle';
  @override
  String get daysLabel => 'Günler';
  @override
  String get notesLabel => 'Notlar (isteğe bağlı)';
  @override
  String get notesHint => 'örn. Tok karnına alın. Hatırlatma çaldığında gösterilir.';
  @override
  String get remindMe => 'Hatırlat';
  @override
  String get remindMeBody => 'Her saatte alarm gibi çalar';
  @override
  String get nameRequired => 'İlacın adını yazın.';
  @override
  String get pickADay => 'En az bir gün seçin.';
  @override
  String medicineSet(String until) => 'Kaydedildi. Sonraki hatırlatma $until.';
  @override
  String get medicineSaved => 'İlaç kaydedildi';
  @override
  String get deleteMedicineQuestion => 'Bu ilaç silinsin mi?';
  @override
  String get deleteMedicineBody => 'Hatırlatmaları durur, geçmişi saklanır.';
  @override
  String get medicineDeleted => 'İlaç silindi';
}
