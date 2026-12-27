import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/constants/app_constants.dart';
import '../../core/data/dhikr_pool.dart';
import '../../core/services/muezzin_controller.dart';
import '../../core/widgets/islamic_card.dart';

/// شاشة المسبحة الإلكترونية الذكية — عدّاد دائري تفاعلي باهتزاز لطيف وأهداف متعددة
class SmartTasbihScreen extends StatelessWidget {
  final MuezzinController ctrl;

  const SmartTasbihScreen({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('المسبحة الذكية'),
        actions: [
          IconButton(
            tooltip: 'تصفير العدّاد الحالي',
            icon: const Icon(Icons.restart_alt_rounded),
            onPressed: () {
              HapticFeedback.selectionClick();
              ctrl.resetSmartTasbih();
            },
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: ctrl,
        builder: (context, _) {
          final presets = DhikrPool.tasbihPresets;
          final active = presets[ctrl.smartTasbihIndex];
          final progress = ctrl.smartTasbihTarget <= 0
              ? 0.0
              : (ctrl.smartTasbihCount / ctrl.smartTasbihTarget)
                  .clamp(0.0, 1.0);
          final done = ctrl.smartTasbihCount >= ctrl.smartTasbihTarget;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
            children: [
              // شريط الإحصائيات السريعة
              IslamicHeroCard(
                palette: ctrl.palette,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'إجمالي تسبيحاتك المحفوظة',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                        Text(
                          AppConstants.toArabicDigits(ctrl.sessionTasbihTotal),
                          style: TextStyle(
                            color: cs.secondary,
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: cs.secondary.withValues(alpha: 0.5)),
                      ),
                      child: Column(
                        children: [
                          Text(
                            'الهدف',
                            style: TextStyle(
                                color: cs.secondary,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700),
                          ),
                          Text(
                            AppConstants.toArabicDigits(ctrl.smartTasbihTarget),
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // نص الذكر الحالي وفضله
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text(
                        active.$1,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: cs.primary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        active.$2,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),

              // زر المسبحة الدائري الكبير مع حلقة التقدم الذهبية
              Center(
                child: GestureDetector(
                  onTap: () async {
                    final completed = await ctrl.incrementSmartTasbih();
                    if (completed) {
                      HapticFeedback.heavyImpact();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'تقبل الله! أتممت ${AppConstants.toArabicDigits(ctrl.smartTasbihTarget)} من «${active.$1}» ✓',
                            ),
                          ),
                        );
                      }
                    } else {
                      HapticFeedback.lightImpact();
                    }
                  },
                  child: SizedBox(
                    width: 248,
                    height: 248,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 248,
                          height: 248,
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
                          width: 210,
                          height: 210,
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
                                  fontSize: 58,
                                  fontWeight: FontWeight.w900,
                                  height: 1.05,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                done ? 'أتممت الورد ✓' : 'اضغط للتسبيح',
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
              const SizedBox(height: 18),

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
              const SizedBox(height: 20),

              Text(
                'اختر الذكر',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: cs.primary,
                ),
              ),
              const SizedBox(height: 8),
              ...List.generate(presets.length, (i) {
                final item = presets[i];
                final sel = ctrl.smartTasbihIndex == i;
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
                        HapticFeedback.selectionClick();
                        ctrl.setSmartTasbihPreset(i);
                      },
                      leading: Icon(
                        sel
                            ? Icons.check_circle_rounded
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
                      trailing: Text(
                        '${AppConstants.toArabicDigits(item.$3)}×',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: cs.primary,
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
