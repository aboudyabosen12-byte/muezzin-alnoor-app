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

  test('Developer info and standalone app metadata match v3.0.0', () {
    expect(AppConstants.appName, 'المؤذن');
    expect(AppConstants.appName.contains('النور'), isFalse);
    expect(AppConstants.developerName, 'عبده هانى');
    expect(AppConstants.developerPhone, '01003454792');
    expect(AppConstants.appVersion, '3.0.0');
  });

  test('ALL 19 Azan voices are bundled offline, with 7 pre-Azan tones, 8 themes, and radios', () {
    expect(AzanCatalog.bundledVoices.length, 14);
    expect(AzanCatalog.fajrVoices.length, 5);
    expect(AzanCatalog.allVoices.length, 19);
    expect(AzanCatalog.downloadableVoices, isEmpty);
    expect(AzanCatalog.allVoices.every((v) => v.isBundled), isTrue);
    expect(AzanCatalog.byId('dl_mustafa_ismail').id, 'mustafa_ismail');
    expect(AzanCatalog.byId('dl_fajr_kuwait').id, 'fajr_kuwait');
    expect(AzanCatalog.preAzanTones.length, 7);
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

  test('MuezzinController persists loud boost, pre-Azan tone, voices, and upgraded Smart Tasbih', () async {
    SharedPreferences.setMockInitialValues({
      'azan_default_muezzin': 'dl_naqshbandi',
      'azan_fajr_muezzin': 'dl_fajr_algeria',
    });
    final ctrl = MuezzinController();
    await ctrl.load();

    // Legacy ID migration works seamlessly
    expect(ctrl.defaultMuezzinId, 'naqshbandi');
    expect(ctrl.fajrMuezzinId, 'fajr_algeria');
    expect(ctrl.preAzanEnabled, isTrue);
    expect(ctrl.preAzanMinutes, 10);
    expect(ctrl.azanVolumePercent, 100);
    expect(ctrl.azanLoudBoost, isTrue);

    await ctrl.setCalculationMethod('makkah');
    await ctrl.setPrayerOffset('fajr', 2);
    await ctrl.updateAzanSettings(
      muezzinId: 'mustafa_ismail',
      fajrVoiceId: 'fajr_kuwait',
      bgStyle: 'madinah',
      preMinutes: 10,
      preToneId: 'pre_azan_tone_chime',
      volumePercent: 90,
      loudBoost: true,
      prayerKeyMode: 'asr',
      prayerModeValue: 'short',
    );
    expect(ctrl.calculationMethodId, 'makkah');
    expect(ctrl.offsetForPrayer('fajr'), 2);
    expect(ctrl.defaultMuezzinId, 'mustafa_ismail');
    expect(ctrl.fajrMuezzinId, 'fajr_kuwait');
    expect(ctrl.azanBgStyle, 'madinah');
    expect(ctrl.preAzanToneId, 'pre_azan_tone_chime');
    expect(ctrl.azanVolumePercent, 90);
    expect(ctrl.azanLoudBoost, isTrue);
    expect(ctrl.modeForPrayer('asr'), 'short');

    // Smart Tasbih: auto-advance on completion + rounds + undo + custom dhikr
    await ctrl.setSmartTasbihPreset(0);
    await ctrl.setSmartTasbihTarget(2);
    await ctrl.setAutoAdvanceTasbih(true);
    final r1 = await ctrl.incrementSmartTasbih();
    expect(r1.completed, isFalse);
    expect(ctrl.smartTasbihCount, 1);
    await ctrl.decrementSmartTasbih();
    expect(ctrl.smartTasbihCount, 0);
    await ctrl.incrementSmartTasbih();
    final r2 = await ctrl.incrementSmartTasbih();
    expect(r2.completed, isTrue);
    expect(r2.advanced, isTrue);
    expect(ctrl.smartTasbihRounds, 1);
    expect(ctrl.smartTasbihIndex, 1);
    expect(ctrl.smartTasbihCount, 0);

    await ctrl.addCustomTasbih('يا الله', 'ذكر مخصص', 10);
    expect(ctrl.customTasbihList.length, 1);
    expect(ctrl.smartTasbihTarget, 10);
    await ctrl.deleteCustomTasbih(0);
    expect(ctrl.customTasbihList, isEmpty);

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
    expect(find.text('الجولات'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('تغيير الذكر تلقائياً بعد اكتمال العدد'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('تغيير الذكر تلقائياً بعد اكتمال العدد'), findsOneWidget);
  });
}
