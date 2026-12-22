import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'application/app_settings_notifier.dart';
import 'core/theme/app_theme.dart';
import 'presentation/splash_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const ProviderScope(
      child: BoardStateCompanionApp(),
    ),
  );
}

class BoardStateCompanionApp extends ConsumerWidget {
  const BoardStateCompanionApp({
    super.key,
    this.home,
  });

  /// Optional entry widget; defaults to [SplashScreen].
  final Widget? home;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);

    return MaterialApp(
      title: 'BSC: MTG Token & Life Tracker',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(settings.themePalette),
      darkTheme: AppTheme.dark(settings.themePalette),
      themeMode: settings.themeMode,
      home: home ?? const SplashScreen(),
    );
  }
}
