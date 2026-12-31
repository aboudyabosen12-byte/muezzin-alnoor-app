import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/azan_bridge.dart';
import '../../core/services/hijri_date_service.dart';
import '../../core/services/muezzin_controller.dart';
import '../../core/services/overlay_bridge.dart';
import '../../core/services/prayer_times_service.dart';
import '../../core/widgets/islamic_card.dart';
import '../settings/azan_settings_screen.dart';
import '../settings/settings_screen.dart';

/// الواجهة الرئيسية لتطبيق «المؤذن» — تصميم ملكي فاخر بصور الكعبة والمساجد
class HomeAzanScreen extends StatefulWidget {
  final MuezzinController ctrl;
  final ValueChanged<int> onNavigateTab;

  const HomeAzanScreen({
    super.key,
    required this.ctrl,
    required this.onNavigateTab,
  });

  @override
  State<HomeAzanScreen> createState() => _HomeAzanScreenState();
}

class _HomeAzanScreenState extends State<HomeAzanScreen>
    with WidgetsBindingObserver {
  Timer? _ticker;
  DateTime _now = DateTime.now();
  bool _canOverlay = true;

  MuezzinController get c => widget.ctrl;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkOverlay();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkOverlay();
  }

  Future<void> _checkOverlay() async {
    final ok = await OverlayBridge.canDrawOverlays();
    if (mounted && ok != _canOverlay) setState(() => _canOverlay = ok);
  }

  Future<void> _copyTodayTimes(List<PrayerTimeEntry> times, String hijriStr) async {
    final buf = StringBuffer()
      ..writeln('۞ مواقيت الصلاة اليوم — تطبيق المؤذن')
      ..writeln('المدينة: ${c.cityName}')
      ..writeln('التاريخ الهجري: $hijriStr')
      ..writeln('─────────────────');
    for (final p in times) {
      buf.writeln('${p.name}: ${AppConstants.formatPrayerTime(p.time)}');
    }
    buf.writeln('─────────────────');
    buf.write('تطوير ${AppConstants.developerName} (${AppConstants.developerPhone})');
    await Clipboard.setData(ClipboardData(text: buf.toString()));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم نسخ مواقيت الصلاة اليوم للمشاركة ✓')),
      );
    }
  }

  void _pickCity() {
    var query = '';
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final filtered = PrayerTimesService.cities
              .where((city) => query.isEmpty || city.name.contains(query))
              .toList();
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.72,
            maxChildSize: 0.92,
            builder: (_, scrollCtrl) => Column(
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(
                    'اختر المحافظة أو المدينة',
                    style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: TextField(
                    onChanged: (v) => setSheet(() => query = v.trim()),
                    decoration: InputDecoration(
                      hintText: 'ابحث باسم المدينة...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const Divider(height: 8),
                Expanded(
                  child: ListView.builder(
                    controller: scrollCtrl,
                    itemCount: filtered.length,
                    itemBuilder: (_, idx) {
                      final city = filtered[idx];
                      final sel = city.name == c.cityName;
                      return ListTile(
                        leading: Icon(
                          sel ? Icons.check_circle_rounded : Icons.location_city_rounded,
                          color: sel ? Theme.of(ctx).colorScheme.primary : null,
                        ),
                        title: Text(city.name,
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        trailing: Text(
                          'UTC+${AppConstants.toArabicDigits(city.utcOffset.toInt())}',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        onTap: () {
                          c.setCity(city.name, city.latitude, city.longitude, city.utcOffset);
                          Navigator.pop(ctx);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _modeLabel(String mode) {
    switch (mode) {
      case 'full':
        return 'أذان';
      case 'short':
        return 'قصير';
      case 'vibrate':
        return 'اهتزاز';
      default:
        return 'صامت';
    }
  }

  IconData _modeIcon(String mode) {
    switch (mode) {
      case 'full':
        return Icons.notifications_active_rounded;
      case 'short':
        return Icons.notifications_rounded;
      case 'vibrate':
        return Icons.vibration_rounded;
      default:
        return Icons.notifications_off_outlined;
    }
  }

  IconData _prayerIcon(String key) {
    switch (key) {
      case 'fajr':
        return Icons.wb_twilight_rounded;
      case 'sunrise':
        return Icons.wb_sunny_outlined;
      case 'dhuhr':
        return Icons.wb_sunny_rounded;
      case 'asr':
        return Icons.light_mode_rounded;
      case 'maghrib':
        return Icons.nights_stay_outlined;
      default:
        return Icons.nights_stay_rounded;
    }
  }

  void _cyclePrayerMode(String key) {
    const order = ['full', 'short', 'vibrate', 'silent'];
    final cur = c.modeForPrayer(key);
    final next = order[(order.indexOf(cur) + 1) % order.length];
    c.updateAzanSettings(prayerKeyMode: key, prayerModeValue: next);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final times = c.calculatePrayersFor(_now);
    final info = c.nextPrayerInfo(_now);
    final hijri = HijriDateService.fromGregorian(_now, dayAdjustment: c.hijriAdjustDays);
    final occasion = HijriDateService.upcomingOccasion(hijri);
    final qibla = PrayerTimesService.qiblaBearing(c.latitude, c.longitude);

    final totalSpan = info.next.time.difference(info.previous.time).inSeconds.clamp(1, 86400);
    final elapsed = _now.difference(info.previous.time).inSeconds.clamp(0, totalSpan);
    final progress = elapsed / totalSpan;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: cs.secondary, width: 1.4),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8.5),
                child: Image.asset('assets/images/app_logo.png', fit: BoxFit.cover),
              ),
            ),
            const SizedBox(width: 10),
            const Text(AppConstants.appName),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'تغيير المدينة',
            icon: const Icon(Icons.location_on_rounded),
            onPressed: _pickCity,
          ),
          IconButton(
            tooltip: 'الإعدادات',
            icon: const Icon(Icons.settings_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => SettingsScreen(ctrl: c)),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
        children: [
          // البطاقة الملكية الرئيسية: الساعة + التاريخ + حلقة العدّاد التنازلي
          IslamicHeroCard(
            palette: c.palette,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    InkWell(
                      onTap: _pickCity,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.location_on_rounded, color: cs.secondary, size: 15),
                            const SizedBox(width: 4),
                            Text(
                              c.cityName.split('،').first,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(Icons.keyboard_arrow_down_rounded,
                                color: Colors.white70, size: 16),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      AppConstants.formatPrayerTime(_now, showSeconds: true),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '${hijri.formatArabic()}  •  ${HijriDate.formatGregorianArabic(_now, includeWeekday: false)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                              color: cs.secondary.withValues(alpha: 0.24),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'الصلاة القادمة',
                              style: TextStyle(
                                color: cs.secondary,
                                fontWeight: FontWeight.w800,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            info.next.name,
                            style: const TextStyle(
                              fontFamily: 'Amiri',
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 38,
                              height: 1.05,
                            ),
                          ),
                          Text(
                            AppConstants.formatPrayerTime(info.next.time),
                            style: TextStyle(
                              color: cs.secondary,
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                          if (occasion != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                occasion,
                                style: const TextStyle(color: Colors.white70, fontSize: 11),
                              ),
                            ),
                        ],
                      ),
                    ),
                    // حلقة العدّاد التنازلي الذهبية المتحركة
                    SizedBox(
                      width: 118,
                      height: 118,
                      child: CustomPaint(
                        painter: _CountdownRingPainter(
                          progress: progress,
                          gold: cs.secondary,
                        ),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'متبقٍ',
                                style: TextStyle(color: Colors.white70, fontSize: 11),
                              ),
                              Text(
                                AppConstants.formatCountdown(info.remaining),
                                style: TextStyle(
                                  color: cs.secondary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: cs.secondary,
                          foregroundColor: const Color(0xFF141106),
                        ),
                        onPressed: () {
                          final v = info.next.key == 'fajr'
                              ? c.activeFajrMuezzin
                              : c.activeMuezzin;
                          AzanBridge.instance.previewAzan(
                            rawName: v.rawName,
                            muezzinName: v.name,
                            prayerName: info.next.name,
                            prayerKey: info.next.key,
                            openScreen: true,
                            bgStyle: c.azanBgStyle,
                            volumePercent: c.azanVolumePercent,
                            loudBoost: c.azanLoudBoost,
                          );
                        },
                        icon: const Icon(Icons.volume_up_rounded, size: 18),
                        label: const Text('معاينة الأذان الآن',
                            style: TextStyle(fontSize: 12.5)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.45)),
                      ),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => AzanSettingsScreen(ctrl: c)),
                      ),
                      icon: const Icon(Icons.tune_rounded, size: 17),
                      label: const Text('المؤذن', style: TextStyle(fontSize: 12.5)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // شريط تتبع الصلوات اليومية وسلسلة الالتزام
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: cs.primary.withValues(alpha: 0.14),
                    foregroundColor: cs.primary,
                    child: Text(
                      '${AppConstants.toArabicDigits(c.prayedToday.length)}/٥',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'صلواتي اليوم',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                        ),
                        Text(
                          c.prayedToday.length == 5
                              ? 'ما شاء الله! أتممت صلوات اليوم كاملة 🌟'
                              : 'المؤذن الحالي: ${c.activeMuezzin.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  if (c.salahStreak > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: cs.secondary.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '🔥 ${AppConstants.toArabicDigits(c.salahStreak)} يوم',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 11.5,
                          color: cs.primary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // مواقيت الصلوات الست + تبديل وضع كل صلاة + علامة أداء الصلاة + اختبار الصوت
          ...times.map((p) {
            final isNext = p.key == info.next.key;
            final isObligatory = p.key != 'sunrise';
            final prayed = c.prayedToday.contains(p.key);
            final mode = c.modeForPrayer(p.key);
            return Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Card(
                color: isNext
                    ? cs.primaryContainer.withValues(alpha: 0.55)
                    : prayed
                        ? const Color(0xFF0E6E54).withValues(alpha: 0.08)
                        : null,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: isNext
                      ? BorderSide(color: cs.secondary, width: 1.6)
                      : prayed
                          ? const BorderSide(color: Color(0xFF0E6E54), width: 1.0)
                          : BorderSide.none,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: isNext
                            ? cs.primary
                            : cs.secondary.withValues(alpha: 0.16),
                        foregroundColor: isNext ? Colors.white : cs.secondary,
                        child: Icon(_prayerIcon(p.key), size: 20),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  p.name,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15.5,
                                    color: isNext ? cs.primary : null,
                                  ),
                                ),
                                if (isNext) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 1.5),
                                    decoration: BoxDecoration(
                                      color: cs.secondary,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text(
                                      'القادمة',
                                      style: TextStyle(
                                        color: Color(0xFF141106),
                                        fontWeight: FontWeight.w800,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              AppConstants.formatPrayerTime(p.time),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                color: isNext ? cs.primary : cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (isObligatory) ...[
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _cyclePrayerMode(p.key),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                              color: cs.primary.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(_modeIcon(mode), size: 14, color: cs.primary),
                                const SizedBox(width: 4),
                                Text(
                                  _modeLabel(mode),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: cs.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: prayed ? 'تمت الصلاة' : 'تم أداؤها',
                          icon: Icon(
                            prayed
                                ? Icons.check_circle_rounded
                                : Icons.check_circle_outline_rounded,
                            color: prayed
                                ? const Color(0xFF0E6E54)
                                : cs.onSurfaceVariant,
                            size: 24,
                          ),
                          onPressed: () => c.togglePrayedToday(p.key),
                        ),
                      ] else
                        Text(
                          'إشراق',
                          style: TextStyle(
                            color: cs.onSurfaceVariant,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 8),

          // بطاقة بوصلة القبلة الشريفة
          Card(
            child: ListTile(
              leading: SizedBox(
                width: 50,
                height: 50,
                child: CustomPaint(
                  painter: _QiblaPainter(
                    bearingDeg: qibla,
                    primary: cs.primary,
                    gold: cs.secondary,
                  ),
                ),
              ),
              title: const Text(
                'اتجاه القبلة الشريفة',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
              subtitle: Text(
                'من مدينة ${c.cityName.split('،').first} نحو الكعبة المشرفة',
                style: const TextStyle(fontSize: 11.5),
              ),
              trailing: Text(
                '${AppConstants.toArabicDigits(qibla.round())}°',
                style: TextStyle(
                  color: cs.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 19,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // بطاقة أوقات الفضيلة اليومية (الضحى • منتصف الليل • الثلث الأخير)
          Builder(
            builder: (_) {
              final vt = c.virtueTimesFor(_now);
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.nights_stay_rounded,
                              color: cs.secondary, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'أوقات الفضيلة وقيام الليل',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                              color: cs.primary,
                            ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            onPressed: () => _copyTodayTimes(
                                times, hijri.formatArabic()),
                            icon: const Icon(Icons.copy_rounded, size: 16),
                            label: const Text('نسخ المواقيت',
                                style: TextStyle(fontSize: 11.5)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _VirtuePill(
                              label: 'بداية الضحى',
                              time: AppConstants.formatPrayerTime(vt.duhaStart),
                              cs: cs,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _VirtuePill(
                              label: 'منتصف الليل',
                              time: AppConstants.formatPrayerTime(vt.midnight),
                              cs: cs,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _VirtuePill(
                              label: 'الثلث الأخير',
                              time: AppConstants.formatPrayerTime(vt.lastThird),
                              cs: cs,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),

          // اختصارات سريعة
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => widget.onNavigateTab(2),
                  icon: const Icon(Icons.radio_rounded, size: 18),
                  label: const Text('الراديو', style: TextStyle(fontSize: 12)),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => widget.onNavigateTab(3),
                  icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: const Text('الأذكار', style: TextStyle(fontSize: 12)),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => widget.onNavigateTab(4),
                  icon: const Icon(Icons.fingerprint_rounded, size: 18),
                  label: const Text('المسبحة', style: TextStyle(fontSize: 12)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (!_canOverlay)
            Card(
              color: cs.secondaryContainer.withValues(alpha: 0.45),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: cs.secondary, width: 1.3),
              ),
              child: ListTile(
                leading: Icon(Icons.layers_rounded, color: cs.secondary),
                title: const Text(
                  'فعّل ظهور الذكر عائماً فوق التطبيقات',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
                subtitle: const Text(
                  'اضغط للسماح بالعرض فوق واتساب وتيك توك وباقي التطبيقات',
                  style: TextStyle(fontSize: 11),
                ),
                trailing: FilledButton.tonal(
                  onPressed: () => OverlayBridge.requestOverlayPermission(),
                  child: const Text('تفعيل'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _VirtuePill extends StatelessWidget {
  final String label;
  final String time;
  final ColorScheme cs;

  const _VirtuePill({
    required this.label,
    required this.time,
    required this.cs,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: cs.primaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outline.withValues(alpha: 0.5)),
      ),
      child: Column(
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 2),
          Text(
            time,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: cs.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _CountdownRingPainter extends CustomPainter {
  final double progress;
  final Color gold;

  _CountdownRingPainter({required this.progress, required this.gold});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 6;

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7,
    );
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.02, 1.0),
      false,
      Paint()
        ..color = gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _CountdownRingPainter old) =>
      old.progress != progress || old.gold != gold;
}

class _QiblaPainter extends CustomPainter {
  final double bearingDeg;
  final Color primary;
  final Color gold;

  _QiblaPainter({
    required this.bearingDeg,
    required this.primary,
    required this.gold,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 2;
    canvas.drawCircle(c, r, Paint()..color = primary.withValues(alpha: 0.12));
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = gold.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
    final rad = (bearingDeg - 90) * math.pi / 180.0;
    final tip = Offset(c.dx + math.cos(rad) * (r - 5), c.dy + math.sin(rad) * (r - 5));
    final p1 = Offset(c.dx + math.cos(rad + math.pi / 2) * 4.5, c.dy + math.sin(rad + math.pi / 2) * 4.5);
    final p2 = Offset(c.dx + math.cos(rad - math.pi / 2) * 4.5, c.dy + math.sin(rad - math.pi / 2) * 4.5);
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(p1.dx, p1.dy)
        ..lineTo(p2.dx, p2.dy)
        ..close(),
      Paint()..color = gold,
    );
    canvas.drawCircle(c, 3.5, Paint()..color = primary);
  }

  @override
  bool shouldRepaint(covariant _QiblaPainter old) => old.bearingDeg != bearingDeg;
}
