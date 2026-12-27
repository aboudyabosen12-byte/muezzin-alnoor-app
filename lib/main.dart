import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'core/constants/app_constants.dart';
import 'core/services/muezzin_controller.dart';
import 'core/theme/app_theme.dart';
import 'features/shell/main_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(statusBarColor: Colors.transparent),
  );
  final ctrl = MuezzinController();
  await ctrl.load();
  runApp(MuezzinAlNoorApp(ctrl: ctrl));
}

class MuezzinAlNoorApp extends StatelessWidget {
  final MuezzinController ctrl;

  const MuezzinAlNoorApp({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        return MaterialApp(
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          themeMode: ctrl.themeMode,
          theme: AppTheme.buildTheme(ctrl.palette, Brightness.light),
          darkTheme: AppTheme.buildTheme(ctrl.palette, Brightness.dark),
          builder: (context, child) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(ctrl.fontScale),
                ),
                child: child ?? const SizedBox.shrink(),
              ),
            );
          },
          home: MainShell(ctrl: ctrl),
        );
      },
    );
  }
}
