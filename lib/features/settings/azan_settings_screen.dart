import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/azan_bridge.dart';
import '../../core/services/azan_catalog.dart';
import '../../core/services/muezzin_controller.dart';
import '../../core/services/overlay_bridge.dart';
import '../../core/widgets/islamic_card.dart';

/// شاشة إعدادات المؤذن الكاملة v3.0.0:
/// - جميع أصوات المؤذنين الـ ١٩ أوفلاين بالكامل (١٤ عادي + ٥ فجر)
/// - تحكم في علو صوت الأذان والتعزيز الصوتي (Loudness Boost)
/// - نغمات مخصصة لتذكير ما قبل الأذان (قبل ١٠ دقائق افتراضياً) مع معاينة فورية
/// - بطاقة ضمان عمل الأذان الدائم بدون الحاجة لفتح التطبيق
class AzanSettingsScreen extends StatefulWidget {
  final MuezzinController ctrl;

  const AzanSettingsScreen({super.key, required this.ctrl});

  @override
  State<AzanSettingsScreen> createState() => _AzanSettingsScreenState();
}

class _AzanSettingsScreenState extends State<AzanSettingsScreen>
    with WidgetsBindingObserver {
  String? _previewingId;
  bool _exactAllowed = true;
  bool _batteryIgnored = true;
  StreamSubscription<bool>? _stateSub;

  MuezzinController get c => widget.ctrl;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkAlwaysOnStatus();
    _stateSub = AzanBridge.instance.azanPlayingStream.listen((playing) {
      if (!playing && mounted && _previewingId != null) {
        setState(() => _previewingId = null);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stateSub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkAlwaysOnStatus();
    }
  }

  Future<void> _checkAlwaysOnStatus() async {
    final exact = await OverlayBridge.canScheduleExactAlarms();
    final battery = await OverlayBridge.isIgnoringBatteryOptimizations();
    if (mounted) {
      setState(() {
        _exactAllowed = exact;
        _batteryIgnored = battery;
      });
    }
  }

  Future<void> _preview(MuezzinVoice v, {bool openScreen = false}) async {
    if (_previewingId == v.id && !openScreen) {
      await AzanBridge.instance.stopAzan();
      if (mounted) setState(() => _previewingId = null);
      return;
    }
    if (mounted) setState(() => _previewingId = v.id);
    await AzanBridge.instance.previewAzan(
      rawName: v.rawName,
      muezzinName: v.name,
      prayerName: v.isFajr ? 'الفجر' : 'الظهر',
      prayerKey: v.isFajr ? 'fajr' : 'dhuhr',
      openScreen: openScreen,
      bgStyle: c.azanBgStyle,
      volumePercent: c.azanVolumePercent,
      loudBoost: c.azanLoudBoost,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const prayers = [
      ('fajr', 'الفجر'),
      ('dhuhr', 'الظهر'),
      ('asr', 'العصر'),
      ('maghrib', 'المغرب'),
      ('isha', 'العشاء'),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('إعدادات المؤذن والأصوات'),
        actions: [
          if (_previewingId != null)
            IconButton(
              tooltip: 'إيقاف المعاينة',
              icon: const Icon(Icons.stop_circle_rounded),
              onPressed: () {
                AzanBridge.instance.stopAzan();
                setState(() => _previewingId = null);
              },
            ),
        ],
      ),
      body: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final active = c.activeMuezzin;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
            children: [
              IslamicHeroCard(
                palette: c.palette,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.mosque_rounded, color: cs.secondary, size: 32),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'الأذان التلقائي الدائم',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                              Text(
                                '${active.name} • ١٩ صوت أوفلاين',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: cs.secondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: c.azanEnabled,
                          onChanged: (v) => c.updateAzanSettings(enabled: v),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: cs.secondary,
                              foregroundColor: const Color(0xFF141106),
                            ),
                            onPressed: () => _preview(active, openScreen: true),
                            icon: const Icon(Icons.fullscreen_rounded),
                            label: const Text('اختبر شاشة الأذان الآن'),
                          ),
                        ),
                        if (_previewingId != null) ...[
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFC22B30),
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () {
                              AzanBridge.instance.stopAzan();
                              setState(() => _previewingId = null);
                            },
                            icon: const Icon(Icons.stop_rounded),
                            label: const Text('إيقاف'),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // ضمان استمرار الأذان للأبد حتى بدون فتح التطبيق
              _Sec('ضمان استمرار الأذان تلقائياً على طول'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(
                        Icons.verified_user_rounded,
                        color: (_exactAllowed && _batteryIgnored)
                            ? const Color(0xFF0E6E54)
                            : cs.secondary,
                      ),
                      title: const Text(
                        'جدولة ذاتية مستمرة ٧ أيام للأمام',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                      ),
                      subtitle: const Text(
                        'يعيد المؤذن حساب وجدولة الصلوات تلقائياً مع كل أذان وفي منتصف الليل وبعد إعادة تشغيل الهاتف.',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                    if (!_exactAllowed) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: Icon(Icons.alarm_on_rounded, color: cs.error),
                        title: const Text(
                          'فعّل إذن المنبهات الدقيقة',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                        ),
                        subtitle: const Text('ضروري ليؤذن التطبيق في الثانية المحددة'),
                        trailing: FilledButton.tonal(
                          onPressed: () => OverlayBridge.requestExactAlarmPermission(),
                          child: const Text('تفعيل'),
                        ),
                      ),
                    ],
                    if (!_batteryIgnored) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: Icon(Icons.battery_saver_rounded, color: cs.secondary),
                        title: const Text(
                          'استثناء التطبيق من توفير البطارية',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                        ),
                        subtitle: const Text('حتى لا يوقف النظام الأذان أو الراديو في الخلفية'),
                        trailing: FilledButton.tonal(
                          onPressed: () => OverlayBridge.requestIgnoreBatteryOptimizations(),
                          child: const Text('السماح'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // صوت الأذان العالي والتعزيز الصوتي
              _Sec('صوت الأذان العالي والتعزيز الصوتي'),
              Card(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'قوة صوت الأذان (قناة المنبه)',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(
                              color: cs.primary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${AppConstants.toArabicDigits(c.azanVolumePercent)}%',
                              style: TextStyle(
                                color: cs.primary,
                                fontWeight: FontWeight.w900,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Slider(
                      value: c.azanVolumePercent.toDouble(),
                      min: 50,
                      max: 100,
                      divisions: 10,
                      label: '${AppConstants.toArabicDigits(c.azanVolumePercent)}%',
                      onChanged: (v) =>
                          c.updateAzanSettings(volumePercent: v.round()),
                    ),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Text(
                        'يرفع التطبيق صوت المنبه مؤقتاً أثناء الأذان ثم يعيده لمستواه السابق بعد الانتهاء.',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text(
                        'تعزيز علو ونقاء الصوت (Loudness Boost)',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: const Text(
                        'يزيد وضوح وارتفاع صوت جميع المؤذنين بمقدار +7 dB تلقائياً',
                        style: TextStyle(fontSize: 11.5),
                      ),
                      value: c.azanLoudBoost,
                      onChanged: (v) => c.updateAzanSettings(loudBoost: v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // تذكير ونغمة ما قبل الأذان (١٠ دقائق افتراضياً)
              _Sec('تذكير ونغمة ما قبل الأذان (قبل ١٠ دقائق)'),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text('تفعيل التنبيه قبل كل أذان',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text(c.preAzanEnabled
                          ? 'قبل الصلاة بـ ${AppConstants.toArabicDigits(c.preAzanMinutes)} دقائق • ${AzanCatalog.preAzanToneById(c.preAzanToneId).name}'
                          : 'متوقف'),
                      value: c.preAzanEnabled,
                      onChanged: (v) => c.updateAzanSettings(preEnabled: v),
                    ),
                    if (c.preAzanEnabled) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                        child: Wrap(
                          spacing: 8,
                          children: [5, 10, 15, 20, 30].map((m) {
                            return ChoiceChip(
                              label: Text('${AppConstants.toArabicDigits(m)} د'),
                              selected: c.preAzanMinutes == m,
                              onSelected: (_) =>
                                  c.updateAzanSettings(preMinutes: m),
                            );
                          }).toList(),
                        ),
                      ),
                      const Divider(height: 1),
                      ...AzanCatalog.preAzanTones.map((tone) {
                        final sel = c.preAzanToneId == tone.id;
                        return Column(
                          children: [
                            ListTile(
                              onTap: () =>
                                  c.updateAzanSettings(preToneId: tone.id),
                              leading: Icon(
                                sel
                                    ? Icons.check_circle_rounded
                                    : Icons.music_note_rounded,
                                color: sel ? cs.primary : cs.onSurfaceVariant,
                              ),
                              title: Text(
                                tone.name,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 13),
                              ),
                              subtitle: Text(tone.subtitle,
                                  style: const TextStyle(fontSize: 11)),
                              trailing: tone.id == 'none'
                                  ? null
                                  : IconButton(
                                      tooltip: 'استماع للنغمة',
                                      icon: Icon(
                                        Icons.play_circle_fill_rounded,
                                        color: cs.secondary,
                                        size: 28,
                                      ),
                                      onPressed: () => AzanBridge.instance
                                          .previewPreAzanTone(tone.id),
                                    ),
                            ),
                            if (tone.id != AzanCatalog.preAzanTones.last.id)
                              const Divider(height: 1),
                          ],
                        );
                      }),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              _Sec('خلفية شاشة الأذان (صور الكعبة والمساجد)'),
              SizedBox(
                height: 162,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: AzanBackgroundOption.all.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, idx) {
                    final bg = AzanBackgroundOption.all[idx];
                    final sel = c.azanBgStyle == bg.id;
                    return GestureDetector(
                      onTap: () => c.updateAzanSettings(bgStyle: bg.id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 112,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: sel ? cs.secondary : cs.outline,
                            width: sel ? 2.5 : 1,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.asset(bg.assetPath, fit: BoxFit.cover),
                              Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.black.withValues(alpha: 0.15),
                                      Colors.black.withValues(alpha: 0.85),
                                    ],
                                  ),
                                ),
                              ),
                              if (sel)
                                Positioned(
                                  top: 8,
                                  left: 8,
                                  child: Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      color: cs.secondary,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.check_rounded,
                                        size: 14, color: Color(0xFF141106)),
                                  ),
                                ),
                              Positioned(
                                right: 8,
                                left: 8,
                                bottom: 8,
                                child: Text(
                                  bg.name,
                                  maxLines: 2,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),

              _Sec('طريقة حساب المواقيت وتوقيت الهاتف'),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text('مزامنة تلقائية مع توقيت الهاتف',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: const Text('يعالج التوقيت الصيفي والشتوي تلقائياً'),
                      value: c.useDeviceTimezone,
                      onChanged: c.setUseDeviceTimezone,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      title: const Text('طريقة الحساب الفلكي',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text(c.activeMethod.name),
                      trailing: DropdownButton<String>(
                        value: c.calculationMethodId,
                        underline: const SizedBox.shrink(),
                        items: CalculationMethodOption.all
                            .map((m) => DropdownMenuItem(
                                  value: m.id,
                                  child: Text(m.name.split('—').first.trim(),
                                      style: const TextStyle(fontSize: 12.5)),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) c.setCalculationMethod(v);
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              _Sec('خيارات التنبيه الذكية'),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text('تدرّج صوت الفجر تدريجياً',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      value: c.fajrGradualVolume,
                      onChanged: (v) => c.updateAzanSettings(gradualFajr: v),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text('شاشة الأذان والدعاء فوق القفل',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      value: c.azanShowScreen,
                      onChanged: (v) => c.updateAzanSettings(showScreen: v),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text('اهتزاز مع الأذان',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      value: c.azanVibrate,
                      onChanged: (v) => c.updateAzanSettings(vibrate: v),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text('احترام وضع الهاتف الصامت',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      value: c.respectSilentMode,
                      onChanged: (v) => c.updateAzanSettings(respectSilent: v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              _Sec('وضع الأذان وتعديل الدقائق لكل صلاة (±١٥ د)'),
              Card(
                child: Column(
                  children: prayers.map((pair) {
                    final (key, label) = pair;
                    final off = c.offsetForPrayer(key);
                    return Column(
                      children: [
                        ListTile(
                          title: Text('صلاة $label',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800)),
                          subtitle: Row(
                            children: [
                              const Text('ضبط: ', style: TextStyle(fontSize: 11.5)),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                icon: const Icon(Icons.remove_circle_outline,
                                    size: 18),
                                onPressed: () => c.setPrayerOffset(key, off - 1),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 6),
                                child: Text(
                                  off == 0
                                      ? '٠ د'
                                      : '${off > 0 ? '+' : ''}${AppConstants.toArabicDigits(off)} د',
                                  style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800),
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                icon: const Icon(Icons.add_circle_outline,
                                    size: 18),
                                onPressed: () => c.setPrayerOffset(key, off + 1),
                              ),
                            ],
                          ),
                          trailing: DropdownButton<String>(
                            value: c.modeForPrayer(key),
                            underline: const SizedBox.shrink(),
                            items: const [
                              DropdownMenuItem(
                                  value: 'full', child: Text('أذان كامل')),
                              DropdownMenuItem(
                                  value: 'short', child: Text('تنبيه قصير')),
                              DropdownMenuItem(
                                  value: 'vibrate', child: Text('اهتزاز')),
                              DropdownMenuItem(
                                  value: 'silent', child: Text('صامت')),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                c.updateAzanSettings(
                                    prayerKeyMode: key, prayerModeValue: v);
                              }
                            },
                          ),
                        ),
                        if (key != 'isha') const Divider(height: 1),
                      ],
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 16),

              _Sec('أصوات المؤذنين أوفلاين بالكامل (${AppConstants.toArabicDigits(AzanCatalog.bundledVoices.length)} صوتاً)'),
              ...AzanCatalog.bundledVoices.map((v) {
                final sel = c.defaultMuezzinId == v.id;
                final playing = _previewingId == v.id;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    color: sel
                        ? cs.primaryContainer.withValues(alpha: 0.55)
                        : null,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: sel
                          ? BorderSide(color: cs.primary, width: 1.5)
                          : BorderSide.none,
                    ),
                    child: ListTile(
                      onTap: () => c.updateAzanSettings(muezzinId: v.id),
                      leading: Icon(
                        sel
                            ? Icons.check_circle_rounded
                            : Icons.offline_pin_rounded,
                        color: sel ? cs.primary : cs.onSurfaceVariant,
                      ),
                      title: Text(v.name,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 13.5)),
                      subtitle: Text(v.origin,
                          style: const TextStyle(fontSize: 11.5)),
                      trailing: IconButton(
                        tooltip: playing ? 'إيقاف المعاينة' : 'استماع للأذان',
                        icon: Icon(
                          playing
                              ? Icons.stop_circle_rounded
                              : Icons.play_circle_fill_rounded,
                          color: playing ? Colors.redAccent : cs.primary,
                          size: 30,
                        ),
                        onPressed: () => _preview(v),
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 16),

              _Sec('أصوات أذان الفجر أوفلاين (${AppConstants.toArabicDigits(AzanCatalog.fajrVoices.length)} أصوات)'),
              ...AzanCatalog.fajrVoices.map((v) {
                final sel = c.fajrMuezzinId == v.id;
                final playing = _previewingId == v.id;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    color: sel
                        ? cs.secondaryContainer.withValues(alpha: 0.45)
                        : null,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: sel
                          ? BorderSide(color: cs.secondary, width: 1.5)
                          : BorderSide.none,
                    ),
                    child: ListTile(
                      onTap: () => c.updateAzanSettings(fajrVoiceId: v.id),
                      leading: Icon(
                        sel
                            ? Icons.verified_rounded
                            : Icons.wb_twilight_rounded,
                        color: cs.primary,
                      ),
                      title: Text(v.name,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 13.5)),
                      subtitle: Text(v.origin,
                          style: const TextStyle(fontSize: 11.5)),
                      trailing: IconButton(
                        tooltip: playing ? 'إيقاف المعاينة' : 'استماع لأذان الفجر',
                        icon: Icon(
                          playing
                              ? Icons.stop_circle_rounded
                              : Icons.play_circle_fill_rounded,
                          color: playing ? Colors.redAccent : cs.primary,
                          size: 28,
                        ),
                        onPressed: () => _preview(v),
                      ),
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}

class _Sec extends StatelessWidget {
  final String text;
  const _Sec(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
