/// ثوابت تطبيق «المؤذن» (الإصدار المستقل 3.0.0)
class AppConstants {
  AppConstants._();

  static const String appName = 'المؤذن';
  static const String appTagline =
      '١٩ صوت مؤذن أوفلاين بالكامل، صوت أذان عالٍ ومعزّز، نغمة مخصصة قبل الأذان بـ ١٠ دقائق، راديو يعمل في الخلفية بإشعار تحكم، ومسبحة ذكية متطورة';
  static const String appVersion = '3.0.0';

  // بيانات مطور التطبيق
  static const String developerName = 'عبده هانى';
  static const String developerPhone = '01003454792';
  static const String developerPhoneIntl = '+201003454792';
  static const String developerWhatsapp = 'https://wa.me/201003454792';
  static const String developerRole = 'مطور ومصمم التطبيق';

  static const List<int> notificationIntervals = [1, 3, 5, 10, 15, 30, 60, 120, 180];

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

/// خيارات خلفيات الكعبة والمساجد لشاشة الأذان
class AzanBackgroundOption {
  final String id;
  final String name;
  final String subtitle;
  final String assetPath;

  const AzanBackgroundOption({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.assetPath,
  });

  static const List<AzanBackgroundOption> all = [
    AzanBackgroundOption(
      id: 'auto',
      name: 'تلقائي حسب الصلاة',
      subtitle: 'تبدّل تلقائي بين الكعبة والنبوي والأقصى والقاهرة',
      assetPath: 'assets/images/azan_bg_makkah.jpg',
    ),
    AzanBackgroundOption(
      id: 'makkah',
      name: 'الكعبة المشرفة',
      subtitle: 'المسجد الحرام — مكة المكرمة ليلاً',
      assetPath: 'assets/images/azan_bg_makkah.jpg',
    ),
    AzanBackgroundOption(
      id: 'madinah',
      name: 'المسجد النبوي الشريف',
      subtitle: 'القبة الخضراء والهلال — المدينة المنورة',
      assetPath: 'assets/images/azan_bg_madinah.jpg',
    ),
    AzanBackgroundOption(
      id: 'aqsa',
      name: 'المسجد الأقصى المبارك',
      subtitle: 'قبة الصخرة المشرفة — القدس الشريف',
      assetPath: 'assets/images/azan_bg_aqsa.jpg',
    ),
    AzanBackgroundOption(
      id: 'fajr',
      name: 'مسجد القاهرة التاريخي',
      subtitle: 'مآذن القاهرة وقت الفجر الساحر',
      assetPath: 'assets/images/azan_bg_fajr.jpg',
    ),
  ];

  static AzanBackgroundOption byId(String id) =>
      all.firstWhere((e) => e.id == id, orElse: () => all.first);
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
