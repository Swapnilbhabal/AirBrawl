import 'dart:async';

import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/features/engine/render/fighter_skin.dart';
import 'package:airbrawl/features/engine/render/sprite_fighter_skin.dart';
import 'package:airbrawl/widgets/game_ui.dart';
import 'package:airbrawl/widgets/keycap_hint.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persisted flag for the first-run How To Play carousel.
class HowToPlayPrefs {
  static const String _key = 'airbrawl_hide_how_to_play_v1';

  static Future<bool> shouldAutoShow() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_key) != true;
  }

  static Future<void> setDontShowAgain(bool hide) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, hide);
  }
}

class _GuideCardData {
  const _GuideCardData({
    required this.title,
    required this.line1,
    required this.line2,
    required this.pose,
    required this.archetype,
    required this.accent,
  });

  final String title;
  final String line1;
  final String line2;
  final VisualPose pose;
  final FighterArchetype archetype;
  final Color accent;
}

/// Swipeable illustrated How To Play guide (`/how-to-play`).
class HowToPlayScreen extends StatefulWidget {
  const HowToPlayScreen({super.key});

  @override
  State<HowToPlayScreen> createState() => _HowToPlayScreenState();
}

class _HowToPlayScreenState extends State<HowToPlayScreen>
    with SingleTickerProviderStateMixin {
  static const List<_GuideCardData> _cards = <_GuideCardData>[
    _GuideCardData(
      title: '1. WIN THE RING',
      line1: 'Knock out your rival or lead on health when time runs out.',
      line2: 'Best of 3 fast arcade rounds.',
      pose: VisualPose.taunt,
      archetype: FighterArchetype.blaze,
      accent: AppTheme.sunnyYellow,
    ),
    _GuideCardData(
      title: '2. PUNCHES & GUARD',
      line1: 'Straight is fast. Hook hits hard. Uppercut breaks guard.',
      line2: 'Hold Guard to block 75% of normal damage.',
      pose: VisualPose.uppercut,
      archetype: FighterArchetype.blaze,
      accent: AppTheme.hotOrange,
    ),
    _GuideCardData(
      title: '3. PICK YOUR CONTROLS',
      line1: 'Phone: flick Straight, swing Hook, lift Uppercut, still Guard.',
      line2: 'Hold S / ↓ to Guard. Hold SPACE to charge ROAR, release to fire.',
      pose: VisualPose.straight,
      archetype: FighterArchetype.voltage,
      accent: AppTheme.cyan,
    ),
    _GuideCardData(
      title: '4. ROAR BLAST!',
      line1:
          'Fill your super meter, then shout or hold SPACE (P2: ENTER) to ROAR.',
      line2: 'Release SPACE to fire. The crowd adds bonus beam power!',
      pose: VisualPose.release,
      archetype: FighterArchetype.blaze,
      accent: AppTheme.magenta,
    ),
    _GuideCardData(
      title: '5. ARENA BATTLES',
      line1: 'Host on a laptop screen and scan the QR code from phones.',
      line2: 'Two fighters battle live while the crowd shouts!',
      pose: VisualPose.victory,
      archetype: FighterArchetype.voltage,
      accent: AppTheme.hotOrange,
    ),
    _GuideCardData(
      title: '6. PRO TIPS',
      line1: 'Calibrate punches and mic in the Training Lab.',
      line2: 'Turn on Commute Mode when playing on a moving bus or train.',
      pose: VisualPose.guard,
      archetype: FighterArchetype.blaze,
      accent: AppTheme.successGreen,
    ),
  ];

  final PageController _pageCtrl = PageController();
  late final AnimationController _anim;
  int _page = 0;
  bool _dontShowAgain = false;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    _anim.dispose();
    super.dispose();
  }

  void _finish() {
    unawaited(HowToPlayPrefs.setDontShowAgain(_dontShowAgain));
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _page == _cards.length - 1;

    return Scaffold(
      appBar: AppBar(title: const Text('HOW TO PLAY')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: <Widget>[
                  Expanded(
                    child: PageView.builder(
                      controller: _pageCtrl,
                      itemCount: _cards.length,
                      onPageChanged: (i) => setState(() => _page = i),
                      itemBuilder: (context, index) {
                        final card = _cards[index];
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: GamePanel(
                            color: const Color(0xFF201048),
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              children: <Widget>[
                                Expanded(
                                  child: AnimatedBuilder(
                                    animation: _anim,
                                    builder: (context, _) => CustomPaint(
                                      size: Size.infinite,
                                      painter: _GuidePosePainter(
                                        archetype: card.archetype,
                                        pose: card.pose,
                                        timeSec: _anim.value * 2.0,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  card.title,
                                  textAlign: TextAlign.center,
                                  style: AppTheme.displayTitle(
                                    size: 26,
                                    color: card.accent,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  card.line1,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.cream,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  card.line2,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppTheme.creamMuted,
                                  ),
                                ),
                                if (index == 2) ...<Widget>[
                                  const SizedBox(height: 10),
                                  const ControlsLegendStrip(
                                    showPlayer2: true,
                                    compact: true,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      for (int i = 0; i < _cards.length; i++)
                        Container(
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: i == _page ? 24 : 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: i == _page
                                ? AppTheme.sunnyYellow
                                : Colors.white24,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          value: _dontShowAgain,
                          title: const Text(
                            "Don't show again",
                            style: TextStyle(fontSize: 13),
                          ),
                          controlAffinity: ListTileControlAffinity.leading,
                          onChanged: (v) =>
                              setState(() => _dontShowAgain = v == true),
                        ),
                      ),
                      SizedBox(
                        width: 170,
                        child: GameButton(
                          label: isLast ? "LET'S FIGHT" : 'NEXT',
                          height: 48,
                          fontSize: 16,
                          topColor: isLast ? AppTheme.hotOrange : AppTheme.cyan,
                          bottomColor: isLast
                              ? const Color(0xFFD93F00)
                              : const Color(0xFF159AA8),
                          textColor: isLast ? AppTheme.cream : AppTheme.outline,
                          onPressed: () {
                            if (isLast) {
                              _finish();
                            } else {
                              _pageCtrl.nextPage(
                                duration: const Duration(milliseconds: 240),
                                curve: Curves.easeOutCubic,
                              );
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GuidePosePainter extends CustomPainter {
  const _GuidePosePainter({
    required this.archetype,
    required this.pose,
    required this.timeSec,
  });

  final FighterArchetype archetype;
  final VisualPose pose;
  final double timeSec;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    SpriteFighterSkin.shared.paintFighter(
      FighterDrawContext(
        canvas: canvas,
        feetCenter: Offset(size.width * 0.5, size.height * 0.92),
        scale: (size.height * 0.82).clamp(90.0, 220.0),
        facing: archetype == FighterArchetype.voltage ? -1.0 : 1.0,
        archetype: archetype,
        pose: pose,
        timeSec: timeSec,
        poseProgress: (timeSec * 0.5) % 1.0,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant _GuidePosePainter oldDelegate) =>
      oldDelegate.timeSec != timeSec ||
      oldDelegate.pose != pose ||
      oldDelegate.archetype != archetype;
}
