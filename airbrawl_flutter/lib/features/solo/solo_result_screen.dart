import 'dart:async';
import 'dart:math' as math;

import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/features/audio/audio_service.dart';
import 'package:airbrawl/features/audio/sfx_synth.dart';
import 'package:airbrawl/features/engine/core/engine_models.dart';
import 'package:airbrawl/features/engine/render/fighter_skin.dart';
import 'package:airbrawl/features/engine/render/sprite_fighter_skin.dart';
import 'package:airbrawl/providers/audio_providers.dart';
import 'package:airbrawl/providers/backend_providers.dart';
import 'package:airbrawl_client/airbrawl_client.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Distinct Victory & Defeat result screens (V3):
/// - Caches `AudioService` in `initState()` (zero unmounted `ref` crashes).
/// - Plays `victoryTheme` OR `defeatTheme` strictly once (non-overlapping, non-looping).
/// - Stops result music immediately upon leaving.
/// - Completely distinct visual presentation, pose, lighting, and atmosphere.
class SoloResultScreen extends ConsumerStatefulWidget {
  const SoloResultScreen({super.key, required this.summary});

  final MatchSummary summary;

  @override
  ConsumerState<SoloResultScreen> createState() => _SoloResultScreenState();
}

class _SoloResultScreenState extends ConsumerState<SoloResultScreen>
    with TickerProviderStateMixin {
  final SpriteFighterSkin _skin = SpriteFighterSkin.shared;
  late final AudioService _audio;
  late final AnimationController _countAnim;
  late final AnimationController _loopAnim;
  int _lastTickBucket = -1;
  bool _themeStarted = false;
  int? _savedScore;
  bool _saveOffline = false;

  @override
  void initState() {
    super.initState();
    _audio = ref.read(audioServiceProvider);

    _loopAnim = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();

    _countAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..addListener(_onCountTick);

    if (!_themeStarted) {
      _themeStarted = true;
      final resultTheme = AudioService.resultThemeForMatch(
        winnerSide: widget.summary.winnerSide,
        viewerSide: FighterSide.left,
      );
      unawaited(_audio.playResultTheme(won: resultTheme == SfxId.victoryTheme));
      unawaited(_savePracticeMatch());
    }
    _countAnim.forward();
  }

  Future<void> _savePracticeMatch() async {
    try {
      final client = await ref.read(airbrawlClientProvider.future);
      final session = await ref.read(playerSessionProvider.future);
      final record = await saveMatchSummaryToServer(
        client: client,
        token: session.token,
        summary: widget.summary,
        mode: MatchMode.solo,
      );
      if (!mounted) return;
      setState(() {
        _savedScore = record?.score;
        _saveOffline = record == null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _saveOffline = true);
    }
  }

  void _onCountTick() {
    if (!mounted) return;
    final bucket = (_countAnim.value * 7).floor();
    if (bucket != _lastTickBucket && bucket < 7) {
      _lastTickBucket = bucket;
      unawaited(_audio.playSfx(SfxId.scoreTick, volumeScale: 0.35));
    }
  }

  void _leaveTo(String route, {bool confirm = false}) {
    unawaited(_audio.stopResultTheme());
    unawaited(_audio.playSfx(confirm ? SfxId.uiConfirm : SfxId.uiClick));
    unawaited(_audio.playMusic(SfxId.menuMusic));
    context.go(route);
  }

  @override
  void dispose() {
    _countAnim.removeListener(_onCountTick);
    _countAnim.dispose();
    _loopAnim.dispose();
    unawaited(_audio.stopResultTheme());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.summary;
    final won = s.leftWon;
    final accent = won ? AppTheme.heroGlow : AppTheme.dangerRed;
    final secondary = won ? AppTheme.roarCyan : AppTheme.villainGlow;
    final viewport = MediaQuery.sizeOf(context);
    final isWide = viewport.width >= 760;
    final isCompactHeight = viewport.height < 520;
    final baseBg = won ? const Color(0xFF050814) : const Color(0xFF06040D);

    return Scaffold(
      backgroundColor: baseBg,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          // Full-viewport celebratory vs moody background (100vw x 100vh)
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _loopAnim,
              builder: (context, _) {
                return CustomPaint(
                  size: Size.infinite,
                  painter: _ResultAtmospherePainter(
                    won: won,
                    phase: _loopAnim.value,
                  ),
                );
              },
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final short = constraints.maxHeight < 520;
                final panelH = short
                    ? (constraints.maxHeight - 36).clamp(180.0, 270.0)
                    : (isWide ? 360.0 : 230.0);
                final padH = isWide ? (short ? 24.0 : 40.0) : 20.0;
                final padV = short ? 12.0 : (isWide ? 32.0 : 20.0);
                final titleSize = short ? 34.0 : (isWide ? 54.0 : 42.0);
                final statGap = short ? 8.0 : 16.0;
                final rowPadV = short ? 2.5 : 6.0;

                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                      minWidth: constraints.maxWidth,
                    ),
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: padH,
                          vertical: padV,
                        ),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 940),
                          child: AnimatedBuilder(
                            animation: Listenable.merge(<Listenable>[
                              _countAnim,
                              _loopAnim,
                              _skin.readyNotifier,
                              _skin.decodeRevision,
                            ]),
                            builder: (context, _) {
                              final t = _countAnim.value;
                              final timeSec = _loopAnim.value * 4.0;

                              final characterPanel = Container(
                                height: panelH,
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.28),
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color: accent.withValues(alpha: 0.55),
                                    width: 1.8,
                                  ),
                                ),
                                child: CustomPaint(
                                  size: Size.infinite,
                                  painter: _ResultFighterPainter(
                                    skin: _skin,
                                    won: won,
                                    timeSec: timeSec,
                                  ),
                                ),
                              );

                              final primaryBtn = ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: accent,
                                  foregroundColor: Colors.black,
                                  padding: EdgeInsets.symmetric(
                                    vertical: short ? 10 : 14,
                                    horizontal: 18,
                                  ),
                                ),
                                onPressed: () =>
                                    _leaveTo('/practice', confirm: true),
                                icon: const Icon(Icons.replay_rounded),
                                label: Text(won ? 'REMATCH' : 'RETRY'),
                              );

                              final homeBtn = OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  padding: EdgeInsets.symmetric(
                                    vertical: short ? 10 : 12,
                                    horizontal: 16,
                                  ),
                                ),
                                onPressed: () => _leaveTo('/home'),
                                icon: const Icon(Icons.home_rounded, size: 18),
                                label: const Text('HOME'),
                              );

                              final statsPanel = Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Align(
                                    alignment: isWide
                                        ? Alignment.centerLeft
                                        : Alignment.center,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: accent.withValues(alpha: 0.2),
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      child: Text(
                                        won ? 'CHAMPION' : 'KNOCKED DOWN',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 1.8,
                                          color: accent,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: short ? 4 : 8),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: isWide
                                        ? Alignment.centerLeft
                                        : Alignment.center,
                                    child: Text(
                                      won ? 'VICTORY!' : 'DEFEAT',
                                      maxLines: 1,
                                      style: AppTheme.displayTitle(
                                        size: titleSize,
                                        color: accent,
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: short ? 2 : 4),
                                  Text(
                                    '${s.leftName}  ${s.roundsWon} – ${s.roundsLost}  ${s.opponentLabel}',
                                    textAlign: isWide
                                        ? TextAlign.left
                                        : TextAlign.center,
                                    style: TextStyle(
                                      fontSize: short ? 13 : 15,
                                      fontWeight: FontWeight.w700,
                                      color: secondary,
                                    ),
                                  ),
                                  SizedBox(height: statGap),
                                  Container(
                                    padding: EdgeInsets.all(short ? 12 : 16),
                                    decoration: BoxDecoration(
                                      color: AppTheme.bgCard.withValues(
                                        alpha: 0.88,
                                      ),
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: accent.withValues(alpha: 0.35),
                                      ),
                                    ),
                                    child: Column(
                                      children: <Widget>[
                                        _StatRow(
                                          'Damage Dealt',
                                          (s.damageDealt * t).toStringAsFixed(
                                            1,
                                          ),
                                          accent,
                                          verticalPad: rowPadV,
                                        ),
                                        _StatRow(
                                          'Damage Taken',
                                          (s.damageTaken * t).toStringAsFixed(
                                            1,
                                          ),
                                          Colors.white,
                                          verticalPad: rowPadV,
                                        ),
                                        _StatRow(
                                          'Max ROAR Charge',
                                          '${(s.maxChargeLevel * t * 100).round()}%',
                                          AppTheme.roarCyan,
                                          verticalPad: rowPadV,
                                        ),
                                        _StatRow(
                                          'ROAR BLASTs Landed',
                                          '${(s.superMovesLanded * t).round()}',
                                          AppTheme.roarCyan,
                                          verticalPad: rowPadV,
                                        ),
                                        _StatRow(
                                          'Duration',
                                          '${s.durationSeconds}s',
                                          AppTheme.textMuted,
                                          verticalPad: rowPadV,
                                        ),
                                        if (_savedScore != null)
                                          _StatRow(
                                            'Hall of Fame Score',
                                            '$_savedScore PTS',
                                            AppTheme.successGreen,
                                            verticalPad: rowPadV,
                                          )
                                        else if (_saveOffline)
                                          _StatRow(
                                            'Cloud Sync',
                                            'Offline',
                                            AppTheme.textMuted,
                                            verticalPad: rowPadV,
                                          ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(height: statGap),
                                  if (isCompactHeight)
                                    Row(
                                      children: <Widget>[
                                        Expanded(child: primaryBtn),
                                        const SizedBox(width: 10),
                                        homeBtn,
                                        if (!won) ...<Widget>[
                                          const SizedBox(width: 10),
                                          OutlinedButton.icon(
                                            style: OutlinedButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    vertical: 10,
                                                    horizontal: 12,
                                                  ),
                                            ),
                                            onPressed: () => _leaveTo('/lab'),
                                            icon: const Icon(
                                              Icons.sensors_rounded,
                                              size: 18,
                                            ),
                                            label: const Text('LAB'),
                                          ),
                                        ],
                                      ],
                                    )
                                  else ...<Widget>[
                                    primaryBtn,
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 10,
                                      runSpacing: 10,
                                      alignment: isWide
                                          ? WrapAlignment.start
                                          : WrapAlignment.center,
                                      children: <Widget>[
                                        if (!won)
                                          OutlinedButton.icon(
                                            onPressed: () => _leaveTo('/lab'),
                                            icon: const Icon(
                                              Icons.sensors_rounded,
                                              size: 18,
                                            ),
                                            label: const Text('TRAINING LAB'),
                                          ),
                                        homeBtn,
                                      ],
                                    ),
                                  ],
                                ],
                              );

                              if (isWide) {
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: <Widget>[
                                    Expanded(flex: 5, child: characterPanel),
                                    SizedBox(width: short ? 20 : 28),
                                    Expanded(flex: 6, child: statsPanel),
                                  ],
                                );
                              }
                              return Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  characterPanel,
                                  const SizedBox(height: 20),
                                  statsPanel,
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow(
    this.label,
    this.value,
    this.valueColor, {
    this.verticalPad = 6.0,
  });

  final String label;
  final String value;
  final Color valueColor;
  final double verticalPad;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: verticalPad),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppTheme.textMuted),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            fit: FlexFit.loose,
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 16,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultAtmospherePainter extends CustomPainter {
  const _ResultAtmospherePainter({required this.won, required this.phase});

  final bool won;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..style = PaintingStyle.fill;
    fill.shader = RadialGradient(
      center: const Alignment(0, -0.25),
      radius: 1.05,
      colors: won
          ? const <Color>[
              Color(0xFF1E2D5A),
              Color(0xFF0E1638),
              Color(0xFF050814),
            ]
          : const <Color>[
              Color(0xFF3A1024),
              Color(0xFF170B22),
              Color(0xFF06040D),
            ],
    ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, fill);
    fill.shader = null;

    if (won) {
      // Drifting golden/cyan confetti ribbons
      const colors = <Color>[
        AppTheme.heroGlow,
        AppTheme.roarCyan,
        AppTheme.heroOrange,
        Colors.white,
      ];
      for (int i = 0; i < 36; i++) {
        final x =
            ((i * 83 + math.sin(phase * math.pi * 2 + i) * 32) % size.width);
        final y = ((i * 59 + phase * size.height * 1.4) % size.height);
        fill.color = colors[i % colors.length].withValues(alpha: 0.55);
        canvas.drawRect(
          Rect.fromCenter(center: Offset(x, y), width: 8, height: 4),
          fill,
        );
      }
    } else {
      // Moody falling rain streaks on defeat
      final stroke = Paint()
        ..color = Colors.white.withValues(alpha: 0.14)
        ..strokeWidth = 1.4;
      for (int i = 0; i < 32; i++) {
        final x = (i * 71) % size.width;
        final y = ((i * 97 + phase * size.height * 2.0) % size.height);
        canvas.drawLine(Offset(x, y), Offset(x - 6, y + 22), stroke);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ResultAtmospherePainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.won != won;
}

class _ResultFighterPainter extends CustomPainter {
  const _ResultFighterPainter({
    required this.skin,
    required this.won,
    required this.timeSec,
  });

  final FighterSkin skin;
  final bool won;
  final double timeSec;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    skin.paintFighter(
      FighterDrawContext(
        canvas: canvas,
        feetCenter: Offset(size.width * 0.5, size.height * 0.88),
        scale: size.height * 0.72,
        facing: 1.0,
        archetype: FighterArchetype.blaze,
        pose: won ? VisualPose.victory : VisualPose.defeat,
        timeSec: timeSec,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant _ResultFighterPainter oldDelegate) =>
      oldDelegate.timeSec != timeSec || oldDelegate.won != won;
}
