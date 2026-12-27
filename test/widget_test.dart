import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:muezzin_alnoor/core/constants/app_constants.dart';
import 'package:muezzin_alnoor/core/data/dhikr_pool.dart';
import 'package:muezzin_alnoor/core/services/azan_catalog.dart';
import 'package:muezzin_alnoor/core/services/hijri_date_service.dart';
import 'package:muezzin_alnoor/core/services/muezzin_controller.dart';
import 'package:muezzin_alnoor/core/services/prayer_times_service.dart';
import 'package:muezzin_alnoor/core/services/radio_service.dart';
import 'package:muezzin_alnoor/core/theme/app_theme.dart';
import 'package:muezzin_alnoor/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Developer info and standalone app metadata match v2.0.0', () {
    expect(AppConstants.appName, 'المؤذن');
    expect(AppConstants.appName.contains('النور'), isFalse);
    expect(AppConstants.developerName, 'عبده هانى');
    expect(AppConstants.developerPhone, '01003454792');
    expect(AppConstants.appVersion, '2.0.0');
  });

  test('Bundled Azan voices, 8 themes, 8 overlay styles, expanded Azkar, mosque gallery, and radios exist', () {
    expect(AzanCatalog.bundledVoices.length, 7);
    expect(AzanCatalog.fajrVoices.length, 3);
    expect(AzanCatalog.downloadableVoices.length, greaterThanOrEqualTo(8));
    expect(AzanCatalog.dhikrTones.length, 6);
    expect(AzanCatalog.overlayStyles.length, 8);
    expect(AppTheme.palettes.length, 8);
    expect(AzanBackgroundOption.all.length, 5);
    expect(DhikrPool.alertPools.length, 8);
    expect(DhikrPool.totalAlertCount, greaterThanOrEqualTo(60));
    expect(DhikrPool.dailyEssentials.length, greaterThanOrEqualTo(18));
    expect(RadioService.curatedStations.length, greaterThanOrEqualTo(15));
    expect(RadioService.curatedStations.first.url, startsWith('https://'));
  });

  test('Prayer times match Egyptian General Authority of Survey for Cairo Dec 25 2026', () {
    final list = PrayerTimesService.calculate(
      date: DateTime(2026, 12, 25),
      latitude: 30.0444,
      longitude: 31.2357,
      utcOffset: 2.0,
    );
    String hhmm(DateTime t) =>
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    expect(hhmm(list[0].time), '05:16');
    expect(hhmm(list[2].time), '11:55');
    expect(hhmm(list[3].time), '14:43');
    expect(hhmm(list[4].time), '17:01');
    expect(hhmm(list[5].time), '18:24');

    final h = HijriDateService.fromGregorian(DateTime(2026, 12, 25));
    expect(h.year, 1448);
    expect(h.month, 7);
    expect(h.day, 16);
  });

  test('MuezzinController persists bgStyle, voices, tones, overlay style, smart Tasbih, virtue times, and streak', () async {
    SharedPreferences.setMockInitialValues({});
    final ctrl = MuezzinController();
    await ctrl.load();

    await ctrl.setCalculationMethod('makkah');
    await ctrl.setPrayerOffset('fajr', 2);
    await ctrl.updateAzanSettings(
      muezzinId: 'makkah',
      fajrVoiceId: 'fajr_cairo',
      bgStyle: 'madinah',
      preMinutes: 15,
      prayerKeyMode: 'asr',
      prayerModeValue: 'short',
    );
    expect(ctrl.calculationMethodId, 'makkah');
    expect(ctrl.offsetForPrayer('fajr'), 2);
    expect(ctrl.defaultMuezzinId, 'makkah');
    expect(ctrl.azanBgStyle, 'madinah');
    expect(ctrl.modeForPrayer('asr'), 'short');

    await ctrl.updateOverlaySettings(
      toneId: 'fajr',
      style: 'kaaba',
      position: 'bottom',
      durationSec: 20,
      fontSize: 'large',
      alsoNotify: true,
    );
    expect(ctrl.dhikrToneId, 'fajr');
    expect(ctrl.overlayStyle, 'kaaba');
    expect(ctrl.overlayPosition, 'bottom');
    expect(ctrl.overlayDurationSec, 20);
    expect(ctrl.overlayFontSize, 'large');
    expect(ctrl.alsoShowNotification, isTrue);

    await ctrl.setSmartTasbihPreset(1);
    await ctrl.incrementSmartTasbih();
    expect(ctrl.smartTasbihCount, 1);
    expect(ctrl.sessionTasbihTotal, 1);

    final vt = ctrl.virtueTimesFor(DateTime(2026, 12, 25));
    expect(vt.duhaEnd.isAfter(vt.duhaStart), isTrue);
    expect(vt.lastThird.isAfter(vt.midnight), isTrue);

    for (final k in ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha']) {
      await ctrl.togglePrayedToday(k);
    }
    expect(ctrl.prayedToday.length, 5);
    expect(ctrl.salahStreak, 1);
  });

  testWidgets('Standalone Muezzin app launches with 5 tabs in RTL Arabic', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final ctrl = MuezzinController();
    await ctrl.load();

    await tester.pumpWidget(MuezzinAlNoorApp(ctrl: ctrl));
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('المؤذن النور'), findsNothing);
    expect(find.text('المؤذن'), findsWidgets);
    expect(find.text('التقويم'), findsOneWidget);
    expect(find.text('الراديو'), findsOneWidget);
    expect(find.text('الأذكار'), findsOneWidget);
    expect(find.text('المسبحة'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);

    await tester.tap(find.text('المسبحة'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('المسبحة الذكية'), findsOneWidget);
  });
}
