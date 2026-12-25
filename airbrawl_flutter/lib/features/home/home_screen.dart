import 'dart:async';
import 'dart:math' as math;

import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/features/audio/audio_service.dart';
import 'package:airbrawl/features/audio/sfx_synth.dart';
import 'package:airbrawl/features/engine/render/arena_painter.dart';
import 'package:airbrawl/features/engine/render/fighter_skin.dart';
import 'package:airbrawl/features/engine/render/sprite_fighter_skin.dart';
import 'package:airbrawl/features/sensors/sensor_debug_overlay.dart';
import 'package:airbrawl/providers/audio_providers.dart';
import 'package:airbrawl/providers/sensor_providers.dart';
import 'package:airbrawl/widgets/keycap_hint.dart';
import 'package:flutter/foundation.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Home screen built to match `docs/reference/home_screen_target.png` and the
/// 9.4 s beat-synced loop in `docs/reference/home_video_frames.png`.
///
/// Music sync timestamps (tolerance ±0.1 s; falls back to a 9.4 s timer):
/// - `1.4 s`: gold logo flare + sparkle sweep
/// - `2.15 s`: flashing `VS` lightning emblem
/// - `3.9 s`: Blaze jab exchange → Voltage hurt flinch + yellow impact burst
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const double _loopFallbackSec = 9.4;

  final ArenaBackdropCache _backdropCache = ArenaBackdropCache();
  final SpriteFighterSkin _skin = SpriteFighterSkin.shared;
  late final AudioService _audio;
  late final AnimationController _clock;
  double _elapsedSec = 0.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _audio = ref.read(audioServiceProvider);
    _skin.readyNotifier.addListener(_onSpritesReadyChanged);
    _skin.decodeRevision.addListener(_onSpritesReadyChanged);
    unawaited(_skin.precacheAll());
    _clock =
        AnimationController(
            vsync: this,
            duration: const Duration(milliseconds: 9400),
          )
          ..addListener(_onTick)
          ..repeat();
    _audio.setPendingMusic(SfxId.menuMusic);
    unawaited(_audio.playMusic(SfxId.menuMusic));
  }

  void _onSpritesReadyChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      if (!_clock.isAnimating) _clock.repeat();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _clock.stop();
    }
  }

  void _onTick() {
    final pos = _audio.musicPositionSec;
    if (pos > 0.05 && _audio.currentMusic == SfxId.menuMusic) {
      _elapsedSec = pos % _loopFallbackSec;
    } else {
      _elapsedSec = _clock.value * _loopFallbackSec;
    }
  }

  @override
  void dispose() {
    _skin.readyNotifier.removeListener(_onSpritesReadyChanged);
    _skin.decodeRevision.removeListener(_onSpritesReadyChanged);
    WidgetsBinding.instance.removeObserver(this);
    _clock.removeListener(_onTick);
    _clock.dispose();
    _backdropCache.dispose();
    super.dispose();
  }

  void _open(String route) {
    unawaited(_audio.playSfx(SfxId.uiConfirm));
    context.push(route);
  }

  void _toggleMute() {
    final current = ref.read(audioSettingsProvider).asData?.value;
    final nextMuted = !(current?.muted ?? false);
    unawaited(
      ref
          .read(audioSettingsProvider.notifier)
          .updateSettings((s) => s.copyWith(muted: nextMuted)),
    );
    if (!nextMuted) {
      unawaited(
        _audio
            .unlockFromUserGesture(fallbackMusic: SfxId.menuMusic)
            .then((_) => _audio.playSfx(SfxId.uiClick)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final audioSettings =
        ref.watch(audioSettingsProvider).asData?.value ?? const AudioSettings();
    final showDebug = kDebugMode && ref.watch(debugOverlayVisibleProvider);
    final size = MediaQuery.sizeOf(context);
    final isWide = size.width >= 720 || size.width > size.height;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          // Full-bleed dark navy stadium backdrop + spotlights + side crowd + confetti
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _clock,
              builder: (context, _) => CustomPaint(
                painter: _StadiumBackdropPainter(t: _elapsedSec),
              ),
            ),
          ),

          SafeArea(
            child: isWide
                ? _buildWideLayout(audioSettings.muted)
                : _buildPortraitLayout(audioSettings.muted),
          ),

          if (showDebug)
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: SensorDebugPanel(
                compact: true,
                onClose: () => ref
                    .read(debugOverlayVisibleProvider.notifier)
                    .setVisible(false),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTopBar(bool muted) {
    final compact = MediaQuery.sizeOf(context).width < 520;
    final iconSize = compact ? 32.0 : 40.0;
    final gap = compact ? 5.0 : 8.0;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 20,
        vertical: compact ? 6 : 10,
      ),
      child: Row(
        children: <Widget>[
          // Top-left cyan pill tag matching home_screen_target.png
          Flexible(
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 10 : 16,
                vertical: compact ? 5 : 7,
              ),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: <Color>[Color(0xFF39F3FF), Color(0xFF00B8D4)],
                ),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF0E1D3B), width: 2.5),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x66000000),
                    offset: Offset(0, 3),
                    blurRadius: 0,
                  ),
                ],
              ),
              child: Text(
                'SUPERPOWERS IN YOUR POCKET',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Nunito',
                  fontWeight: FontWeight.w900,
                  fontSize: compact ? 10 : 12,
                  letterSpacing: 0.4,
                  color: const Color(0xFF0B142C),
                ),
              ),
            ),
          ),
          SizedBox(width: gap),
          _RoundTopIcon(
            size: iconSize,
            tooltip: 'How To Play',
            icon: Icons.help_outline_rounded,
            topColor: const Color(0xFF4AD9FF),
            bottomColor: const Color(0xFF1A84B8),
            onPressed: () => _open('/how-to-play'),
          ),
          SizedBox(width: gap),
          _RoundTopIcon(
            size: iconSize,
            tooltip: 'Hall of Fame',
            icon: Icons.emoji_events_rounded,
            topColor: const Color(0xFFFFD84D),
            bottomColor: const Color(0xFFE08C00),
            onPressed: () => _open('/hall'),
          ),
          SizedBox(width: gap),
          _RoundTopIcon(
            size: iconSize,
            tooltip: 'Training Lab',
            icon: Icons.sensors_rounded,
            topColor: const Color(0xFF5CE65C),
            bottomColor: const Color(0xFF1E9B2E),
            onPressed: () => _open('/lab'),
          ),
          SizedBox(width: gap),
          _RoundTopIcon(
            size: iconSize,
            tooltip: 'Settings',
            icon: Icons.settings_rounded,
            topColor: const Color(0xFF9EA6BD),
            bottomColor: const Color(0xFF575F7A),
            onPressed: () => _open('/settings'),
          ),
          SizedBox(width: gap),
          if (kIsWeb && !muted && !compact)
            ListenableBuilder(
              listenable: Listenable.merge(<Listenable>[
                _audio.unlockedNotifier,
                _audio.audioBlockedNotifier,
              ]),
              builder: (context, _) {
                final unlocked = _audio.isUnlocked;
                final blocked = _audio.isAudioBlocked;
                if (unlocked && !blocked) return const SizedBox.shrink();
                return Padding(
                  padding: EdgeInsets.only(right: gap),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        unawaited(
                          _audio
                              .unlockFromUserGesture(
                                fallbackMusic: SfxId.menuMusic,
                              )
                              .then((_) => _audio.playSfx(SfxId.uiClick)),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: blocked
                              ? const Color(0xDD4B152B)
                              : const Color(0xCC1C1440),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: blocked
                                ? const Color(0xFFFF6E6E)
                                : const Color(0xAA2DE2E6),
                            width: 1.3,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              blocked
                                  ? Icons.volume_off_rounded
                                  : Icons.volume_up_rounded,
                              size: 13,
                              color: blocked
                                  ? const Color(0xFFFF9A9A)
                                  : const Color(0xFF2DE2E6),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              blocked ? 'RETRY AUDIO' : 'ENABLE AUDIO',
                              style: TextStyle(
                                fontFamily: 'Nunito',
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.6,
                                color: blocked
                                    ? const Color(0xFFFFB2B2)
                                    : const Color(0xFF2DE2E6),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          _RoundTopIcon(
            size: iconSize,
            tooltip: muted ? 'Unmute' : 'Mute',
            icon: muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
            topColor: muted ? const Color(0xFFFF6E6E) : const Color(0xFF9EA6BD),
            bottomColor: muted
                ? const Color(0xFFB32020)
                : const Color(0xFF575F7A),
            onPressed: _toggleMute,
          ),
        ],
      ),
    );
  }

  Widget _buildWideLayout(bool muted) {
    final height = MediaQuery.sizeOf(context).height;
    final short = height < 500;
    return Column(
      children: <Widget>[
        _buildTopBar(muted),
        const Divider(height: 1, thickness: 1, color: Color(0x337089C8)),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1240),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: short ? 18 : 28,
                  vertical: short ? 6 : 14,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    // LEFT column: 3D gold logo + ribbon + 4 chunky buttons
                    Expanded(
                      flex: 5,
                      child: AnimatedBuilder(
                        animation: _clock,
                        builder: (context, _) => FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.center,
                          child: SizedBox(
                            width: 460,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                GestureDetector(
                                  onLongPress: kDebugMode
                                      ? () => ref
                                            .read(
                                              debugOverlayVisibleProvider
                                                  .notifier,
                                            )
                                            .toggle()
                                      : null,
                                  child: _GoldLogo(
                                    flare: _pulseAt(_elapsedSec, 1.4, 0.45),
                                    size: short ? 54 : 68,
                                  ),
                                ),
                                SizedBox(height: short ? 4 : 6),
                                const _TaglineRibbon(),
                                SizedBox(height: short ? 10 : 18),
                                _TargetMenuButton(
                                  title: 'ARENA — BIG SCREEN BATTLE',
                                  subtitle:
                                      'Host a room with QR code + 2 phones',
                                  icon: Icons.tv_rounded,
                                  topColor: const Color(0xFFFFC233),
                                  bottomColor: const Color(0xFFFF6D00),
                                  edgeColor: const Color(0xFFB33D00),
                                  glintPhase: (_elapsedSec - 1.0) % 4.0,
                                  onPressed: () => _open('/arena'),
                                ),
                                SizedBox(height: short ? 7 : 10),
                                _TargetMenuButton(
                                  title: 'JOIN AS FIGHTER',
                                  icon: Icons.sports_mma_rounded,
                                  topColor: const Color(0xFFFF4B5C),
                                  bottomColor: const Color(0xFFD61932),
                                  edgeColor: const Color(0xFF8A0A1B),
                                  glintPhase: (_elapsedSec - 2.0) % 4.0,
                                  onPressed: () => _open('/fight'),
                                ),
                                SizedBox(height: short ? 7 : 10),
                                _TargetMenuButton(
                                  title: 'JOIN AS CROWD',
                                  icon: Icons.campaign_rounded,
                                  topColor: const Color(0xFFFF59B4),
                                  bottomColor: const Color(0xFFD91E84),
                                  edgeColor: const Color(0xFF8C0E54),
                                  glintPhase: (_elapsedSec - 2.8) % 4.0,
                                  onPressed: () => _open('/crowd'),
                                ),
                                SizedBox(height: short ? 7 : 10),
                                _TargetMenuButton(
                                  title: 'PRACTICE',
                                  icon: Icons.fitness_center_rounded,
                                  topColor: const Color(0xFF42F2FF),
                                  bottomColor: const Color(0xFF00A8C6),
                                  edgeColor: const Color(0xFF00677D),
                                  glintPhase: (_elapsedSec - 3.6) % 4.0,
                                  onPressed: () => _open('/practice'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: short ? 18 : 28),
                    // RIGHT column: Gold-bracketed live arena showcase
                    Expanded(
                      flex: 6,
                      child: AspectRatio(
                        aspectRatio: 1.24,
                        child: _GoldBracketArena(
                          cache: _backdropCache,
                          skin: _skin,
                          clock: _clock,
                          elapsedProvider: () => _elapsedSec,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (kIsWeb && !short)
          const Padding(
            padding: EdgeInsets.only(left: 16, right: 16, bottom: 10),
            child: ControlsLegendStrip(
              showPlayer2: true,
              compact: false,
            ),
          ),
      ],
    );
  }

  Widget _buildPortraitLayout(bool muted) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _buildTopBar(muted),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _GoldLogo(flare: _pulseAt(_elapsedSec, 1.4, 0.45), size: 50),
                const SizedBox(height: 6),
                const _TaglineRibbon(),
                const SizedBox(height: 14),
                SizedBox(
                  height: 220,
                  child: _GoldBracketArena(
                    cache: _backdropCache,
                    skin: _skin,
                    clock: _clock,
                    elapsedProvider: () => _elapsedSec,
                  ),
                ),
                const SizedBox(height: 16),
                _TargetMenuButton(
                  title: 'JOIN AS FIGHTER',
                  subtitle: 'Use this phone as a controller',
                  icon: Icons.sports_mma_rounded,
                  topColor: const Color(0xFFFF4B5C),
                  bottomColor: const Color(0xFFD61932),
                  edgeColor: const Color(0xFF8A0A1B),
                  glintPhase: _elapsedSec % 4.0,
                  onPressed: () => _open('/fight'),
                ),
                const SizedBox(height: 10),
                _TargetMenuButton(
                  title: 'ARENA — BIG SCREEN BATTLE',
                  subtitle: 'Host a room with QR code',
                  icon: Icons.tv_rounded,
                  topColor: const Color(0xFFFFC233),
                  bottomColor: const Color(0xFFFF6D00),
                  edgeColor: const Color(0xFFB33D00),
                  glintPhase: (_elapsedSec - 1.0) % 4.0,
                  onPressed: () => _open('/arena'),
                ),
                const SizedBox(height: 10),
                _TargetMenuButton(
                  title: 'JOIN AS CROWD',
                  icon: Icons.campaign_rounded,
                  topColor: const Color(0xFFFF59B4),
                  bottomColor: const Color(0xFFD91E84),
                  edgeColor: const Color(0xFF8C0E54),
                  glintPhase: (_elapsedSec - 2.0) % 4.0,
                  onPressed: () => _open('/crowd'),
                ),
                const SizedBox(height: 10),
                _TargetMenuButton(
                  title: 'PRACTICE',
                  icon: Icons.fitness_center_rounded,
                  topColor: const Color(0xFF42F2FF),
                  bottomColor: const Color(0xFF00A8C6),
                  edgeColor: const Color(0xFF00677D),
                  glintPhase: (_elapsedSec - 3.0) % 4.0,
                  onPressed: () => _open('/practice'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static double _pulseAt(double t, double target, double halfWidth) {
    final d = (t - target).abs();
    if (d >= halfWidth) return 0.0;
    return 1.0 - d / halfWidth;
  }
}

class _GoldLogo extends StatelessWidget {
  const _GoldLogo({required this.flare, required this.size});

  final double flare;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: <Widget>[
        // Extruded dark-brown drop edge
        Transform.translate(
          offset: const Offset(0, 6),
          child: Text(
            'AIRBRAWL',
            style: TextStyle(
              fontFamily: 'LilitaOne',
              fontSize: size,
              letterSpacing: 2.0,
              color: const Color(0xFF2B1103),
            ),
          ),
        ),
        // Thick outline stroke
        Text(
          'AIRBRAWL',
          style: TextStyle(
            fontFamily: 'LilitaOne',
            fontSize: size,
            letterSpacing: 2.0,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 9
              ..strokeJoin = StrokeJoin.round
              ..color = const Color(0xFF3E1803),
          ),
        ),
        // Gold vertical gradient fill
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: flare > 0.25
                ? const <Color>[
                    Color(0xFFFFFFFF),
                    Color(0xFFFFEA59),
                    Color(0xFFFF9800),
                    Color(0xFFD65A00),
                  ]
                : const <Color>[
                    Color(0xFFFFF480),
                    Color(0xFFFFC107),
                    Color(0xFFFF8F00),
                    Color(0xFFD65A00),
                  ],
          ).createShader(bounds),
          child: Text(
            'AIRBRAWL',
            style: TextStyle(
              fontFamily: 'LilitaOne',
              fontSize: size,
              letterSpacing: 2.0,
              color: Colors.white,
            ),
          ),
        ),
        if (flare > 0.1)
          Positioned(
            right: 26,
            top: 4,
            child: Opacity(
              opacity: flare.clamp(0.0, 1.0),
              child: const Icon(
                Icons.auto_awesome_rounded,
                size: 32,
                color: Color(0xFFFFF8B0),
              ),
            ),
          ),
      ],
    );
  }
}

class _TaglineRibbon extends StatelessWidget {
  const _TaglineRibbon();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xDD1A1F3C),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF47558E), width: 1.8),
      ),
      child: RichText(
        textAlign: TextAlign.center,
        text: const TextSpan(
          style: TextStyle(
            fontFamily: 'Nunito',
            fontWeight: FontWeight.w800,
            fontSize: 13.5,
            color: AppTheme.cream,
          ),
          children: <InlineSpan>[
            TextSpan(text: 'Swing your phone. Guard. Shout for '),
            TextSpan(
              text: 'ROAR BLAST!',
              style: TextStyle(
                color: Color(0xFFFFE14D),
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TargetMenuButton extends StatefulWidget {
  const _TargetMenuButton({
    required this.title,
    this.subtitle,
    required this.icon,
    required this.topColor,
    required this.bottomColor,
    required this.edgeColor,
    required this.glintPhase,
    required this.onPressed,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final Color topColor;
  final Color bottomColor;
  final Color edgeColor;
  final double glintPhase;
  final VoidCallback onPressed;

  @override
  State<_TargetMenuButton> createState() => _TargetMenuButtonState();
}

class _TargetMenuButtonState extends State<_TargetMenuButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final dy = _pressed ? 3.5 : 0.0;
    final hasSub = widget.subtitle != null;
    final showGlint = widget.glintPhase >= 0.0 && widget.glintPhase <= 0.6;
    final glintAlign = -1.3 + (widget.glintPhase / 0.6) * 2.6;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onPressed();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 80),
        transform: Matrix4.translationValues(0, dy, 0),
        height: hasSub ? 66 : 49,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[widget.topColor, widget.bottomColor],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF1A102E), width: 3.0),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: widget.edgeColor,
              offset: Offset(0, _pressed ? 1.5 : 4.5),
              blurRadius: 0,
            ),
            BoxShadow(
              color: const Color(0xFF1A102E),
              offset: Offset(0, _pressed ? 2.5 : 6.0),
              blurRadius: 0,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: Stack(
            children: <Widget>[
              // Soft top gloss strip
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 16,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        Colors.white.withValues(alpha: 0.28),
                        Colors.white.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
              if (showGlint)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(glintAlign - 0.28, -1),
                        end: Alignment(glintAlign + 0.28, 1),
                        colors: const <Color>[
                          Colors.transparent,
                          Color(0x55FFFFFF),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        widget.icon,
                        color: Colors.white,
                        size: hasSub ? 28 : 22,
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: hasSub
                              ? CrossAxisAlignment.start
                              : CrossAxisAlignment.center,
                          children: <Widget>[
                            Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'LilitaOne',
                                fontSize: hasSub ? 19 : 17,
                                letterSpacing: 0.8,
                                color: Colors.white,
                                shadows: const <Shadow>[
                                  Shadow(
                                    color: Color(0xCC1A102E),
                                    offset: Offset(0, 2),
                                    blurRadius: 0,
                                  ),
                                ],
                              ),
                            ),
                            if (hasSub)
                              Text(
                                widget.subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Nunito',
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF2B1103),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundTopIcon extends StatelessWidget {
  const _RoundTopIcon({
    this.size = 40.0,
    required this.tooltip,
    required this.icon,
    required this.topColor,
    required this.bottomColor,
    required this.onPressed,
  });

  final double size;
  final String tooltip;
  final IconData icon;
  final Color topColor;
  final Color bottomColor;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onPressed,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[topColor, bottomColor],
            ),
            border: Border.all(color: const Color(0xFF141830), width: 2.5),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x88000000),
                offset: Offset(0, 3),
                blurRadius: 0,
              ),
            ],
          ),
          child: Icon(icon, color: Colors.white, size: size * 0.5),
        ),
      ),
    );
  }
}

class _GoldBracketArena extends StatelessWidget {
  const _GoldBracketArena({
    required this.cache,
    required this.skin,
    required this.clock,
    required this.elapsedProvider,
  });

  final ArenaBackdropCache cache;
  final SpriteFighterSkin skin;
  final Animation<double> clock;
  final double Function() elapsedProvider;

  @override
  Widget build(BuildContext context) {
    final ready = skin.hasRequiredShowcaseSprites;
    final failed = skin.isPrecacheComplete && !ready;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFFC107), width: 4),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x99000000),
            offset: Offset(0, 8),
            blurRadius: 20,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            AnimatedBuilder(
              animation: clock,
              builder: (context, _) => CustomPaint(
                painter: _HomeShowcasePainter(
                  cache: cache,
                  skin: skin,
                  drawFighters: ready,
                  t: elapsedProvider(),
                ),
              ),
            ),
            if (!ready && !failed)
              const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: Color(0xFFFFE14D),
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'LOADING FIGHTERS...',
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.0,
                        color: AppTheme.cream,
                      ),
                    ),
                  ],
                ),
              ),
            if (failed)
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Icon(
                      Icons.image_not_supported_outlined,
                      size: 32,
                      color: AppTheme.creamMuted,
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Fighters unavailable',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.cream,
                      ),
                    ),
                    const SizedBox(height: 6),
                    OutlinedButton(
                      onPressed: () =>
                          unawaited(skin.precacheAll(forceRetry: true)),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HomeShowcasePainter extends CustomPainter {
  const _HomeShowcasePainter({
    required this.cache,
    required this.skin,
    required this.drawFighters,
    required this.t,
  });

  final ArenaBackdropCache cache;
  final FighterSkin skin;
  final bool drawFighters;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.drawPicture(cache.getStaticBackdrop(size, showBanner: false));

    if (!drawFighters) return;

    final floorY = size.height * 0.87;
    final figH = (size.height * 0.62).clamp(110.0, 310.0);

    // Beat-synced animation moments matching home_video_frames.png
    final isPunchBeat = (t - 3.9).abs() < 0.35;
    final isVsFlash = (t - 2.15).abs() < 0.3;

    skin.paintFighter(
      FighterDrawContext(
        canvas: canvas,
        feetCenter: Offset(size.width * 0.28, floorY),
        scale: figH,
        facing: 1.0,
        archetype: FighterArchetype.blaze,
        pose: isPunchBeat ? VisualPose.straight : VisualPose.idle,
        poseProgress: isPunchBeat ? ((t - 3.55) / 0.7).clamp(0.0, 1.0) : 0.0,
        isActiveStrike: isPunchBeat,
        timeSec: t,
      ),
    );
    skin.paintFighter(
      FighterDrawContext(
        canvas: canvas,
        feetCenter: Offset(size.width * 0.72, floorY),
        scale: figH,
        facing: -1.0,
        archetype: FighterArchetype.voltage,
        pose: isPunchBeat ? VisualPose.hurt : VisualPose.idle,
        poseProgress: isPunchBeat ? ((t - 3.55) / 0.7).clamp(0.0, 1.0) : 0.0,
        timeSec: t + 0.3,
      ),
    );

    // Impact starburst during the 3.9 s punch exchange
    if (isPunchBeat) {
      final center = Offset(size.width * 0.56, size.height * 0.52);
      final burst = Paint()..color = const Color(0xFFFFEA00);
      canvas.drawCircle(center, 22, burst);
      burst.color = Colors.white;
      canvas.drawCircle(center, 11, burst);
    }

    // Flashing gold/orange VS emblem between fighters
    final vsScale = isVsFlash ? 1.24 : (1.0 + math.sin(t * 4.0) * 0.05);
    canvas.save();
    canvas.translate(size.width * 0.5, size.height * 0.46);
    canvas.scale(vsScale, vsScale);
    final tp = TextPainter(
      text: const TextSpan(
        text: 'VS',
        style: TextStyle(
          fontFamily: 'LilitaOne',
          fontSize: 48,
          color: Color(0xFFFFE14D),
          shadows: <Shadow>[
            Shadow(
              color: Color(0xFF8C1D00),
              offset: Offset(0, 4),
              blurRadius: 0,
            ),
            Shadow(
              color: Color(0xFFFF3D00),
              blurRadius: 16,
            ),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(-tp.width * 0.5, -tp.height * 0.5));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HomeShowcasePainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.drawFighters != drawFighters;
}

class _ConfettiSpec {
  const _ConfettiSpec({
    required this.xFrac,
    required this.yOffset,
    required this.speed,
    required this.swayAmp,
    required this.swayFreq,
    required this.width,
    required this.height,
    required this.spinSpeed,
    required this.colorIndex,
  });

  final double xFrac;
  final double yOffset;
  final double speed;
  final double swayAmp;
  final double swayFreq;
  final double width;
  final double height;
  final double spinSpeed;
  final int colorIndex;
}

/// Energetic championship arena backdrop using a pre-allocated deterministic
/// particle field (68 rotating confetti ribbons + 18 glowing floating sparks +
/// 8 twinkling stars) with zero per-frame allocations.
class _StadiumBackdropPainter extends CustomPainter {
  const _StadiumBackdropPainter({required this.t});

  final double t;

  static const List<Color> _palette = <Color>[
    Color(0xFF42F2FF), // cyan
    Color(0xFFFF7A1A), // orange
    Color(0xFFFFE14D), // yellow
    Color(0xFFFF59B4), // pink
    Color(0xFFA855F7), // purple
    Color(0xFF4D8BFF), // blue
  ];

  static final List<_ConfettiSpec> _confetti = List<_ConfettiSpec>.generate(
    68,
    (i) {
      final r1 = ((i * 73 + 17) % 100) / 100.0;
      final r2 = ((i * 41 + 29) % 100) / 100.0;
      final r3 = ((i * 19 + 7) % 100) / 100.0;
      // Push distribution slightly heavier toward the outer arena edges
      final biasedX = r1 < 0.5
          ? (r1 * 2) * 0.42
          : (0.58 + (r1 - 0.5) * 2 * 0.42);
      final xFrac = (i % 4 == 0) ? r1 : biasedX;
      return _ConfettiSpec(
        xFrac: xFrac,
        yOffset: r2,
        speed: 0.035 + r3 * 0.055,
        swayAmp: 12.0 + r2 * 22.0,
        swayFreq: 0.6 + r3 * 1.1,
        width: 6.5 + (i % 4) * 1.8,
        height: 3.2 + (i % 3) * 1.1,
        spinSpeed: (i.isEven ? 1.0 : -1.0) * (1.2 + r3 * 2.4),
        colorIndex: i % _palette.length,
      );
    },
    growable: false,
  );

  static final Paint _fillPaint = Paint();
  static final Paint _glowPaint = Paint()
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);

  static double _beatPulse(double time, double target) {
    final d = (time - target).abs();
    return d < 0.35 ? (1.0 - d / 0.35) : 0.0;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    // 1. Deep navy championship sky gradient
    _fillPaint.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[
        Color(0xFF0A102E),
        Color(0xFF171E4A),
        Color(0xFF0F1334),
      ],
    ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, _fillPaint);
    _fillPaint.shader = null;

    // 2. Subtle beat-synced radial crowd energy pulse waves (1.4s, 2.15s, 3.9s)
    final energyPulse = math.max(
      _beatPulse(t, 1.4),
      math.max(_beatPulse(t, 2.15), _beatPulse(t, 3.9)),
    );
    if (energyPulse > 0.01) {
      _fillPaint.shader = RadialGradient(
        center: const Alignment(0.0, -0.05),
        radius: 0.9,
        colors: <Color>[
          const Color(0xFFFFC107).withValues(alpha: 0.09 * energyPulse),
          const Color(0xFF42F2FF).withValues(alpha: 0.06 * energyPulse),
          Colors.transparent,
        ],
      ).createShader(Offset.zero & size);
      canvas.drawRect(Offset.zero & size, _fillPaint);
      _fillPaint.shader = null;
    }

    // 3. Sweeping warm diagonal spotlight cones from upper corners
    final sweep = math.sin(t * 0.68) * size.width * 0.04;
    final leftCone = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.17, 0)
      ..lineTo(size.width * 0.44 + sweep, size.height)
      ..lineTo(0, size.height)
      ..close();
    _fillPaint.shader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[Color(0x36FFD166), Color(0x00FFD166)],
    ).createShader(Offset.zero & size);
    canvas.drawPath(leftCone, _fillPaint);

    final rightCone = Path()
      ..moveTo(size.width, 0)
      ..lineTo(size.width * 0.83, 0)
      ..lineTo(size.width * 0.56 - sweep, size.height)
      ..lineTo(size.width, size.height)
      ..close();
    _fillPaint.shader = const LinearGradient(
      begin: Alignment.topRight,
      end: Alignment.bottomLeft,
      colors: <Color>[Color(0x36FFD166), Color(0x00FFD166)],
    ).createShader(Offset.zero & size);
    canvas.drawPath(rightCone, _fillPaint);
    _fillPaint.shader = null;

    // 4. Floating glowing ambient sparks (18)
    for (int i = 0; i < 18; i++) {
      final base = _confetti[i * 3];
      final x =
          (base.xFrac * size.width +
              math.sin(t * (0.9 + (i % 3) * 0.2) + i) * 18) %
          size.width;
      final y =
          ((1.0 - (base.yOffset + t * (0.04 + (i % 4) * 0.012)) % 1.0) *
          size.height);
      final twinkle = 0.35 + 0.55 * (0.5 + 0.5 * math.sin(t * 2.8 + i * 1.7));
      final color = _palette[i % _palette.length];
      _glowPaint.color = color.withValues(alpha: 0.34 * twinkle);
      canvas.drawCircle(Offset(x, y), 4.5 + energyPulse * 1.8, _glowPaint);
      _fillPaint.color = Colors.white.withValues(alpha: 0.65 * twinkle);
      canvas.drawCircle(Offset(x, y), 1.8, _fillPaint);
    }

    // 5. Rotating, drifting championship confetti ribbons (68, pre-allocated)
    for (int i = 0; i < _confetti.length; i++) {
      final c = _confetti[i];
      final x =
          (c.xFrac * size.width +
              math.sin(t * c.swayFreq + i * 0.7) * c.swayAmp) %
          size.width;
      final y = ((c.yOffset + t * c.speed) % 1.0) * size.height;
      // Keep center area softer so logo, buttons & fighters stay razor-readable
      final edgeFactor = (c.xFrac < 0.22 || c.xFrac > 0.78) ? 1.0 : 0.68;
      final alpha = (0.42 + 0.28 * energyPulse) * edgeFactor;
      _fillPaint.color = _palette[c.colorIndex].withValues(alpha: alpha);

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(t * c.spinSpeed + i);
      final flipY = math.cos(t * c.spinSpeed * 0.8 + i).abs().clamp(0.28, 1.0);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: c.width,
          height: c.height * flipY,
        ),
        _fillPaint,
      );
      canvas.restore();
    }

    // 6. Occasional twinkling four-point sparkles near stadium top/sides (8)
    for (int i = 0; i < 8; i++) {
      final phase = (math.sin(t * (2.2 + (i % 3) * 0.5) + i * 2.1) + 1.0) * 0.5;
      if (phase < 0.35) continue;
      final sx =
          size.width * (i.isEven ? (0.05 + i * 0.04) : (0.95 - i * 0.03));
      final sy = size.height * (0.14 + (i % 4) * 0.16);
      final r = (5.0 + energyPulse * 3.0) * phase;
      _fillPaint.color = const Color(
        0xFFFFF6B3,
      ).withValues(alpha: 0.72 * phase);
      final star = Path()
        ..moveTo(sx, sy - r)
        ..lineTo(sx + r * 0.28, sy - r * 0.28)
        ..lineTo(sx + r, sy)
        ..lineTo(sx + r * 0.28, sy + r * 0.28)
        ..lineTo(sx, sy + r)
        ..lineTo(sx - r * 0.28, sy + r * 0.28)
        ..lineTo(sx - r, sy)
        ..lineTo(sx - r * 0.28, sy - r * 0.28)
        ..close();
      canvas.drawPath(star, _fillPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _StadiumBackdropPainter oldDelegate) =>
      (oldDelegate.t - t).abs() > 0.012;
}
