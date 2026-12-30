import 'dart:math' as math;

import 'package:airbrawl/core/config/combat_config.dart';
import 'package:airbrawl/core/config/demo_config.dart';
import 'package:airbrawl/core/config/roar_blast_config.dart';
import 'package:airbrawl/features/engine/core/combat_layout.dart';
import 'package:airbrawl/features/engine/core/engine_models.dart';
import 'package:airbrawl/features/engine/core/input_source.dart';

/// Deterministic, pure Dart 60 Hz boxing simulation engine.
///
/// Zero Flutter imports, zero `dart:io` imports, integer tick counters, and
/// complete [InputRecord] logging for deterministic replay & Rival Replays.
class FightEngine {
  FightEngine({
    required InputSource leftInput,
    required InputSource rightInput,
    String leftName = 'HERO',
    String rightName = 'BOT',
    this.opponentLabel = 'Sparring Bot',
    this.seed = CombatConfig.defaultSeed,
    this.quickMatch = DemoConfig.quickMatch,
  }) : _leftInput = // ignore: prefer_initializing_formals
           leftInput,
       // ignore: prefer_initializing_formals
       _rightInput = rightInput,
       state = MatchState(
         seed: seed,
         roundsToWin: quickMatch
             ? DemoConfig.quickMatchRoundsToWin
             : CombatConfig.roundsToWin,
         roundDurationTicks:
             (quickMatch
                 ? DemoConfig.quickMatchDurationSeconds
                 : CombatConfig.roundDurationSeconds) *
             CombatConfig.tickRateHz,
         left: FighterState(side: FighterSide.left, name: leftName),
         right: FighterState(side: FighterSide.right, name: rightName),
       );

  final InputSource _leftInput;
  final InputSource _rightInput;
  final String opponentLabel;
  final int seed;
  final bool quickMatch;

  final MatchState state;
  final List<InputRecord> inputLog = <InputRecord>[];

  int _slowMoDivider = 0;

  bool get isMatchOver => state.phase == MatchPhase.matchOver;

  /// Advances the fight simulation by exactly ONE fixed 60 Hz tick.
  void step({
    double leftCrowdRoar = 0.0,
    double rightCrowdRoar = 0.0,
    double leftMicRoar = 0.0,
    double rightMicRoar = 0.0,
  }) {
    state.lastTickEvents.clear();
    state.tick++;

    // Decay screen shake & white flash even during hit-stop
    state.screenShake = math.max(
      0.0,
      state.screenShake -
          CombatConfig.screenShakeDecayPerSecond * CombatConfig.fixedDtSeconds,
    );
    state.whiteFlash = math.max(
      0.0,
      state.whiteFlash -
          CombatConfig.whiteFlashDecayPerSecond * CombatConfig.fixedDtSeconds,
    );

    // Decay delayed red health trails & floating damages
    _decayVisuals(state.left);
    _decayVisuals(state.right);
    for (int i = state.floatingDamages.length - 1; i >= 0; i--) {
      final dmg = state.floatingDamages[i];
      dmg.ageTicks++;
      if (dmg.ageTicks >= FloatingDamage.lifetimeTicks) {
        state.floatingDamages.removeAt(i);
      }
    }

    // KO slow-motion updates every 3rd tick
    if (state.slowMoTicks > 0) {
      state.slowMoTicks--;
      _slowMoDivider++;
      if (_slowMoDivider < 3) return;
      _slowMoDivider = 0;
    }

    // Hit-stop freezes fighter pose timers briefly on impact
    if (state.hitStopTicks > 0) {
      state.hitStopTicks--;
      return;
    }

    switch (state.phase) {
      case MatchPhase.intro:
        state.bannerText = state.phaseTimerTicks > 25
            ? 'ROUND ${state.roundNumber}'
            : 'FIGHT!';
        state.phaseTimerTicks--;
        if (state.phaseTimerTicks <= 0) {
          state.phase = MatchPhase.fighting;
          state.bannerText = null;
        }
        return;

      case MatchPhase.roundOver:
        state.phaseTimerTicks--;
        if (state.phaseTimerTicks <= 0) {
          if (state.left.roundsWon >= state.roundsToWin ||
              state.right.roundsWon >= state.roundsToWin) {
            state.phase = MatchPhase.matchOver;
            state.winnerSide = state.left.roundsWon >= state.roundsToWin
                ? FighterSide.left
                : FighterSide.right;
            state.bannerText = state.winnerSide == FighterSide.left
                ? 'VICTORY!'
                : 'DEFEAT';
            state.lastTickEvents.add(
              FightEvent(
                type: FightEventType.matchEnd,
                side: state.winnerSide!,
              ),
            );
          } else {
            state.roundNumber++;
            state.left.resetForNewRound();
            state.right.resetForNewRound();
            state.roundTicksRemaining = state.roundDurationTicks;
            state.phase = MatchPhase.intro;
            state.phaseTimerTicks = CombatConfig.introTicks;
          }
        }
        return;

      case MatchPhase.matchOver:
        return;

      case MatchPhase.fighting:
        break;
    }

    // Poll & record inputs deterministically
    final leftActions = _leftInput.pollActions(state, FighterSide.left);
    final rightActions = _rightInput.pollActions(state, FighterSide.right);
    for (final a in leftActions) {
      inputLog.add(
        InputRecord(tick: state.tick, side: FighterSide.left, action: a),
      );
      _applyAction(state.left, a);
    }
    for (final a in rightActions) {
      inputLog.add(
        InputRecord(tick: state.tick, side: FighterSide.right, action: a),
      );
      _applyAction(state.right, a);
    }

    // Passive crowd roar meter boost (0 in Solo mode)
    if (leftCrowdRoar > 0) {
      state.left.superMeter =
          (state.left.superMeter +
                  leftCrowdRoar.clamp(0.0, 1.0) *
                      RoarBlastConfig.roarMeterGainPerSecond *
                      CombatConfig.fixedDtSeconds)
              .clamp(0.0, CombatConfig.maxSuperMeter);
    }
    if (rightCrowdRoar > 0) {
      state.right.superMeter =
          (state.right.superMeter +
                  rightCrowdRoar.clamp(0.0, 1.0) *
                      RoarBlastConfig.roarMeterGainPerSecond *
                      CombatConfig.fixedDtSeconds)
              .clamp(0.0, CombatConfig.maxSuperMeter);
    }

    // Active player microphone voice/blow progressive ROAR charging (Motion mode)
    if (leftMicRoar > 0 &&
        state.left.pose != FighterPose.charging &&
        state.left.pose != FighterPose.blasting &&
        state.left.pose != FighterPose.ko) {
      state.left.superMeter =
          (state.left.superMeter +
                  leftMicRoar.clamp(0.0, 1.0) *
                      RoarBlastConfig.micMeterGainPerSecond *
                      CombatConfig.fixedDtSeconds)
              .clamp(0.0, CombatConfig.maxSuperMeter);
    }
    if (rightMicRoar > 0 &&
        state.right.pose != FighterPose.charging &&
        state.right.pose != FighterPose.blasting &&
        state.right.pose != FighterPose.ko) {
      state.right.superMeter =
          (state.right.superMeter +
                  rightMicRoar.clamp(0.0, 1.0) *
                      RoarBlastConfig.micMeterGainPerSecond *
                      CombatConfig.fixedDtSeconds)
              .clamp(0.0, CombatConfig.maxSuperMeter);
    }

    // Advance fighter timers, controlled attack range & resolve active hits
    _advanceFighter(state.left, state.right, leftCrowdRoar);
    _advanceFighter(state.right, state.left, rightCrowdRoar);
    _enforceSeparationAndBounds();

    // Check KO
    if (state.left.health <= 0 || state.right.health <= 0) {
      final winner = state.left.health <= 0 && state.right.health <= 0
          ? FighterSide.left
          : (state.right.health <= 0 ? FighterSide.left : FighterSide.right);
      _endRound(winner, isKo: true);
      return;
    }

    // Decrement round timer
    state.roundTicksRemaining--;
    if (state.roundTicksRemaining <= 0) {
      final winner = state.left.health >= state.right.health
          ? FighterSide.left
          : FighterSide.right;
      _endRound(winner, isKo: false);
    }
  }

  /// Runs the simulation forward until match over or [maxTicks] elapsed.
  void runTicks(int maxTicks) {
    for (int i = 0; i < maxTicks; i++) {
      step();
      if (isMatchOver) break;
    }
  }

  MatchSummary buildSummary() {
    final winner =
        state.winnerSide ??
        (state.left.health >= state.right.health
            ? FighterSide.left
            : FighterSide.right);
    return MatchSummary(
      leftName: state.left.name,
      rightName: state.right.name,
      winnerSide: winner,
      damageDealt: state.left.damageDealt,
      damageTaken: state.left.damageTaken,
      maxChargeLevel: state.left.maxChargeLevel,
      superMovesLanded: state.left.superMovesLanded,
      roundsWon: state.left.roundsWon,
      roundsLost: state.right.roundsWon,
      durationSeconds: (state.tick / CombatConfig.tickRateHz).ceil(),
      durationTicks: state.tick,
      inputRecords: List<InputRecord>.unmodifiable(inputLog),
      isQuickMatch: quickMatch,
      opponentLabel: opponentLabel,
    );
  }

  void _applyAction(FighterState f, FighterAction action) {
    switch (action.type) {
      case ActionType.guardOn:
        f.guardWanted = true;
        if (f.pose == FighterPose.idle) {
          f.pose = FighterPose.guard;
        }
      case ActionType.guardOff:
        f.guardWanted = false;
        if (f.pose == FighterPose.guard) {
          f.pose = FighterPose.idle;
        }
      case ActionType.punch:
        if (!f.canAct) return;
        final kind = action.punchKind ?? PunchKind.straight;
        final tier = action.punchTier ?? PunchTier.medium;
        final cost = _staminaCost(kind);
        if (f.stamina < cost) {
          // Fizzled punch when out of stamina
          f.stamina = math.max(0.0, f.stamina - cost * 0.25);
          f.pose = FighterPose.fizzle;
          f.poseTicks = CombatConfig.fizzleTicks;
          f.poseDurationTicks = CombatConfig.fizzleTicks;
          f.activePunch = kind;
          f.activeTier = tier;
          f.punchHasHit = true;
          state.lastTickEvents.add(
            FightEvent(type: FightEventType.fizzle, side: f.side),
          );
          return;
        }
        f.stamina = math.max(0.0, f.stamina - cost);
        f.pose = FighterPose.windup;
        f.activePunch = kind;
        f.activeTier = tier;
        final wTicks = _windupTicks(kind);
        f.poseTicks = wTicks;
        f.poseDurationTicks = wTicks;
        f.punchHasHit = false;
      case ActionType.superStart:
        if (!f.isSuperReady) return;
        f.superMeter = 0.0;
        f.pose = FighterPose.charging;
        f.chargeTicksRemaining = RoarBlastConfig.chargeWindowTicks;
        f.chargePeak = 0.0;
        f.chargeSum = 0.0;
        f.chargeSamples = 0;
        f.currentChargeLevel = 0.0;
        state.lastTickEvents.add(
          FightEvent(type: FightEventType.superStart, side: f.side),
        );
      case ActionType.superCharge:
        if (f.pose != FighterPose.charging) return;
        final level = (action.level ?? 0.0).clamp(0.0, 1.0);
        f.currentChargeLevel = level;
        if (level > f.chargePeak) f.chargePeak = level;
        if (level > f.maxChargeLevel) f.maxChargeLevel = level;
        f.chargeSum += level;
        f.chargeSamples++;
      case ActionType.superRelease:
        if (f.pose != FighterPose.charging) return;
        final override = action.level;
        final computed =
            RoarBlastConfig.peakWeight * f.chargePeak +
            RoarBlastConfig.averageWeight * f.chargeAverage;
        final power =
            (override != null && override > computed ? override : computed)
                .clamp(0.0, 1.0);
        if (power > f.maxChargeLevel) f.maxChargeLevel = power;
        _releaseRoarBlast(f, power);
    }
  }

  void _advanceFighter(
    FighterState self,
    FighterState opp,
    double crowdRoarLevel,
  ) {
    // Combo decay timer
    if (self.comboTimerTicks > 0) {
      self.comboTimerTicks--;
      if (self.comboTimerTicks == 0) {
        self.comboCount = 0;
      }
    }

    final restX = CombatLayout.restPosX(self.side);
    final facing = CombatLayout.facingSign(self.side);

    switch (self.pose) {
      case FighterPose.idle:
        self.posX += (restX - self.posX) * CombatConfig.positionReturnRate;
        self.stamina =
            (self.stamina +
                    CombatConfig.staminaRegenPerSecond *
                        CombatConfig.fixedDtSeconds)
                .clamp(0.0, CombatConfig.maxStamina);
        if (self.guardWanted) {
          self.pose = FighterPose.guard;
        }
      case FighterPose.guard:
        self.posX += (restX - self.posX) * CombatConfig.positionReturnRate;
        self.stamina =
            (self.stamina +
                    CombatConfig.staminaRegenPerSecond *
                        0.75 *
                        CombatConfig.fixedDtSeconds)
                .clamp(0.0, CombatConfig.maxStamina);
        if (!self.guardWanted) {
          self.pose = FighterPose.idle;
        }
      case FighterPose.windup:
        final kind = self.activePunch ?? PunchKind.straight;
        final wTotal = math.max(1, self.poseDurationTicks);
        final progress = 1.0 - (self.poseTicks / wTotal);
        if (progress < 0.45) {
          // Anticipation pull-back before launching forward
          final backTarget = restX - facing * CombatConfig.windupBackStep;
          self.posX += (backTarget - self.posX) * 0.45;
        } else {
          // Controlled forward drive into striking distance
          final strikeDist = CombatLayout.strikeDistanceFor(kind);
          final strikeTarget = opp.posX - facing * strikeDist;
          self.posX +=
              (strikeTarget - self.posX) * CombatConfig.attackAdvanceSpeed;
        }
        self.poseTicks--;
        if (self.poseTicks <= 0) {
          self.pose = FighterPose.punchActive;
          final aTicks = _activeTicks(kind);
          self.poseTicks = aTicks;
          self.poseDurationTicks = aTicks;
          // Ensure attacker reaches exact striking contact range on active tick
          final strikeTarget =
              opp.posX - facing * CombatLayout.strikeDistanceFor(kind);
          self.posX = strikeTarget;
        }
      case FighterPose.punchActive:
        final kind = self.activePunch ?? PunchKind.straight;
        final strikeTarget =
            opp.posX - facing * CombatLayout.strikeDistanceFor(kind);
        // Move only forward if still slightly short (never snap backward mid-swing)
        if ((strikeTarget - self.posX) * facing > 0) {
          self.posX = strikeTarget;
        }
        if (!self.punchHasHit) {
          self.punchHasHit = true;
          _resolvePunchHit(self, opp);
        }
        self.poseTicks--;
        if (self.poseTicks <= 0) {
          final rTicks = _recoveryTicks(kind);
          self.pose = FighterPose.recovery;
          self.poseTicks = rTicks;
          self.poseDurationTicks = rTicks;
        }
      case FighterPose.recovery:
      case FighterPose.hurt:
      case FighterPose.fizzle:
        self.posX += (restX - self.posX) * CombatConfig.positionReturnRate;
        self.poseTicks--;
        if (self.poseTicks <= 0) {
          self.pose = self.guardWanted ? FighterPose.guard : FighterPose.idle;
          self.poseDurationTicks = 1;
          self.activePunch = null;
          self.activeTier = null;
        }
      case FighterPose.charging:
        self.posX += (restX - self.posX) * CombatConfig.positionReturnRate;
        // Decay visual orb slightly if quiet
        self.currentChargeLevel = math.max(
          0.0,
          self.currentChargeLevel -
              RoarBlastConfig.orbDecayPerSecond * CombatConfig.fixedDtSeconds,
        );
        self.chargeTicksRemaining--;
        if (self.chargeTicksRemaining <= 0) {
          final crowdBonus =
              (crowdRoarLevel.clamp(0.0, 1.0) * RoarBlastConfig.maxCrowdBonus)
                  .clamp(0.0, RoarBlastConfig.maxCrowdBonus);
          final power =
              (RoarBlastConfig.peakWeight * self.chargePeak +
                      RoarBlastConfig.averageWeight * self.chargeAverage +
                      crowdBonus)
                  .clamp(0.0, 1.0);
          _releaseRoarBlast(self, power);
        }
      case FighterPose.blasting:
        final plantTarget = restX + facing * 0.14;
        self.posX += (plantTarget - self.posX) * 0.25;
        if (self.beamTicksRemaining > 0) {
          self.beamTicksRemaining--;
          if (!self.beamHasHit &&
              self.beamTicksRemaining <=
                  RoarBlastConfig.beamDurationTicks - 4) {
            self.beamHasHit = true;
            _resolveBeamImpact(self, opp);
          }
          if (self.beamTicksRemaining <= 0) {
            self.pose = self.guardWanted ? FighterPose.guard : FighterPose.idle;
            self.poseDurationTicks = 1;
          }
        }
      case FighterPose.ko:
        break;
    }

    // Keep legacy lungeOffset mirrored from authoritative world position
    self.lungeOffset = (self.posX - restX) * facing;
  }

  void _enforceSeparationAndBounds() {
    final left = state.left;
    final right = state.right;
    final minSep = CombatConfig.minFighterSeparation;
    final gap = right.posX - left.posX;
    if (gap < minSep) {
      final push = (minSep - gap) * 0.5;
      left.posX -= push;
      right.posX += push;
    }

    const bound = CombatConfig.maxArenaHalfPos;
    left.posX = left.posX.clamp(-bound, bound - minSep);
    right.posX = right.posX.clamp(-bound + minSep, bound);

    // Sync legacy lungeOffset after clamping
    left.lungeOffset = left.posX - CombatLayout.restPosX(FighterSide.left);
    right.lungeOffset = CombatLayout.restPosX(FighterSide.right) - right.posX;
  }

  void _resolvePunchHit(FighterState attacker, FighterState defender) {
    final kind = attacker.activePunch ?? PunchKind.straight;
    final tier = attacker.activeTier ?? PunchTier.medium;

    double damage = _baseDamage(kind) * _tierMultiplier(tier);
    bool isCounter = false;
    bool isBlocked = false;

    if (defender.pose == FighterPose.windup) {
      isCounter = true;
      damage *= CombatConfig.counterHitMultiplier;
    } else if (defender.isGuarding) {
      isBlocked = true;
      if (kind == PunchKind.uppercut) {
        damage *= CombatConfig.uppercutGuardThroughFraction;
      } else {
        damage *= (1.0 - CombatConfig.guardBlockFraction);
      }
    }

    damage = math.max(0.0, damage);
    defender.health = math.max(0.0, defender.health - damage);
    attacker.damageDealt += damage;
    defender.damageTaken += damage;

    attacker.superMeter =
        (attacker.superMeter + damage * CombatConfig.superGainPerDamageDealt)
            .clamp(0.0, CombatConfig.maxSuperMeter);
    defender.superMeter =
        (defender.superMeter + damage * CombatConfig.superGainPerDamageTaken)
            .clamp(0.0, CombatConfig.maxSuperMeter);

    // Compute exact glove-to-target contact point BEFORE knocking defender back
    final facing = CombatLayout.facingSign(attacker.side);
    final contactX = attacker.posX + facing * CombatLayout.gloveReachFor(kind);
    final contactY = CombatLayout.contactHeightFor(kind, isBlocked: isBlocked);

    if (!isBlocked) {
      attacker.comboCount++;
      attacker.comboTimerTicks = CombatConfig.comboResetTicks;
      if (defender.pose != FighterPose.charging &&
          defender.pose != FighterPose.blasting) {
        defender.pose = FighterPose.hurt;
        defender.poseTicks = CombatConfig.hurtStunTicks;
        defender.poseDurationTicks = CombatConfig.hurtStunTicks;
      }
      // Recoil backward away from the attacker
      defender.posX += facing * CombatConfig.hitRecoilDistance;
      defender.lungeOffset = CombatConfig.hitRecoilOffset;
      state.hitStopTicks = CombatConfig.hitStopTicks;
      state.screenShake = math.max(
        state.screenShake,
        (damage / 20.0).clamp(0.2, 1.0),
      );
    } else {
      // Tiny guard pushback so blocking feels weighty and grounded
      defender.posX += facing * (CombatConfig.hitRecoilDistance * 0.35);
      state.screenShake = math.max(state.screenShake, 0.14);
    }

    state.floatingDamages.add(
      FloatingDamage(
        side: defender.side,
        amount: damage,
        isCounter: isCounter,
        isBlocked: isBlocked,
        isSuper: false,
      ),
    );

    state.lastTickEvents.add(
      FightEvent(
        type: isBlocked
            ? FightEventType.blocked
            : (isCounter ? FightEventType.counterHit : FightEventType.hit),
        side: attacker.side,
        amount: damage,
        punchKind: kind,
        punchTier: tier,
        contactX: contactX,
        contactY: contactY,
      ),
    );
  }

  void _releaseRoarBlast(FighterState attacker, double power) {
    final clamped = power.clamp(0.0, 1.0);
    final facing = CombatLayout.facingSign(attacker.side);
    attacker.pose = FighterPose.blasting;
    attacker.poseTicks = RoarBlastConfig.beamDurationTicks;
    attacker.poseDurationTicks = RoarBlastConfig.beamDurationTicks;
    attacker.beamPower = clamped;
    attacker.beamTicksRemaining = RoarBlastConfig.beamDurationTicks;
    attacker.beamHasHit = false;
    attacker.posX = CombatLayout.restPosX(attacker.side) + facing * 0.14;
    attacker.lungeOffset = CombatConfig.maxLungeOffset * 1.1;
    state.whiteFlash = 0.85;
    state.screenShake = 0.55 + clamped * 0.45;
    state.lastTickEvents.add(
      FightEvent(
        type: FightEventType.superRelease,
        side: attacker.side,
        amount: clamped,
        roarTier: roarTierForPower(clamped),
        contactX: attacker.posX + facing * 0.25,
        contactY: CombatConfig.beamContactHeight,
      ),
    );
  }

  void _resolveBeamImpact(FighterState attacker, FighterState defender) {
    final power = attacker.beamPower;
    final damage = roarDamageForPower(power);
    final tier = roarTierForPower(power);
    final facing = CombatLayout.facingSign(attacker.side);
    final contactX = defender.posX - facing * 0.18;
    const contactY = CombatConfig.beamContactHeight;

    defender.health = math.max(0.0, defender.health - damage);
    attacker.damageDealt += damage;
    defender.damageTaken += damage;
    attacker.superMovesLanded++;
    attacker.comboCount++;
    attacker.comboTimerTicks = CombatConfig.comboResetTicks;

    defender.pose = FighterPose.hurt;
    final stun = CombatConfig.hurtStunTicks + 14;
    defender.poseTicks = stun;
    defender.poseDurationTicks = stun;
    defender.posX += facing * CombatConfig.blastKnockbackDistance;
    defender.lungeOffset = CombatConfig.blastKnockbackOffset;
    state.hitStopTicks = CombatConfig.hitStopTicks + 3;
    state.slowMoTicks = 24;
    state.screenShake = 1.0;

    state.floatingDamages.add(
      FloatingDamage(
        side: defender.side,
        amount: damage,
        isCounter: false,
        isBlocked: false,
        isSuper: true,
      ),
    );

    state.lastTickEvents.add(
      FightEvent(
        type: FightEventType.superImpact,
        side: attacker.side,
        amount: damage,
        roarTier: tier,
        contactX: contactX,
        contactY: contactY,
      ),
    );
  }

  void _endRound(FighterSide winner, {required bool isKo}) {
    final winnerState = state.fighter(winner);
    final loserState = state.fighter(winner.opposite);
    winnerState.roundsWon++;
    if (isKo) {
      loserState.pose = FighterPose.ko;
      loserState.poseTicks = 36;
      loserState.poseDurationTicks = 36;
      state.slowMoTicks = CombatConfig.koSlowMoTicks;
      state.bannerText = 'K.O.!';
    } else {
      state.bannerText = 'TIME!';
    }
    state.lastRoundWinner = winner;
    state.phase = MatchPhase.roundOver;
    state.phaseTimerTicks = CombatConfig.roundOverTicks;
    state.lastTickEvents.add(
      FightEvent(type: FightEventType.roundEnd, side: winner),
    );
  }

  void _decayVisuals(FighterState f) {
    if (f.trailHealth > f.health) {
      f.trailHealth = math.max(
        f.health,
        f.trailHealth -
            CombatConfig.trailDecayPerSecond * CombatConfig.fixedDtSeconds,
      );
    } else {
      f.trailHealth = f.health;
    }
  }

  static int _windupTicks(PunchKind kind) => switch (kind) {
    PunchKind.straight => CombatConfig.straightWindupTicks,
    PunchKind.hook => CombatConfig.hookWindupTicks,
    PunchKind.uppercut => CombatConfig.uppercutWindupTicks,
  };

  static int _activeTicks(PunchKind kind) => switch (kind) {
    PunchKind.straight => CombatConfig.straightActiveTicks,
    PunchKind.hook => CombatConfig.hookActiveTicks,
    PunchKind.uppercut => CombatConfig.uppercutActiveTicks,
  };

  static int _recoveryTicks(PunchKind kind) => switch (kind) {
    PunchKind.straight => CombatConfig.straightRecoveryTicks,
    PunchKind.hook => CombatConfig.hookRecoveryTicks,
    PunchKind.uppercut => CombatConfig.uppercutRecoveryTicks,
  };

  static double _baseDamage(PunchKind kind) => switch (kind) {
    PunchKind.straight => CombatConfig.straightBaseDamage,
    PunchKind.hook => CombatConfig.hookBaseDamage,
    PunchKind.uppercut => CombatConfig.uppercutBaseDamage,
  };

  static double _tierMultiplier(PunchTier tier) => switch (tier) {
    PunchTier.light => CombatConfig.tierLightMultiplier,
    PunchTier.medium => CombatConfig.tierMediumMultiplier,
    PunchTier.heavy => CombatConfig.tierHeavyMultiplier,
  };

  static double _staminaCost(PunchKind kind) => switch (kind) {
    PunchKind.straight => CombatConfig.straightStaminaCost,
    PunchKind.hook => CombatConfig.hookStaminaCost,
    PunchKind.uppercut => CombatConfig.uppercutStaminaCost,
  };
}
