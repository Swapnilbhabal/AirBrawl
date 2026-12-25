import 'package:airbrawl/core/config/combat_config.dart';
import 'package:airbrawl/core/config/roar_blast_config.dart';
import 'package:airbrawl/features/sensors/sensor_models.dart';

export 'package:airbrawl/features/sensors/sensor_models.dart'
    show PunchKind, PunchTier;

/// Which side of the ring a fighter occupies.
enum FighterSide {
  left,
  right;

  FighterSide get opposite =>
      this == FighterSide.left ? FighterSide.right : FighterSide.left;
}

/// Visual/simulation pose state for a fighter.
enum FighterPose {
  idle,
  windup,
  punchActive,
  recovery,
  guard,
  hurt,
  fizzle,
  charging,
  blasting,
  ko,
}

/// High-level phase of a match.
enum MatchPhase { intro, fighting, roundOver, matchOver }

/// Tier of a ROAR BLAST beam super move.
enum RoarTier { weak, strong, mega }

/// Difficulty level for the built-in Sparring Bot.
enum BotDifficulty { easy, medium, hard }

/// Discrete action types recorded in [InputRecord] logs.
enum ActionType {
  punch,
  guardOn,
  guardOff,
  superStart,
  superCharge,
  superRelease,
}

/// Single fighter input action. Pure Dart and JSON-serializable for rival replays.
class FighterAction {
  const FighterAction._({
    required this.type,
    this.punchKind,
    this.punchTier,
    this.level,
  });

  factory FighterAction.punch(PunchKind kind, PunchTier tier) =>
      FighterAction._(
        type: ActionType.punch,
        punchKind: kind,
        punchTier: tier,
      );

  factory FighterAction.guardOn() =>
      const FighterAction._(type: ActionType.guardOn);

  factory FighterAction.guardOff() =>
      const FighterAction._(type: ActionType.guardOff);

  factory FighterAction.superStart() =>
      const FighterAction._(type: ActionType.superStart);

  factory FighterAction.superCharge(double level) => FighterAction._(
    type: ActionType.superCharge,
    level: level.isFinite ? level.clamp(0.0, 1.0) : 0.0,
  );

  factory FighterAction.superRelease(double power) => FighterAction._(
    type: ActionType.superRelease,
    level: power.isFinite ? power.clamp(0.0, 1.0) : 0.0,
  );

  final ActionType type;
  final PunchKind? punchKind;
  final PunchTier? punchTier;
  final double? level;

  Map<String, Object?> toJson() => <String, Object?>{
    'type': type.name,
    if (punchKind != null) 'k': punchKind!.name,
    if (punchTier != null) 't': punchTier!.name,
    if (level != null) 'l': double.parse(level!.toStringAsFixed(4)),
  };

  static FighterAction? fromJson(Map<Object?, Object?> json) {
    final typeName = json['type'];
    ActionType? type;
    for (final candidate in ActionType.values) {
      if (candidate.name == typeName) {
        type = candidate;
        break;
      }
    }
    if (type == null) return null;

    switch (type) {
      case ActionType.punch:
        PunchKind kind = PunchKind.straight;
        for (final k in PunchKind.values) {
          if (k.name == json['k']) kind = k;
        }
        PunchTier tier = PunchTier.medium;
        for (final t in PunchTier.values) {
          if (t.name == json['t']) tier = t;
        }
        return FighterAction.punch(kind, tier);
      case ActionType.guardOn:
        return FighterAction.guardOn();
      case ActionType.guardOff:
        return FighterAction.guardOff();
      case ActionType.superStart:
        return FighterAction.superStart();
      case ActionType.superCharge:
        final l = json['l'];
        return FighterAction.superCharge(l is num ? l.toDouble() : 0.0);
      case ActionType.superRelease:
        final l = json['l'];
        return FighterAction.superRelease(l is num ? l.toDouble() : 0.0);
    }
  }
}

/// Recorded input stamped at an integer simulation tick (for deterministic replay
/// and Rival Replay opponents).
class InputRecord {
  const InputRecord({
    required this.tick,
    required this.side,
    required this.action,
  });

  final int tick;
  final FighterSide side;
  final FighterAction action;

  Map<String, Object?> toJson() => <String, Object?>{
    'tick': tick,
    'side': side.name,
    'action': action.toJson(),
  };

  static InputRecord? fromJson(Map<Object?, Object?> json) {
    final tick = json['tick'];
    final sideName = json['side'];
    final rawAction = json['action'];
    if (tick is! int || rawAction is! Map<Object?, Object?>) return null;
    final side = sideName == 'right' ? FighterSide.right : FighterSide.left;
    final action = FighterAction.fromJson(rawAction);
    if (action == null) return null;
    return InputRecord(tick: tick, side: side, action: action);
  }
}

/// Discrete combat events emitted during a tick (drives haptics & VFX).
enum FightEventType {
  hit,
  blocked,
  counterHit,
  fizzle,
  superStart,
  superRelease,
  superImpact,
  roundEnd,
  matchEnd,
}

class FightEvent {
  const FightEvent({
    required this.type,
    required this.side,
    this.amount = 0.0,
    this.punchKind,
    this.punchTier,
    this.roarTier,
    this.contactX,
    this.contactY,
  });

  final FightEventType type;

  /// For attacks/hits: the attacker side (or winner for roundEnd/matchEnd).
  final FighterSide side;
  final double amount;
  final PunchKind? punchKind;
  final PunchTier? punchTier;
  final RoarTier? roarTier;

  /// Exact normalized contact point in fighter-height (`H`) world coordinates
  /// (`x = 0` ring center, `y = 0` floor baseline, `+y` up).
  final double? contactX;
  final double? contactY;
}

/// Floating damage number rendered over a fighter.
class FloatingDamage {
  FloatingDamage({
    required this.side,
    required this.amount,
    required this.isCounter,
    required this.isBlocked,
    required this.isSuper,
    this.ageTicks = 0,
  });

  final FighterSide side;
  final double amount;
  final bool isCounter;
  final bool isBlocked;
  final bool isSuper;
  int ageTicks;

  static const int lifetimeTicks = 48;
}

/// Full mutable state of a single fighter inside [FightEngine].
class FighterState {
  FighterState({
    required this.side,
    required this.name,
    this.health = CombatConfig.maxHealth,
    this.trailHealth = CombatConfig.maxHealth,
    this.stamina = CombatConfig.maxStamina,
    this.superMeter = 0.0,
  }) : posX = side == FighterSide.left
           ? -CombatConfig.restHalfGap
           : CombatConfig.restHalfGap;

  final FighterSide side;
  final String name;

  double health;
  double trailHealth;
  double stamina;
  double superMeter;

  bool guardWanted = false;
  FighterPose pose = FighterPose.idle;
  int poseTicks = 0;

  /// Total duration assigned when entering the current [pose] so animation
  /// progress always advances FORWARD from `0.0` to `1.0`.
  int poseDurationTicks = 1;

  PunchKind? activePunch;
  PunchTier? activeTier;
  bool punchHasHit = false;

  // ROAR BLAST state
  int chargeTicksRemaining = 0;
  double chargePeak = 0.0;
  double chargeSum = 0.0;
  int chargeSamples = 0;
  double currentChargeLevel = 0.0;
  int beamTicksRemaining = 0;
  double beamPower = 0.0;
  bool beamHasHit = false;

  // Combo & world-space position (in fighter-height H units around center 0)
  int comboCount = 0;
  int comboTimerTicks = 0;
  double posX;
  double lungeOffset = 0.0;

  // Match stats
  double damageDealt = 0.0;
  double damageTaken = 0.0;
  double maxChargeLevel = 0.0;
  int superMovesLanded = 0;
  int roundsWon = 0;

  bool get isGuarding => pose == FighterPose.guard;
  bool get canAct => pose == FighterPose.idle || pose == FighterPose.guard;
  bool get isSuperReady => superMeter >= CombatConfig.maxSuperMeter && canAct;

  double get chargeAverage =>
      chargeSamples == 0 ? 0.0 : (chargeSum / chargeSamples).clamp(0.0, 1.0);

  void resetForNewRound() {
    health = CombatConfig.maxHealth;
    trailHealth = CombatConfig.maxHealth;
    stamina = CombatConfig.maxStamina;
    pose = FighterPose.idle;
    poseTicks = 0;
    activePunch = null;
    activeTier = null;
    punchHasHit = false;
    chargeTicksRemaining = 0;
    chargePeak = 0.0;
    chargeSum = 0.0;
    chargeSamples = 0;
    currentChargeLevel = 0.0;
    beamTicksRemaining = 0;
    beamPower = 0.0;
    beamHasHit = false;
    comboCount = 0;
    comboTimerTicks = 0;
    poseDurationTicks = 1;
    posX = side == FighterSide.left
        ? -CombatConfig.restHalfGap
        : CombatConfig.restHalfGap;
    lungeOffset = 0.0;
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'side': side.name,
    'name': name,
    'hp': _r(health),
    'st': _r(stamina),
    'sp': _r(superMeter),
    'pose': pose.name,
    'pt': poseTicks,
    'gw': guardWanted,
    'dd': _r(damageDealt),
    'dt': _r(damageTaken),
    'mc': _r(maxChargeLevel),
    'sm': superMovesLanded,
    'rw': roundsWon,
  };
}

/// Full serializable fight snapshot owned by [FightEngine].
class MatchState {
  MatchState({
    required this.seed,
    required this.roundsToWin,
    required this.roundDurationTicks,
    required this.left,
    required this.right,
  }) : roundTicksRemaining = roundDurationTicks;

  final int seed;
  final int roundsToWin;
  final int roundDurationTicks;

  int tick = 0;
  MatchPhase phase = MatchPhase.intro;
  int phaseTimerTicks = CombatConfig.introTicks;
  int roundNumber = 1;
  int roundTicksRemaining;

  int hitStopTicks = 0;
  int slowMoTicks = 0;
  double screenShake = 0.0;
  double whiteFlash = 0.0;

  FighterSide? winnerSide;
  FighterSide? lastRoundWinner;
  String? bannerText;

  final FighterState left;
  final FighterState right;

  final List<FightEvent> lastTickEvents = <FightEvent>[];
  final List<FloatingDamage> floatingDamages = <FloatingDamage>[];

  FighterState fighter(FighterSide side) =>
      side == FighterSide.left ? left : right;

  double get roundSecondsRemaining =>
      roundTicksRemaining / CombatConfig.tickRateHz;

  /// Deterministic string snapshot used in unit tests to verify identical runs.
  String canonicalFingerprint() {
    return '$tick|${phase.name}|$roundNumber|$roundTicksRemaining|'
        '${winnerSide?.name}|'
        'L:${_r(left.health)}:${_r(left.stamina)}:${_r(left.superMeter)}:${left.pose.name}:${left.roundsWon}:${_r(left.damageDealt)}:${left.superMovesLanded}|'
        'R:${_r(right.health)}:${_r(right.stamina)}:${_r(right.superMeter)}:${right.pose.name}:${right.roundsWon}:${_r(right.damageDealt)}:${right.superMovesLanded}';
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'seed': seed,
    'tick': tick,
    'phase': phase.name,
    'round': roundNumber,
    'rem': roundTicksRemaining,
    'winner': winnerSide?.name,
    'left': left.toJson(),
    'right': right.toJson(),
  };
}

/// Summary returned when a match completes (passed to Results screen).
class MatchSummary {
  const MatchSummary({
    required this.leftName,
    required this.rightName,
    required this.winnerSide,
    required this.damageDealt,
    required this.damageTaken,
    required this.maxChargeLevel,
    required this.superMovesLanded,
    required this.roundsWon,
    required this.roundsLost,
    required this.durationSeconds,
    required this.durationTicks,
    required this.inputRecords,
    required this.isQuickMatch,
    required this.opponentLabel,
  });

  final String leftName;
  final String rightName;
  final FighterSide winnerSide;
  final double damageDealt;
  final double damageTaken;
  final double maxChargeLevel;
  final int superMovesLanded;
  final int roundsWon;
  final int roundsLost;
  final int durationSeconds;
  final int durationTicks;
  final List<InputRecord> inputRecords;
  final bool isQuickMatch;
  final String opponentLabel;

  bool get leftWon => winnerSide == FighterSide.left;
}

/// Pure helpers for Roar Blast power and tier computation.
RoarTier roarTierForPower(double power) {
  final p = power.isFinite ? power.clamp(0.0, 1.0) : 0.0;
  if (p < RoarBlastConfig.strongThreshold) return RoarTier.weak;
  if (p < RoarBlastConfig.megaThreshold) return RoarTier.strong;
  return RoarTier.mega;
}

double roarDamageForPower(double power) {
  final p = power.isFinite ? power.clamp(0.0, 1.0) : 0.0;
  return RoarBlastConfig.minDamage +
      (RoarBlastConfig.maxDamage - RoarBlastConfig.minDamage) * p;
}

double _r(double value) => double.parse(value.toStringAsFixed(3));
