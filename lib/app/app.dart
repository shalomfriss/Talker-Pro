import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/enums.dart';
import 'providers.dart';
import 'router.dart';
import 'theme.dart';

/// Root widget. Rebuilds theme when the active profile's theme mode changes and
/// clamps the OS text scale with the profile's additional multiplier.
class SpeakEasyApp extends ConsumerStatefulWidget {
  const SpeakEasyApp({super.key});

  @override
  ConsumerState<SpeakEasyApp> createState() => _SpeakEasyAppState();
}

class _SpeakEasyAppState extends ConsumerState<SpeakEasyApp> {
  final _router = AppRouter.build();

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(themeModeProvider);
    final userScale = ref.watch(settingsProvider).textScale;
    final platformBrightness = MediaQuery.maybePlatformBrightnessOf(context) ??
        Brightness.dark;

    return MaterialApp.router(
      title: 'SpeakEasy',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.themeFor(
        mode == AppThemeMode.system ? AppThemeMode.light : mode,
        platformBrightness: platformBrightness,
      ),
      darkTheme: AppTheme.themeFor(
        mode == AppThemeMode.system ? AppThemeMode.dark : mode,
        platformBrightness: platformBrightness,
      ),
      themeMode: switch (mode) {
        AppThemeMode.system => ThemeMode.system,
        AppThemeMode.light || AppThemeMode.monochrome => ThemeMode.light,
        AppThemeMode.dark ||
        AppThemeMode.highContrast =>
          ThemeMode.dark,
      },
      routerConfig: _router,
      builder: (context, child) {
        // Combine the OS text scale with the user's additional multiplier,
        // clamped so the UI paginates rather than breaking (spec: test 200%).
        final mq = MediaQuery.of(context);
        final combined = (mq.textScaler.scale(1.0) * userScale).clamp(0.8, 3.0);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(combined)),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
