import 'package:airbrawl/core/router/app_router.dart';
import 'package:airbrawl/core/theme/app_theme.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// AirBrawl entry point.
///
/// Phases 1–2 boot strictly offline with zero blocking server calls.
/// Serverpod client wiring in `client.dart` remains intact and is initialized
/// lazily when persistence/arena features are used in Phase 3+.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const ProviderScope(
      child: AirBrawlApp(),
    ),
  );
}

class AirBrawlApp extends StatelessWidget {
  const AirBrawlApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'AirBrawl',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkNeon,
      routerConfig: appRouter,
    );
  }
}
