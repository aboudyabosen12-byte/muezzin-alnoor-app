import 'package:material_ui/material_ui.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/muezzin_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/developer_card.dart';
import '../azkar/floating_azkar_screen.dart';
import 'azan_settings_screen.dart';

/// شاشة الإعدادات الشاملة لتطبيق «المؤذن»
class SettingsScreen extends StatelessWidget {
  final MuezzinController ctrl;

  const SettingsScreen({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListenableBuilder(
        listenable: ctrl,
        builder: (context, _) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
            children: [
              // بطاقة المطور عبده هانى - 01003454792
              DeveloperCard(palette: ctrl.palette),
              const SizedBox(height: 18),

              _Header('إعدادات المؤذن والأذكار العائمة'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: cs.primary.withValues(alpha: 0.14),
                        foregroundColor: cs.primary,
                        child: const Icon(Icons.mosque_rounded),
                      ),
                      title: const Text(
                        'إعدادات المؤذن وأصوات الأذان',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        ctrl.azanEnabled
                            ? 'المؤذن: ${ctrl.activeMuezzin.name} • ١٩ صوت أوفلاين (${AppConstants.toArabicDigits(ctrl.azanVolumePercent)}%)'
                            : 'متوقف حالياً',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const Icon(Icons.chevron_left_rounded),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => AzanSettingsScreen(ctrl: ctrl),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: cs.secondary.withValues(alpha: 0.18),
                        foregroundColor: cs.primary,
                        child: const Icon(Icons.auto_awesome_rounded),
                      ),
                      title: const Text(
                        'إعدادات الأذكار العائمة والنغمات',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        ctrl.alertsEnabled
                            ? 'كل ${AppConstants.toArabicDigits(ctrl.alertIntervalMinutes)} دقيقة • ٨ تصميمات + نغمات'
                            : 'متوقفة حالياً',
                      ),
                      trailing: const Icon(Icons.chevron_left_rounded),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => FloatingAzkarScreen(ctrl: ctrl),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              _Header('المظهر العام وألوان التطبيق'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SegmentedButton<ThemeMode>(
                        segments: const [
                          ButtonSegment(
                            value: ThemeMode.dark,
                            icon: Icon(Icons.dark_mode_rounded, size: 18),
                            label: Text('ليلي'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.light,
                            icon: Icon(Icons.light_mode_rounded, size: 18),
                            label: Text('نهاري'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.system,
                            icon: Icon(Icons.brightness_auto_rounded, size: 18),
                            label: Text('تلقائي'),
                          ),
                        ],
                        selected: {ctrl.themeMode},
                        onSelectionChanged: (set) => ctrl.setThemeMode(set.first),
                      ),
                      const SizedBox(height: 12),
                      ...AppTheme.palettes.map((p) {
                        final selected = ctrl.palette == p.id;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => ctrl.setPalette(p.id),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: selected ? p.accent : cs.outline,
                                  width: selected ? 2 : 1,
                                ),
                                color: selected
                                    ? p.primary.withValues(alpha: 0.1)
                                    : null,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: LinearGradient(
                                          colors: [p.primary, p.accent]),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(p.name,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w800)),
                                        Text(p.subtitle,
                                            style: TextStyle(
                                                fontSize: 11.5,
                                                color: cs.onSurfaceVariant)),
                                      ],
                                    ),
                                  ),
                                  if (selected)
                                    Icon(Icons.check_circle_rounded,
                                        color: p.primary),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                      const Divider(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('حجم خط الواجهة',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          Text('${(ctrl.fontScale * 100).round()}%'),
                        ],
                      ),
                      Slider(
                        value: ctrl.fontScale,
                        min: 0.88,
                        max: 1.2,
                        onChanged: ctrl.setFontScale,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Center(
                child: Text(
                  '${AppConstants.appName} • الإصدار ${AppConstants.appVersion}\nتطوير: ${AppConstants.developerName} • ${AppConstants.developerPhone}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: cs.onSurfaceVariant,
                    height: 1.7,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String text;
  const _Header(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w800,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
