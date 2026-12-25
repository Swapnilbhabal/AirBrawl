import 'dart:async';

import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/features/audio/audio_service.dart';
import 'package:airbrawl/features/engine/render/arena_painter.dart';
import 'package:airbrawl/features/engine/render/fighter_skin.dart';
import 'package:airbrawl/features/engine/render/sprite_fighter_skin.dart';
import 'package:airbrawl/providers/audio_providers.dart';
import 'package:airbrawl/widgets/game_ui.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Bouncy arcade splash screen that preloads fighter sprites & audio once
/// while displaying a crisp loading bar, then unlocks audio on `TAP TO START`.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  final ArenaBackdropCache _backdropCache = ArenaBackdropCache();
  final SpriteFighterSkin _skin = SpriteFighterSkin.shared;
  late final AudioService _audio;
  late final AnimationController _entry;
  late final AnimationController _blink;
  Timer? _navTimer;
  bool _starting = false;
  double _loadProgress = 0.0;
  bool _preloadDone = false;

  @override
  void initState() {
    super.initState();
    _audio = ref.read(audioServiceProvider);
    ref.read(audioSettingsProvider);

    _entry = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();

    _blink = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
    )..repeat(reverse: true);

    unawaited(_preloadAssets());
  }

  Future<void> _preloadAssets() async {
    double spriteP = 0.0;
    double audioP = 0.0;
    void report() {
      if (!mounted) return;
      setState(
        () => _loadProgress = ((spriteP + audioP) * 0.5).clamp(0.0, 1.0),
      );
    }

    await Future.wait(<Future<void>>[
      _skin.precacheAll(
        onProgress: (p) {
          spriteP = p;
          report();
        },
      ),
      _audio.preloadAll(
        onProgress: (p) {
          audioP = p;
          report();
        },
      ),
    ]);
    if (mounted) {
      setState(() {
        _loadProgress = 1.0;
        _preloadDone = true;
      });
    }
  }

  Future<void> _onStart() async {
    if (_starting) return;
    setState(() => _starting = true);
    // Guarantee required fighter assets are ready before entering Home
    // (zero arbitrary delay — returns instantly when already preloaded).
    await _skin.precacheAll();
    unawaited(_audio.unlockAndStartMenu());
    _navTimer?.cancel();
    _navTimer = Timer(const Duration(milliseconds: 120), () {
      if (mounted) context.go('/home');
    });
  }

  @override
  void dispose() {
    _navTimer?.cancel();
    _entry.dispose();
    _blink.dispose();
    _backdropCache.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final logoCurve = CurvedAnimation(parent: _entry, curve: Curves.bounceOut);

    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _onStart,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Positioned.fill(
              child: AnimatedBuilder(
                animation: Listenable.merge(<Listenable>[_entry, _blink]),
                builder: (context, _) {
                  return CustomPaint(
                    painter: _SplashScenePainter(
                      cache: _backdropCache,
                      skin: _skin,
                      drawFighters: _skin.hasRequiredShowcaseSprites,
                      progress: logoCurve.value,
                      timeSec: _blink.value * 1.6,
                    ),
                  );
                },
              ),
            ),
            SafeArea(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    AnimatedBuilder(
                      animation: logoCurve,
                      builder: (context, child) {
                        return Transform.translate(
                          offset: Offset(0, -140 * (1.0 - logoCurve.value)),
                          child: child,
                        );
                      },
                      child: GameTitle(
                        text: 'AIRBRAWL',
                        size: width < 520 ? 52 : 84,
                        strokeWidth: 10,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const GameBadge(
                      label: 'SUPERPOWERS IN YOUR POCKET',
                      color: AppTheme.cyan,
                      textColor: AppTheme.outline,
                    ),
                    const SizedBox(height: 30),
                    if (!_preloadDone) ...<Widget>[
                      SizedBox(
                        width: 220,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: LinearProgressIndicator(
                            value: _loadProgress,
                            minHeight: 10,
                            backgroundColor: const Color(0x881B1030),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppTheme.sunnyYellow,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    AnimatedBuilder(
                      animation: _blink,
                      builder: (context, _) {
                        return Opacity(
                          opacity: _starting ? 1.0 : (0.6 + _blink.value * 0.4),
                          child: Transform.scale(
                            scale: 0.96 + _blink.value * 0.06,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 38,
                                vertical: 14,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.hotOrange,
                                borderRadius: BorderRadius.circular(28),
                                border: Border.all(
                                  color: AppTheme.outline,
                                  width: 3.5,
                                ),
                                boxShadow: const <BoxShadow>[
                                  BoxShadow(
                                    color: AppTheme.outline,
                                    offset: Offset(0, 5),
                                    blurRadius: 0,
                                  ),
                                ],
                              ),
                              child: Text(
                                _starting ? 'STARTING...' : 'TAP TO START',
                                style: AppTheme.displayTitle(
                                  size: 20,
                                  color: AppTheme.cream,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SplashScenePainter extends CustomPainter {
  const _SplashScenePainter({
    required this.cache,
    required this.skin,
    required this.drawFighters,
    required this.progress,
    required this.timeSec,
  });

  final ArenaBackdropCache cache;
  final FighterSkin skin;
  final bool drawFighters;
  final double progress;
  final double timeSec;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.drawPicture(cache.getStaticBackdrop(size));
    if (!drawFighters) return;

    final floorY = size.height * 0.85;
    final figH = (size.height * 0.56).clamp(160.0, 320.0);
    final jumpIn = (1.0 - progress) * size.width * 0.32;

    skin.paintFighter(
      FighterDrawContext(
        canvas: canvas,
        feetCenter: Offset(size.width * 0.22 - jumpIn, floorY),
        scale: figH,
        facing: 1.0,
        archetype: FighterArchetype.blaze,
        pose: VisualPose.taunt,
        timeSec: timeSec,
      ),
    );
    skin.paintFighter(
      FighterDrawContext(
        canvas: canvas,
        feetCenter: Offset(size.width * 0.78 + jumpIn, floorY),
        scale: figH,
        facing: -1.0,
        archetype: FighterArchetype.voltage,
        pose: VisualPose.taunt,
        timeSec: timeSec,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant _SplashScenePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.timeSec != timeSec ||
      oldDelegate.drawFighters != drawFighters;
}
