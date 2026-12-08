import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:catat_uang/core/theme/app_theme.dart';
import 'package:catat_uang/data/database/encrypted_database_opener.dart';
import 'package:catat_uang/data/services/android_home_widget_service.dart';
import 'package:catat_uang/data/services/reminder_notification_service.dart';
import 'package:catat_uang/presentation/navigation/main_shell.dart';
import 'package:catat_uang/presentation/providers/home_widget_provider.dart';
import 'package:catat_uang/presentation/providers/security_provider.dart';
import 'package:catat_uang/presentation/screens/pin_lock_screen.dart';
import 'package:catat_uang/presentation/screens/splash_opening_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );

  try {
    await initializeDateFormatting('id_ID', null);
  } catch (_) {}

  try {
    await EncryptedDatabaseOpener.initialize();
  } catch (_) {}

  try {
    await ReminderNotificationService.instance.initialize();
  } catch (_) {}

  try {
    await AndroidHomeWidgetService.instance.initialize();
  } catch (_) {}

  runApp(
    const ProviderScope(
      child: CantuangApp(),
    ),
  );
}

class CantuangApp extends StatelessWidget {
  const CantuangApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'cantuang',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('id', 'ID'),
      ],
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: mediaQuery.textScaler.clamp(
              minScaleFactor: 0.85,
              maxScaleFactor: 1.15,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const SplashOpeningScreen(
        nextScreen: AppLockGate(
          child: MainShell(),
        ),
      ),
    );
  }
}

// Alias untuk kompatibilitas jika dipanggil di file lain
typedef CatatUangApp = CantuangApp;

class AppLockGate extends ConsumerStatefulWidget {
  final Widget child;

  const AppLockGate({
    super.key,
    required this.child,
  });

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final securityState = ref.watch(appSecurityProvider);
    ref.watch(homeWidgetSnapshotProvider);

    if (!securityState.isInitialized) {
      return const Scaffold(
        backgroundColor: AppColors.slateTeal,
        body: SizedBox.expand(),
      );
    }

    if (securityState.isPinEnabled && securityState.isLocked) {
      return const PinLockScreen();
    }

    return widget.child;
  }
}
