import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/app_constants.dart';
import '../data/dhikr_pool.dart';
import '../theme/app_theme.dart';
import 'azan_bridge.dart';
import 'azan_catalog.dart';
import 'overlay_bridge.dart';
import 'prayer_times_service.dart';

/// وحدة التحكم المركزية لتطبيق «المؤذن» المستقل (الإصدار 3.0.0)
class MuezzinController extends ChangeNotifier {
  SharedPreferences? _prefs;

  // المظهر العام
  AppPalette palette = AppPalette.emeraldGold;
  ThemeMode themeMode = ThemeMode.dark;
  double fontScale = 1.0;

  // المدينة والحساب الفلكي
  String cityName = 'القاهرة، مصر';
  double latitude = 30.0444;
  double longitude = 31.2357;
  double utcOffsetHours = 2.0;
  bool useDeviceTimezone = true;
  String calculationMethodId = 'egypt';
  int hijriAdjustDays = 0;

  // ضبط يدوي بالدقائق لكل صلاة (±١٥ دقيقة)
  Map<String, int> prayerOffsets = {
    'fajr': 0,
    'sunrise': 0,
    'dhuhr': 0,
    'asr': 0,
    'maghrib': 0,
    'isha': 0,
  };

  // إعدادات المؤذن الكامل (v3.0.0 — ١٩ صوت أوفلاين + صوت عالٍ + نغمة ما قبل الأذان)
  bool azanEnabled = true;
  String defaultMuezzinId = 'abdelbaset';
  String fajrMuezzinId = 'fajr_makkah';
  String azanBgStyle = 'auto'; // auto, makkah, madinah, aqsa, fajr
  bool preAzanEnabled = true;
  int preAzanMinutes = 10;
  String preAzanToneId = 'pre_azan_tone_takbeer';
  int azanVolumePercent = 100;
  bool azanLoudBoost = true;
  bool respectSilentMode = false;
  bool fajrGradualVolume = true;
  bool azanVibrate = true;
  bool azanShowScreen = true;
  Map<String, String> prayerAzanModes = {
    'fajr': 'full',
    'dhuhr': 'full',
    'asr': 'full',
    'maghrib': 'full',
    'isha': 'full',
  };

  // تتبع الصلوات اليومية وسلسلة الالتزام (Streak)
  Set<String> prayedToday = {};
  int salahStreak = 0;
  String _salahDate = '';

  // الأذكار العائمة الاحترافية والنغمات المخصصة
  bool alertsEnabled = true;
  int alertIntervalMinutes = 15;
  List<String> alertGroups = [
    'تسبيح',
    'استغفار',
    'صلاة على النبي',
    'أدعية',
    'أذكار الصباح',
    'أذكار المساء',
    'أذكار بعد الصلاة',
    'أذكار النوم والحفظ',
  ];
  bool quietHoursEnabled = true;
  int quietStartHour = 23;
  int quietEndHour = 5;
  bool alertSound = true;
  bool alertVibrate = true;
  bool lockScreenEnabled = true;
  bool alsoShowNotification = true;
  String dhikrToneId = 'breeze';
  String overlayStyle = 'emerald';
  String overlayPosition = 'top';
  int overlayDurationSec = 14;
  String overlayFontSize = 'medium';

  // عدّاد أذكار اليوم + المسبحة الإلكترونية الذكية المتطورة
  Map<String, int> dailyDhikrCounts = {};
  int sessionTasbihTotal = 0;
  int smartTasbihIndex = 0;
  int smartTasbihCount = 0;
  int smartTasbihTarget = 33;
  int smartTasbihRounds = 0;
  bool autoAdvanceTasbih = true;
  bool tasbihVibrate = true;
  List<(String, String, int)> customTasbihList = [];

  List<(String, String, int)> get allTasbihPresets => [
        ...DhikrPool.tasbihPresets,
        ...customTasbihList,
      ];

  CalculationMethodOption get activeMethod =>
      CalculationMethodOption.byId(calculationMethodId);

  MuezzinVoice get activeMuezzin => AzanCatalog.byId(defaultMuezzinId);
  MuezzinVoice get activeFajrMuezzin => AzanCatalog.byId(fajrMuezzinId);
  String modeForPrayer(String key) => prayerAzanModes[key] ?? 'full';
  int offsetForPrayer(String key) => prayerOffsets[key] ?? 0;

  String _todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month}-${now.day}';
  }

  /// حساب المواقيت اليومية مع طريقة الحساب المختارة وتعديلات الدقائق اليدوية
  List<PrayerTimeEntry> calculatePrayersFor(DateTime date) {
    final method = activeMethod;
    final raw = PrayerTimesService.calculate(
      date: date,
      latitude: latitude,
      longitude: longitude,
      utcOffset: useDeviceTimezone ? null : utcOffsetHours,
      fajrAngle: method.fajrAngle,
      ishaAngle: method.ishaAngle,
    );
    return raw.map((e) {
      final off = offsetForPrayer(e.key);
      return off == 0
          ? e
          : PrayerTimeEntry(
              key: e.key,
              name: e.name,
              time: e.time.add(Duration(minutes: off)),
            );
    }).toList();
  }

  ({PrayerTimeEntry next, PrayerTimeEntry previous, Duration remaining})
      nextPrayerInfo(DateTime now) {
    final today = calculatePrayersFor(now)
        .where((p) => p.key != 'sunrise')
        .toList();
    for (var i = 0; i < today.length; i++) {
      if (today[i].time.isAfter(now)) {
        final prev = i > 0
            ? today[i - 1]
            : calculatePrayersFor(now.subtract(const Duration(days: 1))).last;
        return (
          next: today[i],
          previous: prev,
          remaining: today[i].time.difference(now),
        );
      }
    }
    final tomorrow = calculatePrayersFor(now.add(const Duration(days: 1)));
    return (
      next: tomorrow.first,
      previous: today.last,
      remaining: tomorrow.first.time.difference(now),
    );
  }

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final p = _prefs!;

    palette = AppPalette
        .values[(p.getInt('palette') ?? 0).clamp(0, AppPalette.values.length - 1)];
    themeMode = ThemeMode.values[
        (p.getInt('theme_mode') ?? ThemeMode.dark.index)
            .clamp(0, ThemeMode.values.length - 1)];
    fontScale = (p.getDouble('font_scale') ?? 1.0).clamp(0.88, 1.2);

    cityName = p.getString('city_name') ?? 'القاهرة، مصر';
    latitude = p.getDouble('city_lat') ?? 30.0444;
    longitude = p.getDouble('city_lng') ?? 31.2357;
    utcOffsetHours = p.getDouble('city_utc_offset') ?? 2.0;
    useDeviceTimezone = p.getBool('use_device_timezone') ?? true;
    calculationMethodId = p.getString('calc_method') ?? 'egypt';
    hijriAdjustDays = (p.getInt('hijri_adjust_days') ?? 0).clamp(-2, 2);

    final rawOffsets = p.getString('prayer_offsets');
    if (rawOffsets != null && rawOffsets.isNotEmpty) {
      try {
        final m = jsonDecode(rawOffsets) as Map<String, dynamic>;
        prayerOffsets = m.map((k, v) => MapEntry(k, (v as num).toInt()));
      } catch (_) {}
    }

    azanEnabled = p.getBool('azan_enabled') ?? true;
    // ترقية سلسة لمعرفات dl_* القديمة إلى النسخة المدمجة أوفلاين
    defaultMuezzinId =
        AzanCatalog.byId(p.getString('azan_default_muezzin') ?? 'abdelbaset').id;
    fajrMuezzinId =
        AzanCatalog.byId(p.getString('azan_fajr_muezzin') ?? 'fajr_makkah').id;
    azanBgStyle = p.getString('azan_bg_style') ?? 'auto';
    preAzanEnabled = p.getBool('azan_pre_enabled') ?? true;
    preAzanMinutes = (p.getInt('azan_pre_minutes') ?? 10).clamp(5, 30);
    preAzanToneId =
        p.getString('azan_pre_tone_id') ?? 'pre_azan_tone_takbeer';
    azanVolumePercent = (p.getInt('azan_volume_percent') ?? 100).clamp(50, 100);
    azanLoudBoost = p.getBool('azan_loud_boost') ?? true;
    respectSilentMode = p.getBool('azan_respect_silent') ?? false;
    fajrGradualVolume = p.getBool('azan_fajr_gradual') ?? true;
    azanVibrate = p.getBool('azan_vibrate') ?? true;
    azanShowScreen = p.getBool('azan_show_screen') ?? true;
    final rawModes = p.getString('azan_prayer_modes');
    if (rawModes != null && rawModes.isNotEmpty) {
      try {
        final m = jsonDecode(rawModes) as Map<String, dynamic>;
        prayerAzanModes = m.map((k, v) => MapEntry(k, v.toString()));
      } catch (_) {}
    }

    final today = _todayKey();
    salahStreak = p.getInt('salah_streak') ?? 0;
    _salahDate = p.getString('salah_date') ?? today;
    if (_salahDate == today) {
      prayedToday = (p.getStringList('prayed_today') ?? []).toSet();
    } else {
      final y = DateTime.now().subtract(const Duration(days: 1));
      if (_salahDate != '${y.year}-${y.month}-${y.day}') {
        salahStreak = 0;
        await p.setInt('salah_streak', 0);
      }
      prayedToday = {};
      _salahDate = today;
      await p.setString('salah_date', today);
      await p.setStringList('prayed_today', []);
    }

    alertsEnabled = p.getBool('alerts_enabled') ?? true;
    alertIntervalMinutes = (p.getInt('alerts_interval') ?? 15).clamp(1, 240);
    alertGroups = p.getStringList('alerts_groups') ??
        [
          'تسبيح',
          'استغفار',
          'صلاة على النبي',
          'أدعية',
          'أذكار الصباح',
          'أذكار المساء',
          'أذكار بعد الصلاة',
          'أذكار النوم والحفظ',
        ];
    quietHoursEnabled = p.getBool('quiet_enabled') ?? true;
    quietStartHour = p.getInt('quiet_start') ?? 23;
    quietEndHour = p.getInt('quiet_end') ?? 5;
    alertSound = p.getBool('alert_sound') ?? true;
    alertVibrate = p.getBool('alert_vibrate') ?? true;
    lockScreenEnabled = p.getBool('lock_screen_enabled') ?? true;
    alsoShowNotification = p.getBool('also_show_notification') ?? true;
    dhikrToneId = p.getString('dhikr_tone_id') ?? 'breeze';
    overlayStyle = p.getString('overlay_style') ?? 'emerald';
    overlayPosition = p.getString('overlay_position') ?? 'top';
    overlayDurationSec = (p.getInt('overlay_duration_sec') ?? 14).clamp(6, 40);
    overlayFontSize = p.getString('overlay_font_size') ?? 'medium';

    // تحميل حالة المسبحة الذكية والأذكار الخاصة
    final rawCustom = p.getString('custom_tasbih_list');
    if (rawCustom != null && rawCustom.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawCustom) as List<dynamic>;
        customTasbihList = decoded
            .whereType<Map<String, dynamic>>()
            .map((e) => (
                  e['text']?.toString() ?? '',
                  e['note']?.toString() ?? 'ذكر خاص مضاف',
                  ((e['target'] as num?)?.toInt() ?? 33).clamp(1, 10000),
                ))
            .where((e) => e.$1.isNotEmpty)
            .toList();
      } catch (_) {}
    }

    sessionTasbihTotal = p.getInt('session_tasbih_total') ?? 0;
    smartTasbihRounds = p.getInt('smart_tasbih_rounds') ?? 0;
    autoAdvanceTasbih = p.getBool('smart_tasbih_auto_advance') ?? true;
    tasbihVibrate = p.getBool('smart_tasbih_vibrate') ?? true;
    final totalPresets = allTasbihPresets.length;
    smartTasbihIndex =
        (p.getInt('smart_tasbih_index') ?? 0).clamp(0, totalPresets - 1);
    smartTasbihCount = (p.getInt('smart_tasbih_count') ?? 0).clamp(0, 100000);
    smartTasbihTarget =
        (p.getInt('smart_tasbih_target') ?? allTasbihPresets[smartTasbihIndex].$3)
            .clamp(1, 10000);

    notifyListeners();
    await syncAzanSchedule();
    await syncOverlaySchedule();
  }

  Future<void> setPalette(AppPalette value) async {
    palette = value;
    await _prefs?.setInt('palette', value.index);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode value) async {
    themeMode = value;
    await _prefs?.setInt('theme_mode', value.index);
    notifyListeners();
  }

  Future<void> setFontScale(double value) async {
    fontScale = value.clamp(0.88, 1.2);
    await _prefs?.setDouble('font_scale', fontScale);
    notifyListeners();
  }

  Future<void> setCity(String name, double lat, double lng, double tz) async {
    cityName = name;
    latitude = lat;
    longitude = lng;
    utcOffsetHours = tz;
    await _prefs?.setString('city_name', name);
    await _prefs?.setDouble('city_lat', lat);
    await _prefs?.setDouble('city_lng', lng);
    await _prefs?.setDouble('city_utc_offset', tz);
    notifyListeners();
    await syncAzanSchedule();
  }

  Future<void> setUseDeviceTimezone(bool v) async {
    useDeviceTimezone = v;
    await _prefs?.setBool('use_device_timezone', v);
    notifyListeners();
    await syncAzanSchedule();
  }

  Future<void> setCalculationMethod(String id) async {
    calculationMethodId = id;
    await _prefs?.setString('calc_method', id);
    notifyListeners();
    await syncAzanSchedule();
  }

  Future<void> setPrayerOffset(String key, int minutes) async {
    prayerOffsets = Map<String, int>.from(prayerOffsets)
      ..[key] = minutes.clamp(-15, 15);
    await _prefs?.setString('prayer_offsets', jsonEncode(prayerOffsets));
    notifyListeners();
    await syncAzanSchedule();
  }

  Future<void> setHijriAdjustDays(int days) async {
    hijriAdjustDays = days.clamp(-2, 2);
    await _prefs?.setInt('hijri_adjust_days', hijriAdjustDays);
    notifyListeners();
  }

  Future<void> updateAzanSettings({
    bool? enabled,
    String? muezzinId,
    String? fajrVoiceId,
    String? bgStyle,
    bool? preEnabled,
    int? preMinutes,
    String? preToneId,
    int? volumePercent,
    bool? loudBoost,
    bool? respectSilent,
    bool? gradualFajr,
    bool? vibrate,
    bool? showScreen,
    String? prayerKeyMode,
    String? prayerModeValue,
  }) async {
    if (enabled != null) {
      azanEnabled = enabled;
      await _prefs?.setBool('azan_enabled', enabled);
    }
    if (muezzinId != null) {
      defaultMuezzinId = AzanCatalog.byId(muezzinId).id;
      await _prefs?.setString('azan_default_muezzin', defaultMuezzinId);
    }
    if (fajrVoiceId != null) {
      fajrMuezzinId = AzanCatalog.byId(fajrVoiceId).id;
      await _prefs?.setString('azan_fajr_muezzin', fajrMuezzinId);
    }
    if (bgStyle != null) {
      azanBgStyle = bgStyle;
      await _prefs?.setString('azan_bg_style', bgStyle);
    }
    if (preEnabled != null) {
      preAzanEnabled = preEnabled;
      await _prefs?.setBool('azan_pre_enabled', preEnabled);
    }
    if (preMinutes != null) {
      preAzanMinutes = preMinutes.clamp(5, 30);
      await _prefs?.setInt('azan_pre_minutes', preAzanMinutes);
    }
    if (preToneId != null) {
      preAzanToneId = preToneId;
      await _prefs?.setString('azan_pre_tone_id', preToneId);
    }
    if (volumePercent != null) {
      azanVolumePercent = volumePercent.clamp(50, 100);
      await _prefs?.setInt('azan_volume_percent', azanVolumePercent);
    }
    if (loudBoost != null) {
      azanLoudBoost = loudBoost;
      await _prefs?.setBool('azan_loud_boost', loudBoost);
    }
    if (respectSilent != null) {
      respectSilentMode = respectSilent;
      await _prefs?.setBool('azan_respect_silent', respectSilent);
    }
    if (gradualFajr != null) {
      fajrGradualVolume = gradualFajr;
      await _prefs?.setBool('azan_fajr_gradual', gradualFajr);
    }
    if (vibrate != null) {
      azanVibrate = vibrate;
      await _prefs?.setBool('azan_vibrate', vibrate);
    }
    if (showScreen != null) {
      azanShowScreen = showScreen;
      await _prefs?.setBool('azan_show_screen', showScreen);
    }
    if (prayerKeyMode != null && prayerModeValue != null) {
      prayerAzanModes = Map<String, String>.from(prayerAzanModes)
        ..[prayerKeyMode] = prayerModeValue;
      await _prefs?.setString('azan_prayer_modes', jsonEncode(prayerAzanModes));
    }
    notifyListeners();
    await syncAzanSchedule();
  }

  Future<void> syncAzanSchedule() async {
    final defVoice = activeMuezzin;
    final fajrVoice = activeFajrMuezzin;
    final method = activeMethod;
    final now = DateTime.now();
    final alarms = <Map<String, dynamic>>[];

    for (var dayOffset = 0; dayOffset < 7; dayOffset++) {
      final date = DateTime(now.year, now.month, now.day + dayOffset);
      for (final p in calculatePrayersFor(date)) {
        if (p.key == 'sunrise') continue;
        final mode = modeForPrayer(p.key);
        if (mode == 'silent') continue;
        final isFajr = p.key == 'fajr';
        final voice = isFajr ? fajrVoice : defVoice;
        final timeStr = AppConstants.formatPrayerTime(p.time);

        if (p.time.isAfter(now)) {
          alarms.add({
            'kind': 'azan',
            'triggerMs': p.time.millisecondsSinceEpoch,
            'prayerKey': p.key,
            'prayerName': p.name,
            'prayerTime': timeStr,
            'cityName': cityName,
            'muezzinName': voice.name,
            'rawName': voice.rawName,
            'customPath': '',
            'mode': mode,
          });
        }
        if (preAzanEnabled) {
          final preTime = p.time.subtract(Duration(minutes: preAzanMinutes));
          if (preTime.isAfter(now)) {
            alarms.add({
              'kind': 'pre_azan',
              'triggerMs': preTime.millisecondsSinceEpoch,
              'prayerKey': p.key,
              'prayerName': p.name,
              'prayerTime': timeStr,
              'cityName': cityName,
              'preMinutes': preAzanMinutes,
              'preToneId': preAzanToneId,
            });
          }
        }
      }
    }

    await AzanBridge.instance.scheduleAzans(
      masterEnabled: azanEnabled,
      defaultRaw: defVoice.rawName,
      defaultMuezzinName: defVoice.name,
      fajrRaw: fajrVoice.rawName,
      fajrMuezzinName: fajrVoice.name,
      respectSilent: respectSilentMode,
      fajrGradual: fajrGradualVolume,
      vibrate: azanVibrate,
      showScreen: azanShowScreen,
      bgStyle: azanBgStyle,
      volumePercent: azanVolumePercent,
      loudBoost: azanLoudBoost,
      preEnabled: preAzanEnabled,
      preMinutes: preAzanMinutes,
      preAzanToneId: preAzanToneId,
      lat: latitude,
      lng: longitude,
      fajrAngle: method.fajrAngle,
      ishaAngle: method.ishaAngle,
      cityName: cityName,
      offsets: prayerOffsets,
      modes: prayerAzanModes,
      alarms: alarms,
    );
  }

  Future<void> updateOverlaySettings({
    bool? enabled,
    int? intervalMinutes,
    List<String>? groups,
    bool? quietEnabled,
    int? quietStart,
    int? quietEnd,
    bool? sound,
    bool? vibrate,
    bool? lockScreen,
    bool? alsoNotify,
    String? toneId,
    String? style,
    String? position,
    int? durationSec,
    String? fontSize,
  }) async {
    if (enabled != null) {
      alertsEnabled = enabled;
      await _prefs?.setBool('alerts_enabled', enabled);
      if (enabled) await OverlayBridge.requestNotificationsPermission();
    }
    if (intervalMinutes != null) {
      alertIntervalMinutes = intervalMinutes;
      await _prefs?.setInt('alerts_interval', intervalMinutes);
    }
    if (groups != null) {
      alertGroups = List<String>.from(groups);
      await _prefs?.setStringList('alerts_groups', alertGroups);
    }
    if (quietEnabled != null) {
      quietHoursEnabled = quietEnabled;
      await _prefs?.setBool('quiet_enabled', quietEnabled);
    }
    if (quietStart != null) {
      quietStartHour = quietStart;
      await _prefs?.setInt('quiet_start', quietStart);
    }
    if (quietEnd != null) {
      quietEndHour = quietEnd;
      await _prefs?.setInt('quiet_end', quietEnd);
    }
    if (sound != null) {
      alertSound = sound;
      await _prefs?.setBool('alert_sound', sound);
    }
    if (vibrate != null) {
      alertVibrate = vibrate;
      await _prefs?.setBool('alert_vibrate', vibrate);
    }
    if (lockScreen != null) {
      lockScreenEnabled = lockScreen;
      await _prefs?.setBool('lock_screen_enabled', lockScreen);
    }
    if (alsoNotify != null) {
      alsoShowNotification = alsoNotify;
      await _prefs?.setBool('also_show_notification', alsoNotify);
    }
    if (toneId != null) {
      dhikrToneId = toneId;
      await _prefs?.setString('dhikr_tone_id', toneId);
    }
    if (style != null) {
      overlayStyle = style;
      await _prefs?.setString('overlay_style', style);
    }
    if (position != null) {
      overlayPosition = position;
      await _prefs?.setString('overlay_position', position);
    }
    if (durationSec != null) {
      overlayDurationSec = durationSec.clamp(6, 40);
      await _prefs?.setInt('overlay_duration_sec', overlayDurationSec);
    }
    if (fontSize != null) {
      overlayFontSize = fontSize;
      await _prefs?.setString('overlay_font_size', fontSize);
    }
    notifyListeners();
    await syncOverlaySchedule();
  }

  Future<void> syncOverlaySchedule() async {
    await OverlayBridge.scheduleOverlayAlerts(
      enabled: alertsEnabled,
      intervalMinutes: alertIntervalMinutes,
      quietEnabled: quietHoursEnabled,
      quietStart: quietStartHour,
      quietEnd: quietEndHour,
      sound: alertSound,
      vibrate: alertVibrate,
      lockScreenEnabled: lockScreenEnabled,
      alsoShowNotification: alsoShowNotification,
      toneId: dhikrToneId,
      overlayStyle: overlayStyle,
      overlayPosition: overlayPosition,
      overlayDurationSec: overlayDurationSec,
      overlayFontSize: overlayFontSize,
      dhikrs: DhikrPool.allForGroups(alertGroups),
    );
  }

  Future<void> togglePrayedToday(String prayerKey) async {
    final today = _todayKey();
    if (_salahDate != today) {
      prayedToday.clear();
      _salahDate = today;
      await _prefs?.setString('salah_date', today);
    }
    final wasFull = prayedToday.length == 5;
    if (prayedToday.contains(prayerKey)) {
      prayedToday.remove(prayerKey);
    } else {
      prayedToday.add(prayerKey);
    }
    if (!wasFull && prayedToday.length == 5) {
      salahStreak++;
      await _prefs?.setInt('salah_streak', salahStreak);
    }
    await _prefs?.setStringList('prayed_today', prayedToday.toList());
    notifyListeners();
  }

  Future<void> incrementDailyDhikr(String id, int target) async {
    final cur = dailyDhikrCounts[id] ?? 0;
    if (cur >= target) return;
    dailyDhikrCounts[id] = cur + 1;
    sessionTasbihTotal++;
    await _prefs?.setInt('session_tasbih_total', sessionTasbihTotal);
    notifyListeners();
  }

  void resetDailyDhikr(String id) {
    dailyDhikrCounts[id] = 0;
    notifyListeners();
  }

  /// المسبحة الإلكترونية الذكية المتطورة (مع انتقال تلقائي للذكر التالي عند اكتمال العدد)
  Future<void> setSmartTasbihPreset(int index) async {
    final all = allTasbihPresets;
    smartTasbihIndex = index.clamp(0, all.length - 1);
    smartTasbihCount = 0;
    smartTasbihTarget = all[smartTasbihIndex].$3;
    await _prefs?.setInt('smart_tasbih_index', smartTasbihIndex);
    await _prefs?.setInt('smart_tasbih_count', 0);
    await _prefs?.setInt('smart_tasbih_target', smartTasbihTarget);
    notifyListeners();
  }

  Future<void> nextTasbihPreset() async {
    final all = allTasbihPresets;
    await setSmartTasbihPreset((smartTasbihIndex + 1) % all.length);
  }

  Future<void> prevTasbihPreset() async {
    final all = allTasbihPresets;
    await setSmartTasbihPreset((smartTasbihIndex - 1 + all.length) % all.length);
  }

  Future<void> setSmartTasbihTarget(int target) async {
    smartTasbihTarget = target.clamp(1, 10000);
    await _prefs?.setInt('smart_tasbih_target', smartTasbihTarget);
    notifyListeners();
  }

  Future<void> setAutoAdvanceTasbih(bool enabled) async {
    autoAdvanceTasbih = enabled;
    await _prefs?.setBool('smart_tasbih_auto_advance', enabled);
    notifyListeners();
  }

  Future<void> setTasbihVibrate(bool enabled) async {
    tasbihVibrate = enabled;
    await _prefs?.setBool('smart_tasbih_vibrate', enabled);
    notifyListeners();
  }

  Future<void> addCustomTasbih(String text, String note, int target) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty) return;
    final cleanNote = note.trim().isEmpty ? 'ذكر خاص مضاف' : note.trim();
    customTasbihList = [
      ...customTasbihList,
      (cleanText, cleanNote, target.clamp(1, 10000)),
    ];
    await _saveCustomTasbihList();
    await setSmartTasbihPreset(allTasbihPresets.length - 1);
  }

  Future<void> deleteCustomTasbih(int customIndex) async {
    if (customIndex < 0 || customIndex >= customTasbihList.length) return;
    customTasbihList = List.from(customTasbihList)..removeAt(customIndex);
    await _saveCustomTasbihList();
    if (smartTasbihIndex >= allTasbihPresets.length) {
      await setSmartTasbihPreset(0);
    } else {
      notifyListeners();
    }
  }

  Future<void> _saveCustomTasbihList() async {
    final encoded = jsonEncode(
      customTasbihList
          .map((e) => {'text': e.$1, 'note': e.$2, 'target': e.$3})
          .toList(),
    );
    await _prefs?.setString('custom_tasbih_list', encoded);
  }

  Future<({bool completed, bool advanced, String completedText, String nextText})>
      incrementSmartTasbih() async {
    final all = allTasbihPresets;
    final curItem = all[smartTasbihIndex.clamp(0, all.length - 1)];
    smartTasbihCount++;
    sessionTasbihTotal++;

    final completed = smartTasbihCount >= smartTasbihTarget;
    var advanced = false;
    var nextText = curItem.$1;

    if (completed) {
      smartTasbihRounds++;
      await _prefs?.setInt('smart_tasbih_rounds', smartTasbihRounds);
      if (autoAdvanceTasbih && all.length > 1) {
        smartTasbihIndex = (smartTasbihIndex + 1) % all.length;
        smartTasbihCount = 0;
        smartTasbihTarget = all[smartTasbihIndex].$3;
        nextText = all[smartTasbihIndex].$1;
        advanced = true;
        await _prefs?.setInt('smart_tasbih_index', smartTasbihIndex);
        await _prefs?.setInt('smart_tasbih_target', smartTasbihTarget);
      }
    }

    await _prefs?.setInt('smart_tasbih_count', smartTasbihCount);
    await _prefs?.setInt('session_tasbih_total', sessionTasbihTotal);
    notifyListeners();
    return (
      completed: completed,
      advanced: advanced,
      completedText: curItem.$1,
      nextText: nextText,
    );
  }

  Future<void> decrementSmartTasbih() async {
    if (smartTasbihCount <= 0) return;
    smartTasbihCount--;
    if (sessionTasbihTotal > 0) sessionTasbihTotal--;
    await _prefs?.setInt('smart_tasbih_count', smartTasbihCount);
    await _prefs?.setInt('session_tasbih_total', sessionTasbihTotal);
    notifyListeners();
  }

  Future<void> resetSmartTasbih() async {
    smartTasbihCount = 0;
    await _prefs?.setInt('smart_tasbih_count', 0);
    notifyListeners();
  }

  /// أوقات الفضيلة اليومية: الضحى، منتصف الليل الشرعي، الثلث الأخير لقيام الليل
  ({DateTime duhaStart, DateTime duhaEnd, DateTime midnight, DateTime lastThird})
      virtueTimesFor(DateTime date) {
    final today = calculatePrayersFor(date);
    final tomorrow = calculatePrayersFor(date.add(const Duration(days: 1)));
    final sunrise = today.firstWhere((e) => e.key == 'sunrise').time;
    final dhuhr = today.firstWhere((e) => e.key == 'dhuhr').time;
    final maghrib = today.firstWhere((e) => e.key == 'maghrib').time;
    final nextFajr = tomorrow.firstWhere((e) => e.key == 'fajr').time;
    final nightDuration = nextFajr.difference(maghrib);
    final midnight = maghrib.add(Duration(seconds: nightDuration.inSeconds ~/ 2));
    final lastThird =
        maghrib.add(Duration(seconds: (nightDuration.inSeconds * 2) ~/ 3));
    return (
      duhaStart: sunrise.add(const Duration(minutes: 15)),
      duhaEnd: dhuhr.subtract(const Duration(minutes: 15)),
      midnight: midnight,
      lastThird: lastThird,
    );
  }
}
