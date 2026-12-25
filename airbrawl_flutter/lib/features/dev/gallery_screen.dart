import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/features/engine/render/arena_painter.dart';
import 'package:airbrawl/features/engine/render/fighter_skin.dart';
import 'package:airbrawl/features/engine/render/sprite_fighter_skin.dart';
import 'package:airbrawl/widgets/game_ui.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Developer visual review gallery (`/dev/gallery`) showcasing every pose AND
/// every eye/mouth expression of **BLAZE** and **VOLTAGE** over the arena.
class DevGalleryScreen extends StatefulWidget {
  const DevGalleryScreen({super.key});

  @override
  State<DevGalleryScreen> createState() => _DevGalleryScreenState();
}

class _DevGalleryScreenState extends State<DevGalleryScreen>
    with SingleTickerProviderStateMixin {
  final SpriteFighterSkin _skin = SpriteFighterSkin.shared;
  final ArenaBackdropCache _backdrop = ArenaBackdropCache();
  late final Ticker _ticker;
  double _timeSec = 0.0;
  bool _playing = true;
  double _scrub = 0.0;
  FighterArchetype _selected = FighterArchetype.blaze;
  int _tab = 0; // 0 = Poses, 1 = Expressions

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      if (_playing) {
        setState(() => _timeSec = elapsed.inMilliseconds / 1000.0);
      }
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _backdrop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('DEV GALLERY'),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SegmentedButton<FighterArchetype>(
              segments: const <ButtonSegment<FighterArchetype>>[
                ButtonSegment(
                  value: FighterArchetype.blaze,
                  label: Text('BLAZE'),
                ),
                ButtonSegment(
                  value: FighterArchetype.voltage,
                  label: Text('VOLTAGE'),
                ),
              ],
              selected: <FighterArchetype>{_selected},
              onSelectionChanged: (sel) =>
                  setState(() => _selected = sel.first),
            ),
          ),
        ],
      ),
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: CustomPaint(painter: _BackdropPainter(_backdrop)),
          ),
          Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.center,
                  children: <Widget>[
                    SegmentedButton<int>(
                      segments: const <ButtonSegment<int>>[
                        ButtonSegment(value: 0, label: Text('ALL POSES')),
                        ButtonSegment(value: 1, label: Text('EXPRESSIONS')),
                      ],
                      selected: <int>{_tab},
                      onSelectionChanged: (sel) =>
                          setState(() => _tab = sel.first),
                    ),
                    IconButton.filledTonal(
                      tooltip: _playing ? 'Pause' : 'Play',
                      onPressed: () => setState(() => _playing = !_playing),
                      icon: Icon(
                        _playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                      ),
                    ),
                    SizedBox(
                      width: 180,
                      child: Slider(
                        value: _playing ? ((_timeSec * 0.6) % 1.0) : _scrub,
                        onChanged: (v) => setState(() {
                          _playing = false;
                          _scrub = v;
                          _timeSec = v * 2.0;
                        }),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _tab == 0 ? _buildPosesGrid() : _buildExpressionsGrid(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPosesGrid() {
    final poses = VisualPose.values;
    return GridView.builder(
      padding: const EdgeInsets.all(14),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 250,
        childAspectRatio: 0.92,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: poses.length,
      itemBuilder: (context, index) {
        final pose = poses[index];
        return GamePanel(
          padding: const EdgeInsets.all(6),
          color: AppTheme.bgCard.withValues(alpha: 0.85),
          child: Column(
            children: <Widget>[
              Expanded(
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _PreviewPainter(
                    skin: _skin,
                    archetype: _selected,
                    pose: pose,
                    timeSec: _timeSec,
                  ),
                ),
              ),
              Text(
                pose.name.toUpperCase(),
                style: AppTheme.displayTitle(
                  size: 13,
                  color: AppTheme.sunnyYellow,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildExpressionsGrid() {
    final combos = <(EyeShape, MouthShape, String)>[
      (EyeShape.normal, MouthShape.smile, 'NORMAL / SMILE'),
      (EyeShape.blink, MouthShape.smile, 'BLINK / SMILE'),
      (EyeShape.angry, MouthShape.grit, 'ANGRY / GRIT'),
      (EyeShape.squint, MouthShape.ouch, 'SQUINT / OUCH'),
      (EyeShape.wide, MouthShape.shout, 'WIDE / SHOUT'),
      (EyeShape.x, MouthShape.ouch, 'X EYES / KO'),
      (EyeShape.happy, MouthShape.smile, 'HAPPY / WIN'),
      (EyeShape.angry, MouthShape.smirk, 'ANGRY / SMIRK'),
    ];
    return GridView.builder(
      padding: const EdgeInsets.all(14),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 260,
        childAspectRatio: 0.95,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: combos.length,
      itemBuilder: (context, i) {
        final c = combos[i];
        return GamePanel(
          padding: const EdgeInsets.all(6),
          color: AppTheme.bgCard.withValues(alpha: 0.85),
          child: Column(
            children: <Widget>[
              Expanded(
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _PreviewPainter(
                    skin: _skin,
                    archetype: _selected,
                    pose: VisualPose.idle,
                    timeSec: _timeSec,
                    eye: c.$1,
                    mouth: c.$2,
                  ),
                ),
              ),
              Text(
                c.$3,
                style: AppTheme.displayTitle(size: 12, color: AppTheme.cyan),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter(this.cache);
  final ArenaBackdropCache cache;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.drawPicture(cache.getStaticBackdrop(size));
  }

  @override
  bool shouldRepaint(covariant _BackdropPainter oldDelegate) => false;
}

class _PreviewPainter extends CustomPainter {
  const _PreviewPainter({
    required this.skin,
    required this.archetype,
    required this.pose,
    required this.timeSec,
    this.eye,
    this.mouth,
  });

  final FighterSkin skin;
  final FighterArchetype archetype;
  final VisualPose pose;
  final double timeSec;
  final EyeShape? eye;
  final MouthShape? mouth;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    skin.paintFighter(
      FighterDrawContext(
        canvas: canvas,
        feetCenter: Offset(size.width * 0.48, size.height * 0.88),
        scale: size.height * 0.68,
        facing: archetype == FighterArchetype.blaze ? 1.0 : -1.0,
        archetype: archetype,
        pose: pose,
        timeSec: timeSec,
        chargeLevel: 0.8,
        eyeOverride: eye,
        mouthOverride: mouth,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant _PreviewPainter oldDelegate) => true;
}
