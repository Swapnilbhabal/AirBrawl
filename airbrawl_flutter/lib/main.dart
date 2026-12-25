import 'dart:async';

import 'package:airbrawl/core/router/app_router.dart';
import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/providers/audio_providers.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Hides ugly mid-screen desktop/web scrollbars while keeping scroll smooth.
class _CleanScrollBehavior extends MaterialScrollBehavior {
  const _CleanScrollBehavior();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const ProviderScope(
      child: AirBrawlApp(),
    ),
  );
}

class AirBrawlApp extends ConsumerStatefulWidget {
  const AirBrawlApp({super.key});

  @override
  ConsumerState<AirBrawlApp> createState() => _AirBrawlAppState();
}

class _AirBrawlAppState extends ConsumerState<AirBrawlApp>
    with WidgetsBindingObserver {
  String _lastRoute = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_onGlobalKeyEvent);
    appRouter.routerDelegate.addListener(_onRouteChanged);
    final audio = ref.read(audioServiceProvider);
    // Eagerly restore saved volume / mute preferences AND initialize players
    // before the first user interaction so browser gesture activation does not
    // expire waiting for AssetManifest / AudioPlayer creation.
    ref.read(audioSettingsProvider);
    unawaited(audio.ensureInitialized());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _onRouteChanged();
    });
  }

  void _onRouteChanged() {
    if (!mounted) return;
    final loc = appRouter.routerDelegate.currentConfiguration.uri.toString();
    if (loc == _lastRoute) return;
    _lastRoute = loc;
    ref.read(audioServiceProvider).setCurrentRoute(loc);
  }

  bool _onGlobalKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent && mounted) {
      final audio = ref.read(audioServiceProvider);
      if (!audio.isUnlocked || audio.isAudioBlocked) {
        unawaited(audio.unlockFromUserGesture());
      }
    }
    return false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    unawaited(
      ref.read(audioServiceProvider).handleAppLifecycleChange(state),
    );
  }

  @override
  void dispose() {
    appRouter.routerDelegate.removeListener(_onRouteChanged);
    HardwareKeyboard.instance.removeHandler(_onGlobalKeyEvent);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final audio = ref.read(audioServiceProvider);
    return MaterialApp.router(
      title: 'AirBrawl',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkNeon,
      scrollBehavior: const _CleanScrollBehavior(),
      routerConfig: appRouter,
      builder: (context, child) {
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) {
            if (!audio.isUnlocked || audio.isAudioBlocked) {
              unawaited(audio.unlockFromUserGesture());
            }
          },
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
