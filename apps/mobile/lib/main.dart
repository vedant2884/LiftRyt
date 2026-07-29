import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/motion/app_motion.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/core/storage/hive_service.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/theme/theme_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await HiveService.init();

  // Interim: initializes from native config (google-services.json /
  // GoogleService-Info.plist) rather than
  // DefaultFirebaseOptions.currentPlatform, because firebase_options.dart
  // doesn't exist until `flutterfire configure` runs against a real Firebase
  // project — see docs/ARCHITECTURE.md. Switch to the explicit-options form
  // once that command has been run; it's also required if web support is
  // ever added, since web has no native config.
  //
  // Swallowed deliberately, mirroring the backend's lazy Firebase Admin
  // init (`app/core/security._get_firebase_app`): with no config present,
  // this throws before `runApp()` ever executes, so the whole app fails to
  // boot instead of degrading. `authStateProvider` (a `Stream` provider)
  // already catches the resulting "no app" errors from every downstream
  // Firebase call and exposes them as `AsyncError`, which the router reads
  // as signed-out — so the shell renders and the Login screen behaves
  // exactly as it will once real credentials exist, except sign-in itself
  // fails cleanly instead of succeeding.
  try {
    await Firebase.initializeApp();
  } on Object catch (_) {
    // No Firebase project configured yet — see the note above.
  }

  runApp(const ProviderScope(child: LiftRytApp()));
}

class LiftRytApp extends ConsumerWidget {
  const LiftRytApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(appThemeModeProvider);

    return MaterialApp.router(
      title: 'LiftRyt',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      // Defaults to system (never forced) until the user picks Light/Dark
      // on the Profile screen — see `AppThemeMode`.
      themeMode: themeMode,
      routerConfig: router,
      // `MaterialApp` itself swaps `theme`/`darkTheme` instantly — there's
      // no built-in cross-fade between light and dark. `AnimatedTheme`
      // wraps the actual page content (not `MaterialApp` itself, which
      // needs its own `theme`/`darkTheme` for system chrome like dialogs
      // opened outside this subtree) and interpolates every color/text
      // style over `AppMotion.normal` whenever the resolved brightness
      // changes, whether that's a manual Light/Dark pick or the OS theme
      // flipping under "System".
      builder: (context, child) {
        final isDark = switch (themeMode) {
          ThemeMode.light => false,
          ThemeMode.dark => true,
          ThemeMode.system =>
            MediaQuery.platformBrightnessOf(context) == Brightness.dark,
        };
        return AnimatedTheme(
          data: isDark ? AppTheme.dark : AppTheme.light,
          duration: AppMotion.normal,
          curve: AppMotion.standard,
          child: child!,
        );
      },
    );
  }
}
