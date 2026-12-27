import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../../core/constants/app_constants.dart';
import '../../core/data/dhikr_pool.dart';
import '../../core/services/azan_catalog.dart';
import '../../core/services/muezzin_controller.dart';
import '../../core/services/overlay_bridge.dart';
import '../../core/widgets/islamic_card.dart';

/// شاشة الأذكار العائمة الاحترافية والنغمات المخصصة + الأذكار اليومية السريعة
class FloatingAzkarScreen extends StatefulWidget {
  final MuezzinController ctrl;

  const FloatingAzkarScreen({super.key, required this.ctrl});

  @override
  State<FloatingAzkarScreen> createState() => _FloatingAzkarScreenState();
}

class _FloatingAzkarScreenState extends State<FloatingAzkarScreen>
    with WidgetsBindingObserver {
  bool _notifAllowed = true;
  bool _canOverlay = false;
  bool _canFullScreen = true;
  bool _ignoringBattery = false;
  bool _canExactAlarm = true;
  bool _keepAlive = true;

  MuezzinController get c => widget.ctrl;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshStatuses();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshStatuses();
  }

  Future<void> _refreshStatuses() async {
    final res = await Future.wait([
      OverlayBridge.areNotificationsEnabled(),
      OverlayBridge.canDrawOverlays(),
      OverlayBridge.canUseFullScreenIntent(),
      OverlayBridge.isIgnoringBatteryOptimizations(),
      OverlayBridge.canScheduleExactAlarms(),
      OverlayBridge.isKeepAliveEnabled(),
    ]);
    if (!mounted) return;
    setState(() {
      _notifAllowed = res[0];
      _canOverlay = res[1];
      _canFullScreen = res[2];
      _ignoringBattery = res[3];
      _canExactAlarm = res[4];
      _keepAlive = res[5];
    });
  }

  String _pickDhikr() {
    final pool = DhikrPool.allForGroups(c.alertGroups);
    return pool[Random().nextInt(pool.length)];
  }

  String _fmtInterval(int mins) {
    if (mins == 1) return 'كل دقيقة';
    if (mins == 60) return 'كل ساعة';
    if (mins == 120) return 'كل ساعتين';
    if (mins == 180) return 'كل ٣ ساعات';
    return 'كل ${AppConstants.toArabicDigits(mins)} دقيقة';
  }

  String _fmtHour(int h) {
    final suf = h >= 12 ? 'م' : 'ص';
    final h12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    return '${AppConstants.toArabicDigits(h12)}:٠٠ $suf';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final allReady = _notifAllowed &&
        _canOverlay &&
        _canFullScreen &&
        _ignoringBattery &&
        _canExactAlarm;

    return Scaffold(
      appBar: AppBar(
        title: const Text('الأذكار العائمة والنغمات'),
        actions: [
          IconButton(
            tooltip: 'تحديث الصلاحيات',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _refreshStatuses,
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              // البطاقة الرئيسية لتشغيل/اختبار الأذكار العائمة
              IslamicHeroCard(
                palette: c.palette,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: cs.secondary.withValues(alpha: 0.24),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            c.alertsEnabled
                                ? Icons.auto_awesome_rounded
                                : Icons.notifications_off_rounded,
                            color: cs.secondary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c.alertsEnabled
                                    ? 'الأذكار العائمة نشطة'
                                    : 'الأذكار العائمة متوقفة',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16.5,
                                ),
                              ),
                              Text(
                                c.alertsEnabled
                                    ? '${_fmtInterval(c.alertIntervalMinutes)} • فوق التطبيقات وشريط الإشعارات'
                                    : 'فعّل المفتاح للتذكير الدوري',
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 11.5),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: c.alertsEnabled,
                          activeThumbColor: cs.secondary,
                          onChanged: (v) =>
                              c.updateOverlaySettings(enabled: v),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: cs.secondary,
                        foregroundColor: const Color(0xFF141106),
                      ),
                      onPressed: () async {
                        if (!_canOverlay) {
                          await OverlayBridge.requestOverlayPermission();
                          return;
                        }
                        final ok =
                            await OverlayBridge.showOverlayNow(_pickDhikr());
                        if (!ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text(
                                  'فعّل إذن الظهور فوق التطبيقات ليظهر الذكر عائماً'),
                              action: SnackBarAction(
                                label: 'تفعيل الآن',
                                onPressed: () =>
                                    OverlayBridge.requestOverlayPermission(),
                              ),
                            ),
                          );
                        }
                      },
                      icon: Icon(_canOverlay
                          ? Icons.flash_on_rounded
                          : Icons.layers_rounded),
                      label: Text(_canOverlay
                          ? 'اختبر البطاقة العائمة الآن'
                          : 'فعّل الظهور فوق التطبيقات الآن'),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white54),
                            ),
                            onPressed: () async {
                              await OverlayBridge.showOverlayDelayed(
                                _pickDhikr(),
                                seconds: 3,
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                        'اخرج من التطبيق الآن — سيظهر الذكر خلال ٣ ثوانٍ!'),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.timer_3_rounded, size: 18),
                            label: const Text('فوق التطبيقات (٣ث)',
                                style: TextStyle(fontSize: 11.5)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: cs.secondary,
                              side: BorderSide(color: cs.secondary),
                            ),
                            onPressed: () async {
                              await OverlayBridge.showLockScreenDelayed(
                                _pickDhikr(),
                                seconds: 5,
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                        'اقفل الشاشة الآن — سيضيء الذكر خلال ٥ ثوانٍ!'),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.screen_lock_portrait_rounded,
                                size: 18),
                            label: const Text('شاشة القفل (٥ث)',
                                style: TextStyle(fontSize: 11.5)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // معاينة حية للشكل الجديد الاحترافي للبطاقة العائمة
              _Title('معاينة وتصميم البطاقة العائمة الجديدة'),
              _OverlayPreviewCard(
                styleId: c.overlayStyle,
                fontSizeId: c.overlayFontSize,
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('اختر تصميم البطاقة:',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 13.5)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: AzanCatalog.overlayStyles.map((st) {
                          return ChoiceChip(
                            avatar: CircleAvatar(
                              backgroundColor: Color(st.primaryHex),
                              radius: 9,
                            ),
                            label: Text(st.name,
                                style: const TextStyle(fontSize: 12)),
                            selected: c.overlayStyle == st.id,
                            onSelected: (_) =>
                                c.updateOverlaySettings(style: st.id),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      const Text('مكان الظهور:',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 13.5)),
                      const SizedBox(height: 6),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'top', label: Text('الأعلى')),
                          ButtonSegment(value: 'center', label: Text('المنتصف')),
                          ButtonSegment(value: 'bottom', label: Text('الأسفل')),
                        ],
                        selected: {c.overlayPosition},
                        onSelectionChanged: (set) =>
                            c.updateOverlaySettings(position: set.first),
                      ),
                      const SizedBox(height: 12),
                      const Text('حجم خط الذكر:',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 13.5)),
                      const SizedBox(height: 6),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'small', label: Text('صغير')),
                          ButtonSegment(value: 'medium', label: Text('متوسط')),
                          ButtonSegment(value: 'large', label: Text('كبير')),
                        ],
                        selected: {c.overlayFontSize},
                        onSelectionChanged: (set) =>
                            c.updateOverlaySettings(fontSize: set.first),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'مدة العرض: ${AppConstants.toArabicDigits(c.overlayDurationSec)} ثانية',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 13.5),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        children: [8, 12, 14, 20, 25].map((sec) {
                          return ChoiceChip(
                            label: Text('${AppConstants.toArabicDigits(sec)} ث'),
                            selected: c.overlayDurationSec == sec,
                            onSelected: (_) =>
                                c.updateOverlaySettings(durationSec: sec),
                          );
                        }).toList(),
                      ),
                      const Divider(height: 18),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'إظهار الذكر في شريط الإشعارات أيضاً',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 13.5),
                        ),
                        subtitle: const Text(
                          'يظهر في البطاقة العائمة + شريط الإشعارات بأزرار (سبّح، نسخ)',
                          style: TextStyle(fontSize: 11.5),
                        ),
                        value: c.alsoShowNotification,
                        onChanged: (v) =>
                            c.updateOverlaySettings(alsoNotify: v),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // نغمة الإشعار المخصصة للأذكار العائمة
              _Title('نغمة إشعار الأذكار المخصصة'),
              Card(
                child: Column(
                  children: AzanCatalog.dhikrTones.map((tone) {
                    final sel = c.dhikrToneId == tone.id;
                    return Column(
                      children: [
                        ListTile(
                          onTap: () {
                            c.updateOverlaySettings(
                              toneId: tone.id,
                              sound: tone.id != 'none',
                            );
                            if (tone.id != 'none') {
                              OverlayBridge.previewDhikrTone(tone.id);
                            }
                          },
                          leading: Icon(
                            sel
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            color: sel ? cs.primary : cs.onSurfaceVariant,
                          ),
                          title: Text(tone.name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 13.5)),
                          subtitle: Text(tone.subtitle,
                              style: const TextStyle(fontSize: 11.5)),
                          trailing: tone.id == 'none'
                              ? null
                              : IconButton(
                                  icon: Icon(Icons.play_circle_fill_rounded,
                                      color: cs.primary),
                                  onPressed: () =>
                                      OverlayBridge.previewDhikrTone(tone.id),
                                ),
                        ),
                        if (tone.id != AzanCatalog.dhikrTones.last.id)
                          const Divider(height: 1),
                      ],
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 16),

              // التكرار والفئات وساعات الهدوء
              _Title('التكرار وفئات الأذكار وساعات الهدوء'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: AppConstants.notificationIntervals.map((m) {
                          return ChoiceChip(
                            label: Text(_fmtInterval(m)),
                            selected: c.alertIntervalMinutes == m,
                            onSelected: (_) =>
                                c.updateOverlaySettings(intervalMinutes: m),
                          );
                        }).toList(),
                      ),
                      const Divider(height: 18),
                      ...DhikrPool.alertPools.keys.map((g) {
                        final on = c.alertGroups.contains(g);
                        final cnt = DhikrPool.alertPools[g]?.length ?? 0;
                        return CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          value: on,
                          title: Text(
                            '$g (${AppConstants.toArabicDigits(cnt)})',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          onChanged: (v) {
                            final next = List<String>.from(c.alertGroups);
                            if (v == true) {
                              if (!next.contains(g)) next.add(g);
                            } else if (next.length > 1) {
                              next.remove(g);
                            }
                            c.updateOverlaySettings(groups: next);
                          },
                        );
                      }),
                      const Divider(height: 14),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('ساعات الهدوء الليلية',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text(
                            'من ${_fmtHour(c.quietStartHour)} إلى ${_fmtHour(c.quietEndHour)}'),
                        value: c.quietHoursEnabled,
                        onChanged: (v) =>
                            c.updateOverlaySettings(quietEnabled: v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('اهتزاز مع الإشعار',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                        value: c.alertVibrate,
                        onChanged: (v) => c.updateOverlaySettings(vibrate: v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('الظهور على شاشة القفل',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                        value: c.lockScreenEnabled,
                        onChanged: (v) =>
                            c.updateOverlaySettings(lockScreen: v),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // لوحة جاهزية صلاحيات أندرويد (5 خطوات)
              _Title(allReady
                  ? 'جاهزية الصلاحيات (٥ / ٥ جاهز ✓)'
                  : 'تفعيل صلاحيات أندرويد الضرورية'),
              Card(
                child: Column(
                  children: [
                    _PermTile('١. إذن الإشعارات الأساسي', _notifAllowed,
                        () async {
                      await OverlayBridge.requestNotificationsPermission();
                      await _refreshStatuses();
                    }),
                    const Divider(height: 1),
                    _PermTile('٢. الظهور فوق التطبيقات الأخرى', _canOverlay,
                        () => OverlayBridge.requestOverlayPermission()),
                    const Divider(height: 1),
                    _PermTile('٣. العرض على شاشة القفل', _canFullScreen,
                        () => OverlayBridge.requestFullScreenIntentPermission()),
                    const Divider(height: 1),
                    _PermTile('٤. استثناء توفير البطارية', _ignoringBattery,
                        () => OverlayBridge.requestIgnoreBatteryOptimizations()),
                    const Divider(height: 1),
                    _PermTile('٥. المنبّه الدقيق (بالدقيقة)', _canExactAlarm,
                        () => OverlayBridge.requestExactAlarmPermission()),
                    const Divider(height: 1),
                    SwitchListTile(
                      dense: true,
                      title: const Text('خدمة الضمان الصامتة (سامسونج وشاومي)',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 13)),
                      value: _keepAlive,
                      onChanged: (v) async {
                        setState(() => _keepAlive = v);
                        await OverlayBridge.setKeepAliveEnabled(v);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // أذكار اليوم السريعة مع عدّاد
              _Title(
                  'أذكار اليوم السريعة (تسبيحاتك: ${AppConstants.toArabicDigits(c.sessionTasbihTotal)})'),
              ...DhikrPool.dailyEssentials.map((d) {
                final cnt = c.dailyDhikrCounts[d.id] ?? 0;
                final done = cnt >= d.target;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    color: done
                        ? const Color(0xFF0E6E54).withValues(alpha: 0.12)
                        : null,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: done
                          ? const BorderSide(color: Color(0xFF0E6E54))
                          : BorderSide.none,
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => c.incrementDailyDhikr(d.id, d.target),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('${d.category} • ${d.reference}',
                                    style: TextStyle(
                                        fontSize: 11.5,
                                        color: cs.primary,
                                        fontWeight: FontWeight.w800)),
                                InkWell(
                                  onTap: () => c.resetDailyDhikr(d.id),
                                  child: Text('إعادة',
                                      style: TextStyle(
                                          fontSize: 11.5,
                                          color: cs.onSurfaceVariant)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              d.text,
                              style: const TextStyle(
                                fontFamily: 'Amiri',
                                fontSize: 18.5,
                                fontWeight: FontWeight.w700,
                                height: 1.6,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(d.virtue,
                                style: TextStyle(
                                    fontSize: 11.5,
                                    color: cs.onSurfaceVariant)),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: LinearProgressIndicator(
                                    value: (cnt / d.target).clamp(0.0, 1.0),
                                    minHeight: 6,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  done
                                      ? '✓ اكتمل'
                                      : '${AppConstants.toArabicDigits(cnt)} / ${AppConstants.toArabicDigits(d.target)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                    color: done
                                        ? const Color(0xFF0E6E54)
                                        : cs.primary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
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

class _Title extends StatelessWidget {
  final String text;
  const _Title(this.text);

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

class _PermTile extends StatelessWidget {
  final String title;
  final bool ok;
  final VoidCallback onTap;
  const _PermTile(this.title, this.ok, this.onTap);

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      leading: Icon(
        ok ? Icons.check_circle_rounded : Icons.error_outline_rounded,
        color: ok ? const Color(0xFF0E6E54) : Colors.amber.shade700,
      ),
      title: Text(title,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
      trailing: ok
          ? const Text('مفعّل',
              style: TextStyle(
                  color: Color(0xFF0E6E54), fontWeight: FontWeight.w800))
          : FilledButton(
              style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
              onPressed: onTap,
              child: const Text('تفعيل', style: TextStyle(fontSize: 12)),
            ),
    );
  }
}

class _OverlayPreviewCard extends StatelessWidget {
  final String styleId;
  final String fontSizeId;
  const _OverlayPreviewCard({required this.styleId, required this.fontSizeId});

  @override
  Widget build(BuildContext context) {
    final style = AzanCatalog.overlayStyles.firstWhere(
      (s) => s.id == styleId,
      orElse: () => AzanCatalog.overlayStyles.first,
    );
    final isLight = style.id == 'ivory';
    final border = Color(style.borderHex);
    final titleColor = isLight ? const Color(0xFF0A4F3C) : const Color(0xFFF2D782);
    final textColor = Color(style.textHex);
    final pillBg = isLight
        ? const Color(0x180D614A)
        : Colors.white.withValues(alpha: 0.16);
    final fs = fontSizeId == 'small' ? 15.5 : (fontSizeId == 'large' ? 20.5 : 18.0);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(style.primaryHex), Color(style.secondaryHex)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: border, width: 1.8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Column(
              children: [
                Container(
                  width: 40,
                  height: 3,
                  decoration: BoxDecoration(
                    color: border.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: pillBg,
                        border: Border.all(color: border),
                      ),
                      child: Text('۞',
                          style: TextStyle(color: titleColor, fontSize: 13)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('ذكّر قلبك بالله',
                              style: TextStyle(
                                  color: titleColor,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5)),
                          Text('المؤذن • اسحب للإخفاء',
                              style: TextStyle(
                                  color: textColor.withValues(alpha: 0.68),
                                  fontSize: 9.5)),
                        ],
                      ),
                    ),
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration:
                          BoxDecoration(shape: BoxShape.circle, color: pillBg),
                      child: Text('✕',
                          style: TextStyle(color: textColor, fontSize: 13)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontWeight: FontWeight.w700,
                    fontSize: fs,
                    color: textColor,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 5),
                      decoration: BoxDecoration(
                        color: border,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text('سبّح • ١٢',
                          style: TextStyle(
                              color: isLight
                                  ? Colors.white
                                  : const Color(0xFF0A241C),
                              fontWeight: FontWeight.w800,
                              fontSize: 11)),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 11, vertical: 5),
                      decoration: BoxDecoration(
                          color: pillBg,
                          borderRadius: BorderRadius.circular(18)),
                      child: Text('ذكر آخر',
                          style: TextStyle(
                              color: textColor,
                              fontWeight: FontWeight.w700,
                              fontSize: 10.5)),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 11, vertical: 5),
                      decoration: BoxDecoration(
                          color: pillBg,
                          borderRadius: BorderRadius.circular(18)),
                      child: Text('نسخ',
                          style: TextStyle(
                              color: textColor,
                              fontWeight: FontWeight.w700,
                              fontSize: 10.5)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            height: 4,
            width: double.infinity,
            color: textColor.withValues(alpha: 0.14),
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
                widthFactor: 0.68, child: Container(color: border)),
          ),
        ],
      ),
    );
  }
}
