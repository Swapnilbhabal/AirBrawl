import 'dart:convert';

/// Metadata for a single animation action clip (frame sequence OR single pose).
class FighterActionMeta {
  const FighterActionMeta({
    required this.frames,
    required this.fps,
    required this.loop,
    this.impactFrame,
    this.holdLastFrame = false,
    this.canvasWidth,
    this.canvasHeight,
    this.anchorX,
    this.anchorY,
    this.standingHeight,
  });

  final int frames;
  final double fps;
  final bool loop;

  /// Zero-based frame index inside the clip that aligns with the engine's hit tick.
  final int? impactFrame;
  final bool holdLastFrame;

  /// Optional per-action canvas & anchor overrides (e.g. wide beam clips like
  /// `roar_release` so the fighter stays at identical ground scale & position).
  final double? canvasWidth;
  final double? canvasHeight;
  final double? anchorX;
  final double? anchorY;
  final double? standingHeight;

  bool get isSequence => frames > 1;
}

/// Parsed `assets/fighters/manifest.json` supporting:
/// - Single-pose format (`poses`: `{ "idle": true, ... }`)
/// - Shared frame-sequence format (`actions`: `{ "jab": { ... } }`)
/// - V6 per-character frame-sequence format (`characters`: `{ "blaze": { "actions": { ... } }, ... }`)
///   with optional per-action `canvas` and `anchor` overrides.
///
/// Zero hardcoded canvas size, anchor, standing height, or frame counts.
class FighterManifest {
  const FighterManifest({
    required this.canvasWidth,
    required this.canvasHeight,
    required this.anchorX,
    required this.anchorY,
    required this.standingHeight,
    required this.facing,
    required this.poses,
    required this.actions,
    this.characters = const <String, Map<String, FighterActionMeta>>{},
    this.poseAnchors = const <String, Map<String, ({double x, double y})>>{},
  });

  final double canvasWidth;
  final double canvasHeight;
  final double anchorX;
  final double anchorY;
  final double standingHeight;
  final String facing;
  final Set<String> poses;
  final Map<String, FighterActionMeta> actions;
  final Map<String, Map<String, FighterActionMeta>> characters;

  /// Optional per-character, per-pose planted-foot anchors (`characters.<c>.poses.<p>.anchor`).
  final Map<String, Map<String, ({double x, double y})>> poseAnchors;

  FighterActionMeta? actionMeta(String actionName) => actions[actionName];

  /// Returns per-character action metadata if defined, falling back to shared
  /// top-level [actions].
  FighterActionMeta? actionMetaFor(String character, String actionName) =>
      characters[character]?[actionName] ?? actions[actionName];

  /// Returns the exact `(x, y)` feet anchor for [character]/[poseName], falling
  /// back cleanly to the manifest default `(anchorX, anchorY)`.
  ({double x, double y}) poseAnchorFor(String character, String poseName) =>
      poseAnchors[character]?[poseName] ?? (x: anchorX, y: anchorY);

  bool hasPose(String poseName) => poses.contains(poseName);

  static Map<String, FighterActionMeta> _parseActionsMap(Object? rawActions) {
    final actions = <String, FighterActionMeta>{};
    if (rawActions is! Map<String, dynamic>) return actions;

    for (final entry in rawActions.entries) {
      final v = entry.value;
      if (v is! Map<String, dynamic>) continue;
      final frames = (v['frames'] as num?)?.toInt() ?? 1;
      final fps = (v['fps'] as num?)?.toDouble() ?? 24.0;
      final loop = v['loop'] == true;
      final impactFrame = (v['impactFrame'] as num?)?.toInt();
      final holdLast = v['holdLastFrame'] == true;

      double? actionCw;
      double? actionCh;
      final actionCanvas = v['canvas'];
      if (actionCanvas is List<dynamic> && actionCanvas.length >= 2) {
        final w = (actionCanvas[0] as num).toDouble();
        final h = (actionCanvas[1] as num).toDouble();
        if (w > 0 && h > 0) {
          actionCw = w;
          actionCh = h;
        }
      }

      double? actionAx;
      double? actionAy;
      final actionAnchor = v['anchor'];
      if (actionAnchor is List<dynamic> && actionAnchor.length >= 2) {
        actionAx = (actionAnchor[0] as num).toDouble();
        actionAy = (actionAnchor[1] as num).toDouble();
      }

      final rawStanding = v['standingHeight'] as num?;
      final actionStanding = (rawStanding != null && rawStanding > 0)
          ? rawStanding.toDouble()
          : null;

      actions[entry.key] = FighterActionMeta(
        frames: frames < 1 ? 1 : frames,
        fps: fps <= 0 ? 24.0 : fps,
        loop: loop,
        impactFrame: impactFrame,
        holdLastFrame: holdLast,
        canvasWidth: actionCw,
        canvasHeight: actionCh,
        anchorX: actionAx,
        anchorY: actionAy,
        standingHeight: actionStanding,
      );
    }
    return actions;
  }

  static FighterManifest? tryParseJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;

      final canvasList = decoded['canvas'] as List<dynamic>?;
      final anchorList = decoded['anchor'] as List<dynamic>?;
      if (canvasList == null || canvasList.length < 2) return null;
      final cw = (canvasList[0] as num).toDouble();
      final ch = (canvasList[1] as num).toDouble();
      if (cw <= 0 || ch <= 0) return null;

      final ax = (anchorList != null && anchorList.length >= 2)
          ? (anchorList[0] as num).toDouble()
          : cw * 0.5;
      final ay = (anchorList != null && anchorList.length >= 2)
          ? (anchorList[1] as num).toDouble()
          : ch;

      final rawStanding = decoded['standingHeight'] as num?;
      final standingHeight = (rawStanding != null && rawStanding > 0)
          ? rawStanding.toDouble()
          : (ay > 0 ? ay : ch);

      final facing = (decoded['facing'] as String?) ?? 'right';

      final poses = <String>{};
      final rawPoses = decoded['poses'];
      if (rawPoses is Map<String, dynamic>) {
        for (final entry in rawPoses.entries) {
          if (entry.value == true) {
            poses.add(entry.key);
          }
        }
      }

      final actions = _parseActionsMap(decoded['actions']);

      final characters = <String, Map<String, FighterActionMeta>>{};
      final poseAnchors = <String, Map<String, ({double x, double y})>>{};
      final rawChars = decoded['characters'];
      if (rawChars is Map<String, dynamic>) {
        for (final entry in rawChars.entries) {
          final charMap = entry.value;
          if (charMap is Map<String, dynamic>) {
            final parsedActions = _parseActionsMap(charMap['actions']);
            if (parsedActions.isNotEmpty) {
              characters[entry.key] = parsedActions;
            }
            final rawCharPoses = charMap['poses'];
            if (rawCharPoses is Map<String, dynamic>) {
              final anchorsForChar = <String, ({double x, double y})>{};
              for (final pEntry in rawCharPoses.entries) {
                final pv = pEntry.value;
                if (pv is Map<String, dynamic>) {
                  final anc = pv['anchor'];
                  if (anc is List<dynamic> && anc.length >= 2) {
                    anchorsForChar[pEntry.key] = (
                      x: (anc[0] as num).toDouble(),
                      y: (anc[1] as num).toDouble(),
                    );
                  }
                }
              }
              if (anchorsForChar.isNotEmpty) {
                poseAnchors[entry.key] = anchorsForChar;
              }
            }
          }
        }
      }

      return FighterManifest(
        canvasWidth: cw,
        canvasHeight: ch,
        anchorX: ax,
        anchorY: ay,
        standingHeight: standingHeight,
        facing: facing,
        poses: poses,
        actions: actions,
        characters: characters,
        poseAnchors: poseAnchors,
      );
    } catch (_) {
      return null;
    }
  }

  /// Asset path for a single-pose sprite.
  static String singlePosePath(String character, String poseName) =>
      'assets/fighters/$character/$poseName.png';

  /// Asset path for a zero-padded frame in a sequence (`00.png`, `01.png`, ...).
  static String sequenceFramePath(
    String character,
    String actionName,
    int frameIndex,
  ) {
    final padded = frameIndex.clamp(0, 999).toString().padLeft(2, '0');
    return 'assets/fighters/$character/$actionName/$padded.png';
  }
}
