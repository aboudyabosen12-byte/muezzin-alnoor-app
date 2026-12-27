/// ثوابت تطبيق المؤذن النور (الإصدار المستقل 1.0.0)
class AppConstants {
  AppConstants._();

  static const String appName = 'المؤذن النور';
  static const String appTagline =
      'مؤذن تلقائي مستقل بأصوات المشايخ، إذاعة القرآن المباشرة، أذكار عائمة بنغمات مخصصة، وتقويم هجري وميلادي';
  static const String appVersion = '1.0.0';

  // بيانات مطور التطبيق
  static const String developerName = 'عبده هانى';
  static const String developerPhone = '01003454792';
  static const String developerPhoneIntl = '+201003454792';
  static const String developerWhatsapp = 'https://wa.me/201003454792';
  static const String developerRole = 'مطور ومصمم التطبيق';

  static const List<int> notificationIntervals = [1, 5, 10, 15, 30, 60, 120, 180];

  static String toArabicDigits(Object value) {
    const western = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    const eastern = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    var out = value.toString();
    for (var i = 0; i < 10; i++) {
      out = out.replaceAll(western[i], eastern[i]);
    }
    return out;
  }

  static String formatPrayerTime(DateTime t, {bool showSeconds = false}) {
    final suffix = t.hour >= 12 ? 'م' : 'ص';
    final h12 = t.hour == 0 ? 12 : (t.hour > 12 ? t.hour - 12 : t.hour);
    final m = t.minute.toString().padLeft(2, '0');
    if (showSeconds) {
      final s = t.second.toString().padLeft(2, '0');
      return '${toArabicDigits(h12)}:${toArabicDigits(m)}:${toArabicDigits(s)} $suffix';
    }
    return '${toArabicDigits(h12)}:${toArabicDigits(m)} $suffix';
  }

  static String formatCountdown(Duration d) {
    final total = d.isNegative ? Duration.zero : d;
    final h = total.inHours.toString().padLeft(2, '0');
    final m = total.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = total.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '${toArabicDigits(h)}:${toArabicDigits(m)}:${toArabicDigits(s)}';
  }
}

/// طرق حساب مواقيت الصلاة العالمية المعتمدة
class CalculationMethodOption {
  final String id;
  final String name;
  final double fajrAngle;
  final double ishaAngle;

  const CalculationMethodOption({
    required this.id,
    required this.name,
    required this.fajrAngle,
    required this.ishaAngle,
  });

  static const List<CalculationMethodOption> all = [
    CalculationMethodOption(
      id: 'egypt',
      name: 'الهيئة المصرية العامة للمساحة',
      fajrAngle: 19.5,
      ishaAngle: 17.5,
    ),
    CalculationMethodOption(
      id: 'makkah',
      name: 'أم القرى — مكة المكرمة',
      fajrAngle: 18.5,
      ishaAngle: 18.0,
    ),
    CalculationMethodOption(
      id: 'mwl',
      name: 'رابطة العالم الإسلامي',
      fajrAngle: 18.0,
      ishaAngle: 17.0,
    ),
    CalculationMethodOption(
      id: 'kuwait',
      name: 'وزارة الأوقاف الكويتية',
      fajrAngle: 18.0,
      ishaAngle: 17.5,
    ),
    CalculationMethodOption(
      id: 'dubai',
      name: 'الإمارات / دبي',
      fajrAngle: 18.2,
      ishaAngle: 18.2,
    ),
    CalculationMethodOption(
      id: 'morocco',
      name: 'المغرب / الجزائر / تونس',
      fajrAngle: 19.0,
      ishaAngle: 17.0,
    ),
  ];

  static CalculationMethodOption byId(String id) =>
      all.firstWhere((e) => e.id == id, orElse: () => all.first);
}
