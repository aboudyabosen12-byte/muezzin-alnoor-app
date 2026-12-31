import 'package:material_ui/material_ui.dart';
import '../../core/services/muezzin_controller.dart';
import '../../core/services/overlay_bridge.dart';
import '../../core/services/radio_service.dart';
import '../azkar/floating_azkar_screen.dart';
import '../calendar/calendar_screen.dart';
import '../home/home_azan_screen.dart';
import '../radio/radio_screen.dart';
import '../tasbih/smart_tasbih_screen.dart';

/// هيكل التنقل الرئيسي لتطبيق «المؤذن» (٥ تبويبات متكاملة + مشغل راديو مصغر عائم)
class MainShell extends StatefulWidget {
  final MuezzinController ctrl;

  const MainShell({super.key, required this.ctrl});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _initPermissions());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.ctrl.syncAzanSchedule();
      if (widget.ctrl.alertsEnabled) widget.ctrl.syncOverlaySchedule();
    }
  }

  Future<void> _initPermissions() async {
    final enabled = await OverlayBridge.areNotificationsEnabled();
    if (!enabled) {
      await OverlayBridge.requestNotificationsPermission();
    }
    await widget.ctrl.syncAzanSchedule();
    if (widget.ctrl.alertsEnabled) {
      await widget.ctrl.syncOverlaySchedule();
    }
  }

  void _setTab(int i) => setState(() => _index = i.clamp(0, 4));

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pages = [
      HomeAzanScreen(ctrl: widget.ctrl, onNavigateTab: _setTab),
      CalendarScreen(ctrl: widget.ctrl),
      RadioScreen(ctrl: widget.ctrl),
      FloatingAzkarScreen(ctrl: widget.ctrl),
      SmartTasbihScreen(ctrl: widget.ctrl),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // شريط تشغيل الراديو المصغر فوق شريط التبويبات
          ListenableBuilder(
            listenable: RadioService.instance,
            builder: (_, _) {
              final radio = RadioService.instance;
              if (!radio.hasActive || _index == 2 || radio.currentStation == null) {
                return const SizedBox.shrink();
              }
              final st = radio.currentStation!;
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: cs.primary,
                  border: Border(top: BorderSide(color: cs.secondary, width: 1.2)),
                ),
                child: InkWell(
                  onTap: () => _setTab(2),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'السابقة',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: const Icon(Icons.skip_next_rounded,
                            color: Colors.white70, size: 22),
                        onPressed: radio.playPrevious,
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: radio.isPlaying ? 'إيقاف مؤقت' : 'تشغيل',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: radio.isBuffering
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : Icon(
                                radio.isPlaying
                                    ? Icons.pause_circle_filled_rounded
                                    : Icons.play_circle_filled_rounded,
                                color: cs.secondary,
                                size: 32,
                              ),
                        onPressed: radio.togglePlayPause,
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'التالية',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: const Icon(Icons.skip_previous_rounded,
                            color: Colors.white70, size: 22),
                        onPressed: radio.playNext,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              st.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                              ),
                            ),
                            Text(
                              radio.isPlaying
                                  ? 'بث مباشر بالإشعار • اضغط للفتح'
                                  : 'متوقف مؤقتاً • اضغط للتشغيل',
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 10.5),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'إغلاق الراديو',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: const Icon(Icons.close_rounded,
                            color: Colors.white70, size: 21),
                        onPressed: radio.stop,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _setTab,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.mosque_outlined),
                selectedIcon: Icon(Icons.mosque_rounded),
                label: 'المؤذن',
              ),
              NavigationDestination(
                icon: Icon(Icons.calendar_month_outlined),
                selectedIcon: Icon(Icons.calendar_month_rounded),
                label: 'التقويم',
              ),
              NavigationDestination(
                icon: Icon(Icons.radio_outlined),
                selectedIcon: Icon(Icons.radio_rounded),
                label: 'الراديو',
              ),
              NavigationDestination(
                icon: Icon(Icons.auto_awesome_outlined),
                selectedIcon: Icon(Icons.auto_awesome_rounded),
                label: 'الأذكار',
              ),
              NavigationDestination(
                icon: Icon(Icons.fingerprint_rounded),
                selectedIcon: Icon(Icons.adjust_rounded),
                label: 'المسبحة',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
