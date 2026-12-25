import 'dart:async';
import 'dart:ui' as ui;

import 'package:airbrawl/features/engine/render/cartoon_fighter_skin.dart';
import 'package:airbrawl/features/engine/render/fighter_animator.dart';
import 'package:airbrawl/features/engine/render/fighter_manifest.dart';
import 'package:airbrawl/features/engine/render/fighter_skin.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Production sprite-pose & frame-sequence [FighterSkin] powered by
/// [FighterManifest] and [FighterAnimator].
///
/// Asset-readiness contract (eliminates legacy artwork flash):
/// - Uses a shared in-flight `_precacheFuture` so every caller awaits the same
///   preload once (instant on returning Home or switching screens).
/// - Priority-decodes `blaze/idle.png` and `voltage/idle.png` first, then the
///   remaining poses.
/// - Exposes [readyNotifier], [hasRequiredShowcaseSprites], [isPrecacheComplete],
///   and [hasLoadError].
/// - **`allowProceduralFallback` defaults to `false`**: NEVER flashes the old
///   procedural `CartoonFighterSkin` while images are loading or if an asset
///   fails to load.
class SpriteFighterSkin implements FighterSkin {
  SpriteFighterSkin({
    FighterSkin? fallback,
    FighterAnimator? animator,
    this.allowProceduralFallback = false,
  }) : _fallback = fallback ?? CartoonFighterSkin(),
       _animator = animator ?? const FighterAnimator();

  /// Shared app-wide cache so every screen shares one decoded image set.
  static final SpriteFighterSkin shared = SpriteFighterSkin();

  final FighterSkin _fallback;
  final FighterAnimator _animator;
  final bool allowProceduralFallback;

  /// Asset release tag matching `web/index.html` cache invalidation version.
  static const String assetVersion = 'v7-hd-stable-idle-20261225';

  /// Fires whenever fighter readiness or decoded pose availability changes.
  final ValueNotifier<bool> readyNotifier = ValueNotifier<bool>(false);

  /// Fires whenever precache completes (so result/guide views redraw any late poses).
  final ValueNotifier<int> decodeRevision = ValueNotifier<int>(0);

  final Map<String, ui.Image> _images = <String, ui.Image>{};
  final Set<String> _loadingKeys = <String>{};
  Set<String>? _manifestKeys;
  FighterManifest? _manifest;
  Future<void>? _precacheFuture;
  bool _precacheComplete = false;
  bool _hasLoadError = false;
  bool _disposed = false;

  // Reusable Paint objects (zero per-frame allocations)
  final Paint _spritePaint = Paint()..filterQuality = FilterQuality.high;
  final Paint _shadowPenumbraPaint = Paint()
    ..color = const Color(0x44080414)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
  final Paint _shadowCorePaint = Paint()
    ..color = const Color(0x88080414)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
  final Paint _teamRingPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
  final Paint _flashPaint = Paint()
    ..filterQuality = FilterQuality.high
    ..colorFilter = const ColorFilter.mode(Colors.white, BlendMode.srcATop);

  FighterManifest? get manifest => _manifest;
  bool get isReady => _precacheComplete && hasRequiredShowcaseSprites;
  bool get isPrecacheComplete => _precacheComplete;
  bool get hasLoadError => _hasLoadError;
  int get loadedImageCount => _images.length;

  /// True only once BOTH Blaze and Voltage showcase idle sprites (multi-frame
  /// `idle/00.png` or fallback single-pose `idle.png`) are decoded in memory.
  bool get hasRequiredShowcaseSprites {
    final blazeReady =
        _images.containsKey(
          FighterManifest.sequenceFramePath('blaze', 'idle', 0),
        ) ||
        _images.containsKey(FighterManifest.singlePosePath('blaze', 'idle'));
    final voltageReady =
        _images.containsKey(
          FighterManifest.sequenceFramePath('voltage', 'idle', 0),
        ) ||
        _images.containsKey(FighterManifest.singlePosePath('voltage', 'idle'));
    return blazeReady && voltageReady;
  }

  /// True when a multi-frame V6 sequence clip (e.g. `roar_release`) is declared
  /// in the manifest for [archetype] and has its initial frame decoded.
  bool hasSequenceAction(FighterArchetype archetype, String actionName) {
    final charName = archetype.name;
    final meta = _manifest?.actionMetaFor(charName, actionName);
    if (meta == null || !meta.isSequence) return false;
    return _images.containsKey(
      FighterManifest.sequenceFramePath(charName, actionName, 0),
    );
  }

  /// Preloads `manifest.json` and all bundled fighter PNG poses once.
  /// Concurrent calls share one in-flight [Future]. Pass [forceRetry] to retry
  /// after a failed load.
  Future<void> precacheAll({
    void Function(double progress)? onProgress,
    int? targetHeightPx,
    bool forceRetry = false,
  }) {
    if (_disposed) return Future<void>.value();
    if (forceRetry) {
      _precacheFuture = null;
      _precacheComplete = false;
      _hasLoadError = false;
    }
    final existing = _precacheFuture;
    if (existing != null) {
      if (_precacheComplete) onProgress?.call(1.0);
      return existing;
    }
    final future = _runPrecache(
      onProgress: onProgress,
      targetHeightPx: targetHeightPx,
    );
    _precacheFuture = future;
    return future;
  }

  Future<void> _runPrecache({
    void Function(double progress)? onProgress,
    int? targetHeightPx,
  }) async {
    try {
      final assetManifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      _manifestKeys = assetManifest
          .listAssets()
          .where((k) => k.startsWith('assets/fighters/'))
          .toSet();
    } catch (_) {
      _manifestKeys = const <String>{};
      _hasLoadError = true;
    }

    try {
      final raw = await rootBundle.loadString('assets/fighters/manifest.json');
      _manifest = FighterManifest.tryParseJson(raw);
    } catch (_) {
      _manifest = null;
    }

    final discovered = <String>[
      for (final k in _manifestKeys ?? const <String>{})
        if (k.endsWith('.png')) k,
    ];
    if (discovered.isEmpty) {
      _precacheComplete = true;
      _hasLoadError = true;
      if (!_disposed) readyNotifier.value = true;
      onProgress?.call(1.0);
      return;
    }

    // Priority-load idle poses first, then all remaining V7 HD poses (28 total).
    final blazeIdle = FighterManifest.singlePosePath('blaze', 'idle');
    final voltageIdle = FighterManifest.singlePosePath('voltage', 'idle');
    final ordered = <String>[
      if (discovered.contains(blazeIdle)) blazeIdle,
      if (discovered.contains(voltageIdle)) voltageIdle,
      for (final k in discovered)
        if (k != blazeIdle && k != voltageIdle) k,
    ];

    int done = 0;
    for (final key in ordered) {
      if (_disposed) return;
      await _decodeKey(key, targetHeightPx: targetHeightPx);
      done++;
      onProgress?.call(done / ordered.length);
      if (hasRequiredShowcaseSprites && !_disposed && !readyNotifier.value) {
        readyNotifier.value = true;
      }
    }

    _precacheComplete = true;
    _hasLoadError = !hasRequiredShowcaseSprites;
    if (!_disposed) {
      decodeRevision.value++;
      if (!hasRequiredShowcaseSprites || !readyNotifier.value) {
        readyNotifier.value = false;
        readyNotifier.value = true;
      }
    }
  }

  Future<void> _decodeKey(String key, {int? targetHeightPx}) async {
    if (_images.containsKey(key) || _loadingKeys.contains(key)) return;
    final manifest = _manifestKeys;
    if (manifest != null && !manifest.contains(key)) return;
    _loadingKeys.add(key);
    try {
      final data = await rootBundle.load(key);
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(),
        targetHeight: targetHeightPx,
      );
      final frame = await codec.getNextFrame();
      if (_disposed) {
        frame.image.dispose();
        return;
      }
      _images[key] = frame.image;
    } catch (_) {
      // Missing/corrupt asset falls back cleanly to procedural skin.
    } finally {
      _loadingKeys.remove(key);
    }
  }

  ui.Image? _imageFor(
    FighterArchetype archetype,
    ResolvedFighterFrame resolved,
  ) {
    final charName = archetype.name;
    if (resolved.kind == ResolvedClipKind.sequenceFrame) {
      final seqPath = FighterManifest.sequenceFramePath(
        charName,
        resolved.actionName,
        resolved.frameIndex,
      );
      return _images[seqPath];
    }
    if (resolved.kind == ResolvedClipKind.singlePose) {
      final singlePath = FighterManifest.singlePosePath(
        charName,
        resolved.actionName,
      );
      return _images[singlePath];
    }
    return null;
  }

  /// Lazily requests an unloaded pose if precache wasn't started yet.
  void _triggerLazyLoadIfNeeded() {
    if (_precacheFuture == null && !_disposed) {
      unawaited(precacheAll());
    }
  }

  @override
  void paintFighter(FighterDrawContext ctx) {
    _triggerLazyLoadIfNeeded();
    final charName = ctx.archetype.name;
    final resolved = _animator.resolve(
      pose: ctx.pose,
      timeSec: ctx.timeSec,
      poseProgress: ctx.poseProgress,
      isActiveStrike: ctx.isActiveStrike,
      character: charName,
      manifest: _manifest,
      hasSequenceFrame: (action, idx) => _images.containsKey(
        FighterManifest.sequenceFramePath(charName, action, idx),
      ),
      hasSinglePose: (poseName) => _images.containsKey(
        FighterManifest.singlePosePath(charName, poseName),
      ),
    );

    ui.Image? image = _imageFor(ctx.archetype, resolved);
    bool isSequenceRender = resolved.kind == ResolvedClipKind.sequenceFrame;
    String anchorPoseName = resolved.actionName;
    if (image == null) {
      // Clearly documented fallback strictly to the new HD `idle.png` with its
      // OWN anchor (never apply another pose's anchor to idle.png!).
      image = _images[FighterManifest.singlePosePath(charName, 'idle')];
      isSequenceRender = false;
      anchorPoseName = 'idle';
    }
    if (image == null) {
      if (allowProceduralFallback) {
        _fallback.paintFighter(ctx);
      }
      return;
    }

    final m = _manifest;
    final actionMeta = isSequenceRender ? resolved.actionMeta : null;
    final double refW;
    final double refH;
    final double anchorX;
    final double anchorY;
    final double standingH;
    if (isSequenceRender && m != null) {
      refW = actionMeta?.canvasWidth ?? m.canvasWidth;
      refH = actionMeta?.canvasHeight ?? m.canvasHeight;
      anchorX = actionMeta?.anchorX ?? m.anchorX;
      anchorY = actionMeta?.anchorY ?? m.anchorY;
      standingH = actionMeta?.standingHeight ?? m.standingHeight;
    } else if (m != null) {
      final poseAnchor = m.poseAnchorFor(charName, anchorPoseName);
      refW = m.canvasWidth;
      refH = m.canvasHeight;
      anchorX = poseAnchor.x;
      anchorY = poseAnchor.y;
      standingH = m.standingHeight;
    } else {
      refW = image.width.toDouble();
      refH = image.height.toDouble();
      anchorX = refW * 0.5;
      anchorY = refH * 0.96;
      standingH = refH * 0.92;
    }
    final unitScale = ctx.scale / (standingH <= 0 ? 480.0 : standingH);

    final drawW = refW * unitScale;
    final drawH = refH * unitScale;
    final anchorDx = anchorX * unitScale;
    final anchorDy = anchorY * unitScale;

    final src = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final dst = Rect.fromLTWH(-anchorDx, -anchorDy, drawW, drawH);

    final isBlaze = ctx.archetype == FighterArchetype.blaze;
    final teamGlowColor = isBlaze
        ? const Color(0x66FF7A1A)
        : const Color(0x66A855F7);

    // 1. Grounded contact shadow sized to character height (never balloons on wide beam clips)
    final shadowCenter = Offset(
      ctx.feetCenter.dx + resolved.offsetX * ctx.facing * 0.4,
      ctx.feetCenter.dy + 2,
    );
    final shadowBaseW = ctx.scale * 0.88;
    final shadowBaseH = ctx.scale * 0.135;
    if (!ctx.reduceEffects) {
      ctx.canvas.drawOval(
        Rect.fromCenter(
          center: shadowCenter,
          width: shadowBaseW,
          height: shadowBaseH,
        ),
        _shadowPenumbraPaint,
      );
      _teamRingPaint.color = teamGlowColor;
      ctx.canvas.drawOval(
        Rect.fromCenter(
          center: shadowCenter,
          width: shadowBaseW * 0.88,
          height: shadowBaseH * 0.86,
        ),
        _teamRingPaint,
      );
    }
    ctx.canvas.drawOval(
      Rect.fromCenter(
        center: shadowCenter,
        width: shadowBaseW * 0.74,
        height: shadowBaseH * 0.62,
      ),
      _shadowCorePaint,
    );

    // 2. Single crisp main fighter sprite (zero duplicate silhouettes / afterimages)
    ctx.canvas.save();
    ctx.canvas.translate(
      ctx.feetCenter.dx + resolved.offsetX * ctx.facing,
      ctx.feetCenter.dy + resolved.offsetY,
    );
    ctx.canvas.scale(ctx.facing * resolved.scaleX, resolved.scaleY);
    ctx.canvas.rotate(resolved.rotationRad);

    ctx.canvas.drawImageRect(
      image,
      src,
      dst,
      resolved.hitFlash ? _flashPaint : _spritePaint,
    );

    ctx.canvas.restore();
  }

  /// Draws the HD idle/hurt sprite's head cropped neatly into the HUD portrait badge.
  @override
  void paintPortrait({
    required Canvas canvas,
    required Rect rect,
    required FighterArchetype archetype,
    required bool hurt,
  }) {
    _triggerLazyLoadIfNeeded();
    final charName = archetype.name;
    final key = FighterManifest.singlePosePath(
      charName,
      hurt ? 'hurt' : 'idle',
    );
    final image =
        _images[key] ??
        _images[FighterManifest.singlePosePath(charName, 'idle')];
    if (image == null) {
      if (allowProceduralFallback) {
        _fallback.paintPortrait(
          canvas: canvas,
          rect: rect,
          archetype: archetype,
          hurt: hurt,
        );
      } else {
        final isBlaze = archetype == FighterArchetype.blaze;
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(10)),
          Paint()
            ..color = isBlaze
                ? const Color(0xFF422114)
                : const Color(0xFF281748),
        );
      }
      return;
    }

    // Crop upper head/face area centered on the 636x498 HD sprite canvas.
    final iw = image.width.toDouble();
    final ih = image.height.toDouble();
    final crop = Rect.fromLTWH(iw * 0.24, ih * 0.04, iw * 0.52, ih * 0.48);

    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(rect, const Radius.circular(10)));
    final isBlaze = archetype == FighterArchetype.blaze;
    canvas.drawRect(
      rect,
      Paint()
        ..color = isBlaze ? const Color(0xFF422114) : const Color(0xFF281748),
    );
    if (!isBlaze) {
      canvas.translate(rect.center.dx, rect.center.dy);
      canvas.scale(-1.0, 1.0);
      canvas.translate(-rect.center.dx, -rect.center.dy);
    }
    canvas.drawImageRect(image, crop, rect, _spritePaint);
    canvas.restore();
  }

  /// Releases decoded GPU images when tearing down caches.
  void dispose() {
    _disposed = true;
    readyNotifier.dispose();
    decodeRevision.dispose();
    for (final img in _images.values) {
      img.dispose();
    }
    _images.clear();
  }
}
