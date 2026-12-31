import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// نموذج صوت المؤذن (جميع الأصوات الـ ١٩ مدمجة بالكامل أوفلاين في v3.0.0)
class MuezzinVoice {
  final String id;
  final String name;
  final String origin;
  final String rawName; // اسم الملف داخل res/raw بدون الامتداد
  final bool isFajr;
  final bool isBundled;
  final String? downloadUrl;
  final int sizeKb;

  const MuezzinVoice({
    required this.id,
    required this.name,
    required this.origin,
    required this.rawName,
    this.isFajr = false,
    this.isBundled = true,
    this.downloadUrl,
    this.sizeKb = 550,
  });
}

/// نموذج نغمة إشعار الأذكار المخصصة
class DhikrToneOption {
  final String id;
  final String name;
  final String subtitle;

  const DhikrToneOption({
    required this.id,
    required this.name,
    required this.subtitle,
  });
}

/// نموذج نغمة ما قبل الأذان (قبل ١٠ دقائق افتراضياً)
class PreAzanToneOption {
  final String id;
  final String name;
  final String subtitle;

  const PreAzanToneOption({
    required this.id,
    required this.name,
    required this.subtitle,
  });
}

/// نموذج شكل بطاقة الذكر العائمة
class OverlayStyleOption {
  final String id;
  final String name;
  final int primaryHex;
  final int secondaryHex;
  final int borderHex;
  final int textHex;

  const OverlayStyleOption({
    required this.id,
    required this.name,
    required this.primaryHex,
    required this.secondaryHex,
    required this.borderHex,
    required this.textHex,
  });
}

class AzanCatalog {
  AzanCatalog._();

  /// ١٤ صوت مؤذن للصلوات العادية مدمجة ١٠٠٪ أوفلاين ومُوحَّدة بمستوى صوت عالٍ
  static const List<MuezzinVoice> bundledVoices = [
    MuezzinVoice(
      id: 'abdelbaset',
      name: 'الشيخ عبد الباسط عبد الصمد',
      origin: 'مصر — القاهرة (مدمج أوفلاين)',
      rawName: 'azan_abdelbaset',
      sizeKb: 592,
    ),
    MuezzinVoice(
      id: 'minshawi',
      name: 'الشيخ محمد صديق المنشاوي',
      origin: 'مصر — نبرة خاشعة (مدمج أوفلاين)',
      rawName: 'azan_minshawi',
      sizeKb: 737,
    ),
    MuezzinVoice(
      id: 'mustafa_ismail',
      name: 'الشيخ مصطفى إسماعيل',
      origin: 'مصر — مقام أصيل (مدمج أوفلاين)',
      rawName: 'azan_mustafa_ismail',
      sizeKb: 542,
    ),
    MuezzinVoice(
      id: 'nuinaa',
      name: 'الشيخ أحمد نعينع',
      origin: 'مصر — أداء مميز (مدمج أوفلاين)',
      rawName: 'azan_nuinaa',
      sizeKb: 600,
    ),
    MuezzinVoice(
      id: 'naqshbandi',
      name: 'الشيخ سيد النقشبندي',
      origin: 'مصر — صوت روحاني نادر (مدمج أوفلاين)',
      rawName: 'azan_naqshbandi',
      sizeKb: 808,
    ),
    MuezzinVoice(
      id: 'makkah',
      name: 'علي أحمد ملا — الحرم المكي',
      origin: 'مكة المكرمة (مدمج أوفلاين)',
      rawName: 'azan_makkah',
      sizeKb: 722,
    ),
    MuezzinVoice(
      id: 'hadrawi',
      name: 'فاروق حضراوي — الحرم المكي',
      origin: 'مكة المكرمة (مدمج أوفلاين)',
      rawName: 'azan_hadrawi',
      sizeKb: 819,
    ),
    MuezzinVoice(
      id: 'naif_feda',
      name: 'نايف فيدة — الحرم المكي',
      origin: 'مكة المكرمة (مدمج أوفلاين)',
      rawName: 'azan_naif_feda',
      sizeKb: 617,
    ),
    MuezzinVoice(
      id: 'raml',
      name: 'محمد خليل رمل — الحرم المكي',
      origin: 'مكة المكرمة (مدمج أوفلاين)',
      rawName: 'azan_raml',
      sizeKb: 562,
    ),
    MuezzinVoice(
      id: 'madinah',
      name: 'أذان المسجد النبوي الشريف',
      origin: 'المدينة المنورة (مدمج أوفلاين)',
      rawName: 'azan_madinah',
      sizeKb: 694,
    ),
    MuezzinVoice(
      id: 'afasy',
      name: 'الشيخ مشاري راشد العفاسي',
      origin: 'الكويت — صوت ندي (مدمج أوفلاين)',
      rawName: 'azan_afasy',
      sizeKb: 452,
    ),
    MuezzinVoice(
      id: 'qatami',
      name: 'الشيخ ناصر القطامي',
      origin: 'السعودية (مدمج أوفلاين)',
      rawName: 'azan_qatami',
      sizeKb: 386,
    ),
    MuezzinVoice(
      id: 'aqsa',
      name: 'ناجي قزاز — المسجد الأقصى',
      origin: 'القدس الشريف (مدمج أوفلاين)',
      rawName: 'azan_aqsa',
      sizeKb: 663,
    ),
    MuezzinVoice(
      id: 'albani',
      name: 'الشيخ ناصر الدين الألباني',
      origin: 'الأردن — أداء هادئ (مدمج أوفلاين)',
      rawName: 'azan_albani',
      sizeKb: 236,
    ),
  ];

  /// ٥ أصوات فجر مدمجة ١٠٠٪ أوفلاين بـ «الصلاة خير من النوم»
  static const List<MuezzinVoice> fajrVoices = [
    MuezzinVoice(
      id: 'fajr_makkah',
      name: 'أذان الفجر — الحرم المكي',
      origin: 'مكة المكرمة • الصلاة خير من النوم',
      rawName: 'azan_fajr_makkah',
      isFajr: true,
      sizeKb: 657,
    ),
    MuezzinVoice(
      id: 'fajr_cairo',
      name: 'أذان الفجر — القاهرة، مصر',
      origin: 'مصر • الصلاة خير من النوم',
      rawName: 'azan_fajr_cairo',
      isFajr: true,
      sizeKb: 723,
    ),
    MuezzinVoice(
      id: 'fajr_madinah',
      name: 'أذان الفجر — المسجد النبوي',
      origin: 'المدينة المنورة • الصلاة خير من النوم',
      rawName: 'azan_fajr_madinah',
      isFajr: true,
      sizeKb: 820,
    ),
    MuezzinVoice(
      id: 'fajr_kuwait',
      name: 'أذان الفجر — الكويت',
      origin: 'الكويت • الصلاة خير من النوم',
      rawName: 'azan_fajr_kuwait',
      isFajr: true,
      sizeKb: 618,
    ),
    MuezzinVoice(
      id: 'fajr_algeria',
      name: 'أذان الفجر — الجزائر',
      origin: 'الجزائر • الصلاة خير من النوم',
      rawName: 'azan_fajr_algeria',
      isFajr: true,
      sizeKb: 523,
    ),
  ];

  /// تم دمج جميع الأصوات أوفلاين بالكامل داخل التطبيق في v3.0.0
  static const List<MuezzinVoice> downloadableVoices = [];

  static List<MuezzinVoice> get allVoices => [
        ...bundledVoices,
        ...fajrVoices,
      ];

  /// دعم المعرفات القديمة (dl_*) للترقية السلسة من الإصدار v2.0.0
  static MuezzinVoice byId(String id) {
    final normalized = id.startsWith('dl_') ? id.substring(3) : id;
    return allVoices.firstWhere(
      (v) => v.id == id || v.id == normalized,
      orElse: () => bundledVoices.first,
    );
  }

  /// نغمات التذكير المخصصة قبل كل أذان (١٠ دقائق افتراضياً) — جميعها أوفلاين
  static const List<PreAzanToneOption> preAzanTones = [
    PreAzanToneOption(
      id: 'pre_azan_tone_takbeer',
      name: 'نغمة التنبيه المكية',
      subtitle: 'رنين ذهبي واضح ومهيب قبل الصلاة بـ ١٠ دقائق',
    ),
    PreAzanToneOption(
      id: 'pre_azan_tone_chime',
      name: 'أجراس السكينة',
      subtitle: 'نغمة متصاعدة دافئة تذكّرك بالوضوء والاستعداد',
    ),
    PreAzanToneOption(
      id: 'pre_azan_tone_dawn',
      name: 'إشراقة الفجر',
      subtitle: 'نغمة هادئة مشرقة مريحة للسمع',
    ),
    PreAzanToneOption(
      id: 'pre_azan_tone_soft',
      name: 'نداء لطيف',
      subtitle: 'نغمة ناعمة قصيرة بدون إزعاج',
    ),
    PreAzanToneOption(
      id: 'azan_pre_alert',
      name: 'النغمة الكلاسيكية',
      subtitle: 'تنبيه التطبيق الأساسي السابق',
    ),
    PreAzanToneOption(
      id: 'system',
      name: 'نغمة الهاتف الافتراضية',
      subtitle: 'استخدام نغمة إشعارات الجهاز',
    ),
    PreAzanToneOption(
      id: 'none',
      name: 'صامت (إشعار مرئي فقط)',
      subtitle: 'إظهار التذكير بدون صوت',
    ),
  ];

  static PreAzanToneOption preAzanToneById(String id) =>
      preAzanTones.firstWhere((e) => e.id == id, orElse: () => preAzanTones.first);

  /// نغمات تنبيه الأذكار العائمة والإشعارات
  static const List<DhikrToneOption> dhikrTones = [
    DhikrToneOption(
      id: 'breeze',
      name: 'نسمة إيمانية',
      subtitle: 'جرس توافقي دافئ ومريح للأذن',
    ),
    DhikrToneOption(
      id: 'fajr',
      name: 'رنين الفجر',
      subtitle: 'نغمة صاعدة هادئة بنمط مشرق',
    ),
    DhikrToneOption(
      id: 'serenity',
      name: 'قطرة سكينة',
      subtitle: 'رنين قصير ناعم وغير مزعج',
    ),
    DhikrToneOption(
      id: 'soft',
      name: 'وتر هادئ',
      subtitle: 'تدرج دافئ لطيف في الخلفية',
    ),
    DhikrToneOption(
      id: 'system',
      name: 'نغمة النظام الافتراضية',
      subtitle: 'استخدام نغمة إشعارات الهاتف',
    ),
    DhikrToneOption(
      id: 'none',
      name: 'صامت تماماً',
      subtitle: 'إظهار الذكر بصمت بدون صوت',
    ),
  ];

  /// 8 تصميمات فاخرة لبطاقة الذكر العائمة فوق التطبيقات
  static const List<OverlayStyleOption> overlayStyles = [
    OverlayStyleOption(
      id: 'emerald',
      name: 'زمردي ملكي',
      primaryHex: 0xFF0E6E54,
      secondaryHex: 0xFF04261D,
      borderHex: 0xFFE5C467,
      textHex: 0xFFFFFFFF,
    ),
    OverlayStyleOption(
      id: 'kaaba',
      name: 'الكعبة والذهب',
      primaryHex: 0xFF181510,
      secondaryHex: 0xFF050403,
      borderHex: 0xFFF0C85A,
      textHex: 0xFFFFFDF5,
    ),
    OverlayStyleOption(
      id: 'nabawi',
      name: 'المسجد النبوي',
      primaryHex: 0xFF106B50,
      secondaryHex: 0xFF05281E,
      borderHex: 0xFF90E0C0,
      textHex: 0xFFFFFFFF,
    ),
    OverlayStyleOption(
      id: 'obsidian',
      name: 'أوبسيديان ليلي',
      primaryHex: 0xFF1B1E21,
      secondaryHex: 0xFF08090A,
      borderHex: 0xFFD4AF5A,
      textHex: 0xFFFAF8F2,
    ),
    OverlayStyleOption(
      id: 'ivory',
      name: 'عاجي كلاسيكي',
      primaryHex: 0xFFFFFDF7,
      secondaryHex: 0xFFEFE4C9,
      borderHex: 0xFF0D614A,
      textHex: 0xFF132A22,
    ),
    OverlayStyleOption(
      id: 'midnight',
      name: 'أزرق لازوردي',
      primaryHex: 0xFF142C56,
      secondaryHex: 0xFF071124,
      borderHex: 0xFFDEC068,
      textHex: 0xFFF4F8FF,
    ),
    OverlayStyleOption(
      id: 'amber',
      name: 'عنبر وعود',
      primaryHex: 0xFF5C3515,
      secondaryHex: 0xFF211105,
      borderHex: 0xFFF0B865,
      textHex: 0xFFFFF8EE,
    ),
    OverlayStyleOption(
      id: 'rose',
      name: 'ورد دمشقي',
      primaryHex: 0xFF5B2336,
      secondaryHex: 0xFF200B13,
      borderHex: 0xFFE9B2BE,
      textHex: 0xFFFFF5F8,
    ),
  ];

  static Future<String?> localFilePathFor(String voiceId) async {
    if (kIsWeb) return null;
    try {
      final base = await getApplicationDocumentsDirectory();
      final f = File('${base.path}/adhans/$voiceId.mp3');
      if (await f.exists() && await f.length() > 10000) return f.path;
    } catch (_) {}
    return null;
  }

  static Future<Set<String>> getDownloadedVoiceIds() async => {};
}
