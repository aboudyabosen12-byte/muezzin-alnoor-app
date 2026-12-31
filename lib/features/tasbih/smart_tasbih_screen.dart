import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/constants/app_constants.dart';
import '../../core/data/dhikr_pool.dart';
import '../../core/services/muezzin_controller.dart';
import '../../core/widgets/islamic_card.dart';

/// شاشة المسبحة الإلكترونية الذكية المتطورة (v3.0.0)
/// - انتقال تلقائي للذكر التالي بعد اكتمال العدد (مع خيار تشغيل/إيقاف)
/// - عدّاد الجولات المكتملة + إجمالي التسبيحات المحفوظة
/// - إضافة أذكار خاصة وحذفها + زر تراجع (-١) + تنقل يمين/يسار بين الأذكار
class SmartTasbihScreen extends StatelessWidget {
  final MuezzinController ctrl;

  const SmartTasbihScreen({super.key, required this.ctrl});

  void _showAddCustomDialog(BuildContext context) {
    final textCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final targetCtrl = TextEditingController(text: '33');

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إضافة ذكر خاص للمسبحة'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: textCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'نص الذكر أو الدعاء',
                  hintText: 'مثال: ربي اغفر لي ولوالدي',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'الفضل أو الملاحظة (اختياري)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: targetCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'العدد المطلوب (مثال: ٣٣ أو ١٠٠)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () async {
              final text = textCtrl.text.trim();
              if (text.isEmpty) return;
              final target = int.tryParse(targetCtrl.text.trim()) ?? 33;
              await ctrl.addCustomTasbih(text, noteCtrl.text.trim(), target);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('المسبحة الذكية'),
        actions: [
          IconButton(
            tooltip: 'إضافة ذكر خاص',
            icon: const Icon(Icons.add_circle_outline_rounded),
            onPressed: () => _showAddCustomDialog(context),
          ),
          IconButton(
            tooltip: 'تصفير العدّاد الحالي',
            icon: const Icon(Icons.restart_alt_rounded),
            onPressed: () {
              if (ctrl.tasbihVibrate) HapticFeedback.selectionClick();
              ctrl.resetSmartTasbih();
            },
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: ctrl,
        builder: (context, _) {
          final presets = ctrl.allTasbihPresets;
          final safeIdx = ctrl.smartTasbihIndex.clamp(0, presets.length - 1);
          final active = presets[safeIdx];
          final progress = ctrl.smartTasbihTarget <= 0
              ? 0.0
              : (ctrl.smartTasbihCount / ctrl.smartTasbihTarget)
                  .clamp(0.0, 1.0);
          final done = ctrl.smartTasbihCount >= ctrl.smartTasbihTarget;
          final builtInCount = DhikrPool.tasbihPresets.length;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
            children: [
              // شريط الإحصائيات: الإجمالي + الجولات + الهدف
              IslamicHeroCard(
                palette: ctrl.palette,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'إجمالي تسبيحاتك',
                            style: TextStyle(color: Colors.white70, fontSize: 11.5),
                          ),
                          Text(
                            AppConstants.toArabicDigits(ctrl.sessionTasbihTotal),
                            style: TextStyle(
                              color: cs.secondary,
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _StatBadge(
                      label: 'الجولات',
                      value: AppConstants.toArabicDigits(ctrl.smartTasbihRounds),
                      gold: cs.secondary,
                    ),
                    const SizedBox(width: 8),
                    _StatBadge(
                      label: 'الهدف',
                      value: AppConstants.toArabicDigits(ctrl.smartTasbihTarget),
                      gold: cs.secondary,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // بطاقة الذكر الحالي مع أسهم التنقل السريع (السابق / التالي)
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'الذكر السابق',
                        icon: Icon(Icons.chevron_right_rounded,
                            color: cs.primary, size: 30),
                        onPressed: () {
                          if (ctrl.tasbihVibrate) HapticFeedback.selectionClick();
                          ctrl.prevTasbihPreset();
                        },
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              active.$1,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Amiri',
                                fontSize: 25,
                                fontWeight: FontWeight.w700,
                                color: cs.primary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              active.$2,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'الذكر التالي',
                        icon: Icon(Icons.chevron_left_rounded,
                            color: cs.primary, size: 30),
                        onPressed: () {
                          if (ctrl.tasbihVibrate) HapticFeedback.selectionClick();
                          ctrl.nextTasbihPreset();
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // زر المسبحة الدائري الكبير مع حلقة التقدم الذهبية
              Center(
                child: GestureDetector(
                  onTap: () async {
                    final res = await ctrl.incrementSmartTasbih();
                    if (res.completed) {
                      if (ctrl.tasbihVibrate) HapticFeedback.heavyImpact();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              behavior: SnackBarBehavior.floating,
                              duration: const Duration(milliseconds: 2200),
                              content: Text(
                                res.advanced
                                    ? 'تقبل الله! أتممت «${res.completedText}» ← التالي: «${res.nextText}» ✓'
                                    : 'تقبل الله! أتممت «${res.completedText}» ✓',
                              ),
                            ),
                          );
                      }
                    } else if (ctrl.tasbihVibrate) {
                      HapticFeedback.lightImpact();
                    }
                  },
                  child: SizedBox(
                    width: 242,
                    height: 242,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 242,
                          height: 242,
                          child: CircularProgressIndicator(
                            value: progress,
                            strokeWidth: 11,
                            strokeCap: StrokeCap.round,
                            backgroundColor:
                                cs.primary.withValues(alpha: 0.14),
                            valueColor: AlwaysStoppedAnimation(
                              done ? cs.secondary : cs.primary,
                            ),
                          ),
                        ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          width: 204,
                          height: 204,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topRight,
                              end: Alignment.bottomLeft,
                              colors: done
                                  ? [cs.secondary, const Color(0xFFB3861F)]
                                  : [
                                      cs.primary,
                                      Color.lerp(cs.primary, Colors.black, 0.35)!
                                    ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: (done ? cs.secondary : cs.primary)
                                    .withValues(alpha: 0.35),
                                blurRadius: 26,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '۞',
                                style: TextStyle(
                                  color: done
                                      ? const Color(0xFF1A1303)
                                      : cs.secondary,
                                  fontSize: 22,
                                ),
                              ),
                              Text(
                                AppConstants.toArabicDigits(
                                    ctrl.smartTasbihCount),
                                style: TextStyle(
                                  color: done
                                      ? const Color(0xFF1A1303)
                                      : Colors.white,
                                  fontSize: 56,
                                  fontWeight: FontWeight.w900,
                                  height: 1.05,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                done
                                    ? 'أتممت الورد ✓'
                                    : '${AppConstants.toArabicDigits(ctrl.smartTasbihCount)} / ${AppConstants.toArabicDigits(ctrl.smartTasbihTarget)}',
                                style: TextStyle(
                                  color: done
                                      ? const Color(0xFF1A1303)
                                      : Colors.white70,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // أزرار سريعة: تراجع (-١) • تصفير • اهتزاز
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: ctrl.smartTasbihCount > 0
                        ? () {
                            if (ctrl.tasbihVibrate) HapticFeedback.selectionClick();
                            ctrl.decrementSmartTasbih();
                          }
                        : null,
                    icon: const Icon(Icons.remove_rounded, size: 18),
                    label: const Text('تراجع -١'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      if (ctrl.tasbihVibrate) HapticFeedback.selectionClick();
                      ctrl.resetSmartTasbih();
                    },
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('تصفير'),
                  ),
                  const SizedBox(width: 8),
                  FilterChip(
                    label: const Text('اهتزاز'),
                    avatar: Icon(
                      ctrl.tasbihVibrate
                          ? Icons.vibration_rounded
                          : Icons.notifications_off_outlined,
                      size: 16,
                    ),
                    selected: ctrl.tasbihVibrate,
                    onSelected: ctrl.setTasbihVibrate,
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // مفتاح التبديل التلقائي للذكر بعد اكتمال العدد
              Card(
                child: SwitchListTile(
                  secondary: Icon(Icons.autorenew_rounded, color: cs.primary),
                  title: const Text(
                    'تغيير الذكر تلقائياً بعد اكتمال العدد',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                  ),
                  subtitle: const Text(
                    'ينتقل فوراً للذكر التالي ويحسب جولاتك المكتملة',
                    style: TextStyle(fontSize: 11.5),
                  ),
                  value: ctrl.autoAdvanceTasbih,
                  onChanged: ctrl.setAutoAdvanceTasbih,
                ),
              ),
              const SizedBox(height: 12),

              // اختيار الهدف
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [33, 99, 100, 1000].map((t) {
                  return ChoiceChip(
                    label: Text(AppConstants.toArabicDigits(t)),
                    selected: ctrl.smartTasbihTarget == t,
                    onSelected: (_) => ctrl.setSmartTasbihTarget(t),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'اختر الذكر',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: cs.primary,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _showAddCustomDialog(context),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('ذكر جديد'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ...List.generate(presets.length, (i) {
                final item = presets[i];
                final sel = safeIdx == i;
                final isCustom = i >= builtInCount;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    color: sel
                        ? cs.primaryContainer.withValues(alpha: 0.5)
                        : null,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: sel
                          ? BorderSide(color: cs.primary, width: 1.5)
                          : BorderSide.none,
                    ),
                    child: ListTile(
                      onTap: () {
                        if (ctrl.tasbihVibrate) HapticFeedback.selectionClick();
                        ctrl.setSmartTasbihPreset(i);
                      },
                      leading: Icon(
                        sel
                            ? Icons.check_circle_rounded
                            : isCustom
                                ? Icons.bookmark_added_rounded
                                : Icons.adjust_rounded,
                        color: sel ? cs.primary : cs.onSurfaceVariant,
                      ),
                      title: Text(
                        item.$1,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 14),
                      ),
                      subtitle: Text(item.$2,
                          style: const TextStyle(fontSize: 11.5)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${AppConstants.toArabicDigits(item.$3)}×',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: cs.primary,
                            ),
                          ),
                          if (isCustom)
                            IconButton(
                              tooltip: 'حذف الذكر الخاص',
                              icon: const Icon(Icons.delete_outline_rounded,
                                  size: 19),
                              onPressed: () =>
                                  ctrl.deleteCustomTasbih(i - builtInCount),
                            ),
                        ],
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

class _StatBadge extends StatelessWidget {
  final String label;
  final String value;
  final Color gold;

  const _StatBadge({
    required this.label,
    required this.value,
    required this.gold,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: gold.withValues(alpha: 0.5)),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
                color: gold, fontSize: 10, fontWeight: FontWeight.w700),
          ),
          Text(
            value,
            style: const TextStyle(
                color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
