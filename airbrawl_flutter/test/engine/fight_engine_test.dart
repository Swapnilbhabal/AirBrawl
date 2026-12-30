import 'package:airbrawl/core/config/combat_config.dart';
import 'package:airbrawl/core/config/demo_config.dart';
import 'package:airbrawl/features/engine/core/combat_layout.dart';
import 'package:airbrawl/features/engine/core/engine_models.dart';
import 'package:airbrawl/features/engine/core/fight_engine.dart';
import 'package:airbrawl/features/engine/core/input_source.dart';
import 'package:airbrawl/features/engine/core/sparring_bot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FightEngine determinism & rules', () {
    test(
      'replaying the exact same input log produces identical final state',
      () {
        final recorded = <InputRecord>[
          InputRecord(
            tick: 90,
            side: FighterSide.left,
            action: FighterAction.punch(PunchKind.straight, PunchTier.medium),
          ),
          InputRecord(
            tick: 110,
            side: FighterSide.right,
            action: FighterAction.guardOn(),
          ),
          InputRecord(
            tick: 120,
            side: FighterSide.left,
            action: FighterAction.punch(PunchKind.uppercut, PunchTier.heavy),
          ),
          InputRecord(
            tick: 150,
            side: FighterSide.right,
            action: FighterAction.guardOff(),
          ),
          InputRecord(
            tick: 160,
            side: FighterSide.right,
            action: FighterAction.punch(PunchKind.hook, PunchTier.light),
          ),
          InputRecord(
            tick: 210,
            side: FighterSide.left,
            action: FighterAction.punch(PunchKind.hook, PunchTier.heavy),
          ),
        ];

        final runA = FightEngine(
          leftInput: RivalReplayInput(recorded, sourceSide: FighterSide.left),
          rightInput: RivalReplayInput(recorded, sourceSide: FighterSide.right),
          seed: 777,
        );
        final runB = FightEngine(
          leftInput: RivalReplayInput(recorded, sourceSide: FighterSide.left),
          rightInput: RivalReplayInput(recorded, sourceSide: FighterSide.right),
          seed: 777,
        );

        runA.runTicks(400);
        runB.runTicks(400);

        expect(
          runA.state.canonicalFingerprint(),
          runB.state.canonicalFingerprint(),
        );
        expect(runA.inputLog.length, runB.inputLog.length);
      },
    );

    test('applies base damage * peak tier multiplier accurately', () {
      final left = BufferedInputSource();
      final right = BufferedInputSource();
      final engine = FightEngine(leftInput: left, rightInput: right);
      engine.runTicks(CombatConfig.introTicks);

      // Straight medium = 6.0 * 1.0 = 6.0
      left.push(FighterAction.punch(PunchKind.straight, PunchTier.medium));
      engine.runTicks(12);
      expect(engine.state.right.health, closeTo(94.0, 0.001));

      // Uppercut heavy = 14.0 * 1.3 = 18.2
      engine.runTicks(40);
      left.push(FighterAction.punch(PunchKind.uppercut, PunchTier.heavy));
      engine.runTicks(20);
      expect(engine.state.right.health, closeTo(75.8, 0.001));
    });

    test('guard blocks 75% of normal punches and uppercut pierces 50%', () {
      final left = BufferedInputSource();
      final right = BufferedInputSource();
      final engine = FightEngine(leftInput: left, rightInput: right);
      engine.runTicks(CombatConfig.introTicks);

      right.push(FighterAction.guardOn());
      engine.runTicks(2);
      expect(engine.state.right.isGuarding, isTrue);

      // Hook medium = 10.0; blocked = 25% through = 2.5 damage
      left.push(FighterAction.punch(PunchKind.hook, PunchTier.medium));
      engine.runTicks(14);
      expect(engine.state.right.health, closeTo(97.5, 0.001));

      // Uppercut medium = 14.0; pierces 50% = 7.0 damage
      engine.runTicks(30);
      left.push(FighterAction.punch(PunchKind.uppercut, PunchTier.medium));
      engine.runTicks(18);
      expect(engine.state.right.health, closeTo(90.5, 0.001));
    });

    test('counter hit deals 1.5x damage when opponent is in windup', () {
      final left = BufferedInputSource();
      final right = BufferedInputSource();
      final engine = FightEngine(leftInput: left, rightInput: right);
      engine.runTicks(CombatConfig.introTicks);

      // Left straight winds up 4 ticks; right uppercut winds up 10 ticks -> left hits first!
      left.push(FighterAction.punch(PunchKind.straight, PunchTier.medium));
      right.push(FighterAction.punch(PunchKind.uppercut, PunchTier.medium));
      engine.runTicks(6);

      // 6.0 * 1.5 = 9.0
      expect(engine.state.right.health, closeTo(91.0, 0.001));
    });

    test(
      'fizzles punch when stamina is insufficient and regenerates when idle',
      () {
        final left = BufferedInputSource();
        final right = BufferedInputSource();
        final engine = FightEngine(leftInput: left, rightInput: right);
        engine.runTicks(CombatConfig.introTicks);

        engine.state.left.stamina = 4.0; // below straight cost (6.0)
        left.push(FighterAction.punch(PunchKind.straight, PunchTier.medium));
        engine.runTicks(2);

        expect(engine.state.left.pose, FighterPose.fizzle);
        engine.runTicks(30);
        expect(
          engine.state.right.health,
          closeTo(CombatConfig.maxHealth, 0.001),
        );
        expect(engine.state.left.stamina, greaterThan(4.0));
      },
    );

    test('quickMatch ends after 1 round on timeout favoring higher health', () {
      final left = BufferedInputSource();
      final right = BufferedInputSource();
      final engine = FightEngine(
        leftInput: left,
        rightInput: right,
        quickMatch: true,
      );
      expect(engine.state.roundsToWin, DemoConfig.quickMatchRoundsToWin);
      expect(
        engine.state.roundDurationTicks,
        DemoConfig.quickMatchDurationSeconds * CombatConfig.tickRateHz,
      );

      engine.runTicks(CombatConfig.introTicks);
      left.push(FighterAction.punch(PunchKind.hook, PunchTier.heavy));
      engine.runTicks(DemoConfig.quickMatchDurationSeconds * 60 + 200);

      expect(engine.isMatchOver, isTrue);
      expect(engine.state.winnerSide, FighterSide.left);
    });

    test(
      'ROAR BLAST power tiers, damage range, and zero crowd bonus in Solo',
      () {
        expect(roarTierForPower(0.10), RoarTier.weak);
        expect(roarTierForPower(0.50), RoarTier.strong);
        expect(roarTierForPower(0.85), RoarTier.mega);

        expect(roarDamageForPower(0.0), closeTo(25.0, 0.001));
        expect(roarDamageForPower(0.5), closeTo(42.5, 0.001));
        expect(roarDamageForPower(1.0), closeTo(60.0, 0.001));

        final left = BufferedInputSource();
        final right = BufferedInputSource();
        final engine = FightEngine(leftInput: left, rightInput: right);
        engine.runTicks(CombatConfig.introTicks);
        engine.state.left.superMeter = CombatConfig.maxSuperMeter;

        left.push(FighterAction.superStart());
        engine.step();
        expect(engine.state.left.pose, FighterPose.charging);

        // Push constant charge 0.8 (peak 0.8, avg 0.8 -> power 0.8, Solo crowd 0)
        for (int i = 0; i < 10; i++) {
          left.push(FighterAction.superCharge(0.8));
          engine.step();
        }
        left.push(FighterAction.superRelease(0.8));
        engine.runTicks(12);

        // Expected damage = lerp(25, 60, 0.8) = 53.0 -> remaining HP = 47.0
        expect(engine.state.right.health, closeTo(47.0, 0.1));
        expect(engine.state.left.superMovesLanded, 1);
      },
    );

    test('SparringBot is deterministic for identical seeds', () {
      final botA = FightEngine(
        leftInput: BotInput(
          SparringBot(difficulty: BotDifficulty.medium, seed: 99),
        ),
        rightInput: BotInput(
          SparringBot(difficulty: BotDifficulty.hard, seed: 100),
        ),
        seed: 99,
      );
      final botB = FightEngine(
        leftInput: BotInput(
          SparringBot(difficulty: BotDifficulty.medium, seed: 99),
        ),
        rightInput: BotInput(
          SparringBot(difficulty: BotDifficulty.hard, seed: 100),
        ),
        seed: 99,
      );

      botA.runTicks(600);
      botB.runTicks(600);

      expect(
        botA.state.canonicalFingerprint(),
        botB.state.canonicalFingerprint(),
      );
    });

    test(
      'attacks move attacker into striking range and emit exact contact coordinates',
      () {
        for (final kind in PunchKind.values) {
          final left = BufferedInputSource();
          final right = BufferedInputSource();
          final engine = FightEngine(leftInput: left, rightInput: right);
          engine.runTicks(CombatConfig.introTicks);

          final startLeftX = engine.state.left.posX;
          left.push(FighterAction.punch(kind, PunchTier.medium));
          final windup = switch (kind) {
            PunchKind.straight => CombatConfig.straightWindupTicks,
            PunchKind.hook => CombatConfig.hookWindupTicks,
            PunchKind.uppercut => CombatConfig.uppercutWindupTicks,
          };
          engine.runTicks(windup + 1);

          final hit = engine.state.lastTickEvents.firstWhere(
            (e) => e.type == FightEventType.hit,
          );
          expect(engine.state.left.posX, greaterThan(startLeftX));
          expect(hit.contactX, isNotNull);
          expect(hit.contactY, isNotNull);
          // Separation invariant holds immediately on impact + recoil
          expect(
            engine.state.right.posX - engine.state.left.posX,
            greaterThanOrEqualTo(CombatConfig.minFighterSeparation - 0.001),
          );
          // Contact point sits strictly near the attacker's actual glove tip
          final expectedContactX =
              engine.state.left.posX + CombatLayout.gloveReachFor(kind);
          expect(hit.contactX!, closeTo(expectedContactX, 0.05));

          // After recovery, both fighters return smoothly to resting stance
          engine.runTicks(80);
          expect(
            engine.state.left.posX,
            closeTo(CombatLayout.restPosX(FighterSide.left), 0.03),
          );
          expect(
            engine.state.right.posX,
            closeTo(CombatLayout.restPosX(FighterSide.right), 0.03),
          );
        }
      },
    );

    test('P2 attacking P1 mirrors P1 positioning and recoil symmetrically', () {
      final left = BufferedInputSource();
      final right = BufferedInputSource();
      final engine = FightEngine(leftInput: left, rightInput: right);
      engine.runTicks(CombatConfig.introTicks);

      final startRightX = engine.state.right.posX;
      right.push(FighterAction.punch(PunchKind.straight, PunchTier.medium));
      engine.runTicks(CombatConfig.straightWindupTicks + 1);

      expect(engine.state.right.posX, lessThan(startRightX));
      expect(engine.state.left.pose, FighterPose.hurt);
      expect(
        engine.state.left.posX,
        lessThan(CombatLayout.restPosX(FighterSide.left)),
      );
      expect(
        engine.state.right.posX - engine.state.left.posX,
        greaterThanOrEqualTo(CombatConfig.minFighterSeparation - 0.001),
      );
    });

    test(
      'rapid simultaneous punches respect anti-overlap and arena bounds',
      () {
        final left = BufferedInputSource();
        final right = BufferedInputSource();
        final engine = FightEngine(leftInput: left, rightInput: right);
        engine.runTicks(CombatConfig.introTicks);

        for (int i = 0; i < 12; i++) {
          left.push(FighterAction.punch(PunchKind.uppercut, PunchTier.heavy));
          right.push(FighterAction.punch(PunchKind.hook, PunchTier.heavy));
          engine.runTicks(6);
          expect(
            engine.state.right.posX - engine.state.left.posX,
            greaterThanOrEqualTo(CombatConfig.minFighterSeparation - 0.001),
          );
          expect(
            engine.state.left.posX,
            inInclusiveRange(
              -CombatConfig.maxArenaHalfPos,
              CombatConfig.maxArenaHalfPos,
            ),
          );
          expect(
            engine.state.right.posX,
            inInclusiveRange(
              -CombatConfig.maxArenaHalfPos,
              CombatConfig.maxArenaHalfPos,
            ),
          );
        }
      },
    );

    test(
      'CombatLayout keeps both fighters inside viewport on phone and desktop',
      () {
        for (final size in const <(double, double)>[
          (360, 800),
          (800, 360),
          (1280, 720),
          (1920, 1080),
        ]) {
          final layout = CombatLayout.forViewport(
            width: size.$1,
            height: size.$2,
          );
          final lx = layout.screenX(CombatLayout.restPosX(FighterSide.left));
          final rx = layout.screenX(CombatLayout.restPosX(FighterSide.right));
          expect(lx, greaterThan(0));
          expect(rx, lessThan(size.$1));
          expect(rx - lx, greaterThanOrEqualTo(layout.fighterH * 0.45));
        }
      },
    );

    test(
      'leftMicRoar and rightMicRoar charge superMeter symmetrically for P1 and P2',
      () {
        final left = BufferedInputSource();
        final right = BufferedInputSource();
        final engine = FightEngine(leftInput: left, rightInput: right);
        engine.runTicks(CombatConfig.introTicks);

        for (int i = 0; i < 30; i++) {
          engine.step(leftMicRoar: 0.8, rightMicRoar: 0.8);
        }

        expect(engine.state.left.superMeter, greaterThan(0.0));
        expect(
          engine.state.right.superMeter,
          closeTo(engine.state.left.superMeter, 0.001),
        );
      },
    );
  });
}
