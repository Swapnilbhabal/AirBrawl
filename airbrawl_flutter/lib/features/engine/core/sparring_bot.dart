import 'package:airbrawl/features/engine/core/engine_models.dart';
import 'package:airbrawl/features/engine/core/seeded_rng.dart';

enum _BotIntent { approach, probe, attack, guard }

/// Deterministic finite-state-machine Sparring Bot (pure Dart).
class SparringBot {
  SparringBot({
    required this.difficulty,
    required int seed,
  }) : _rng = SeededRng(seed);

  final BotDifficulty difficulty;
  final SeededRng _rng;

  _BotIntent _intent = _BotIntent.approach;
  int _decisionCooldown = 24;
  int _guardHoldRemaining = 0;
  bool _guardActive = false;
  int _chargeTick = 0;

  List<FighterAction> decide(MatchState state, FighterSide side) {
    final actions = <FighterAction>[];
    if (state.phase != MatchPhase.fighting) {
      if (_guardActive) {
        _guardActive = false;
        actions.add(FighterAction.guardOff());
      }
      return actions;
    }

    final self = state.fighter(side);
    final opponent = state.fighter(side.opposite);

    // Handle active ROAR BLAST charge window deterministically.
    if (self.pose == FighterPose.charging) {
      _chargeTick++;
      final targetLevel = switch (difficulty) {
        BotDifficulty.easy => 0.35,
        BotDifficulty.medium => 0.62,
        BotDifficulty.hard => 0.88,
      };
      actions.add(FighterAction.superCharge(targetLevel));
      if (_chargeTick >= 90) {
        _chargeTick = 0;
        actions.add(FighterAction.superRelease(targetLevel));
      }
      return actions;
    }

    // Trigger ROAR BLAST when full if difficulty allows.
    if (self.isSuperReady && _decisionCooldown <= 0) {
      final chance = switch (difficulty) {
        BotDifficulty.easy => 0.15,
        BotDifficulty.medium => 0.4,
        BotDifficulty.hard => 0.75,
      };
      if (_rng.nextDouble() < chance) {
        if (_guardActive) {
          _guardActive = false;
          actions.add(FighterAction.guardOff());
        }
        _chargeTick = 0;
        actions.add(FighterAction.superStart());
        _decisionCooldown = 40;
        return actions;
      }
    }

    if (_guardHoldRemaining > 0) {
      _guardHoldRemaining--;
      if (_guardHoldRemaining == 0 && _guardActive) {
        _guardActive = false;
        actions.add(FighterAction.guardOff());
      }
      return actions;
    }

    if (_decisionCooldown > 0) {
      _decisionCooldown--;
      return actions;
    }

    // React defensively if the opponent is winding up.
    if (opponent.pose == FighterPose.windup) {
      final blockChance = switch (difficulty) {
        BotDifficulty.easy => 0.15,
        BotDifficulty.medium => 0.42,
        BotDifficulty.hard => 0.68,
      };
      if (_rng.nextDouble() < blockChance) {
        _intent = _BotIntent.guard;
        _guardActive = true;
        _guardHoldRemaining = switch (difficulty) {
          BotDifficulty.easy => 22,
          BotDifficulty.medium => 30,
          BotDifficulty.hard => 36,
        };
        actions.add(FighterAction.guardOn());
        _decisionCooldown = _baseCooldown();
        return actions;
      }
    }

    // Choose FSM transition
    final roll = _rng.nextDouble();
    if (self.stamina < 18) {
      _intent = _BotIntent.guard;
    } else if (roll < 0.25) {
      _intent = _BotIntent.probe;
    } else if (roll < 0.72) {
      _intent = _BotIntent.attack;
    } else if (roll < 0.88) {
      _intent = _BotIntent.guard;
    } else {
      _intent = _BotIntent.approach;
    }

    switch (_intent) {
      case _BotIntent.approach:
        _decisionCooldown = _baseCooldown() ~/ 2;
      case _BotIntent.probe:
        if (_guardActive) {
          _guardActive = false;
          actions.add(FighterAction.guardOff());
        }
        actions.add(FighterAction.punch(PunchKind.straight, PunchTier.light));
        _decisionCooldown = _baseCooldown();
      case _BotIntent.attack:
        if (_guardActive) {
          _guardActive = false;
          actions.add(FighterAction.guardOff());
        }
        // Punish opponent guard more often with uppercuts on harder tiers.
        final kind = opponent.isGuarding && _rng.nextDouble() < 0.55
            ? PunchKind.uppercut
            : _pickPunchKind();
        final tier = _pickPunchTier();
        actions.add(FighterAction.punch(kind, tier));
        _decisionCooldown = _baseCooldown();
      case _BotIntent.guard:
        if (!_guardActive) {
          _guardActive = true;
          actions.add(FighterAction.guardOn());
        }
        _guardHoldRemaining = 24 + _rng.nextInt(24);
        _decisionCooldown = _baseCooldown();
    }

    return actions;
  }

  PunchKind _pickPunchKind() {
    final r = _rng.nextInt(100);
    if (r < 48) return PunchKind.straight;
    if (r < 80) return PunchKind.hook;
    return PunchKind.uppercut;
  }

  PunchTier _pickPunchTier() {
    final r = _rng.nextInt(100);
    return switch (difficulty) {
      BotDifficulty.easy => r < 65 ? PunchTier.light : PunchTier.medium,
      BotDifficulty.medium =>
        r < 30
            ? PunchTier.light
            : (r < 80 ? PunchTier.medium : PunchTier.heavy),
      BotDifficulty.hard =>
        r < 15
            ? PunchTier.light
            : (r < 55 ? PunchTier.medium : PunchTier.heavy),
    };
  }

  int _baseCooldown() {
    final variance = _rng.nextInt(18);
    return switch (difficulty) {
      BotDifficulty.easy => 52 + variance,
      BotDifficulty.medium => 30 + variance,
      BotDifficulty.hard => 18 + (variance ~/ 2),
    };
  }
}
