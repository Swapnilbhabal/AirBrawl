import 'package:airbrawl_server/src/generated/protocol.dart';
import 'package:airbrawl_server/src/services/rate_limiter.dart';
import 'package:airbrawl_server/src/services/room_hub.dart';
import 'package:airbrawl_server/src/services/score_calculator.dart';
import 'package:test/test.dart';

void main() {
  group('ScoreCalculator', () {
    test('computes exact SPEC_V2 score formula for win and loss', () {
      final winScore = ScoreCalculator.computeScore(
        damageDealt: 100,
        damageTaken: 20,
        maxChargeLevel: 0.8,
        superMovesLanded: 1,
        durationSeconds: 60,
        isWin: true,
      );
      // 100*10 + 500 + 0.8*300 + 1*150 + (180-60)*5 - 20*3
      // = 1000 + 500 + 240 + 150 + 600 - 60 = 2430
      expect(winScore, 2430);

      final lossScore = ScoreCalculator.computeScore(
        damageDealt: 10,
        damageTaken: 100,
        maxChargeLevel: 0,
        superMovesLanded: 0,
        durationSeconds: 30,
        isWin: false,
      );
      // 100 - 300 -> clamped min 0
      expect(lossScore, 0);
    });

    test('clamps NaN, negative, and oversize client values safely', () {
      final score = ScoreCalculator.computeScore(
        damageDealt: double.nan,
        damageTaken: -50,
        maxChargeLevel: 99,
        superMovesLanded: 999,
        durationSeconds: -20,
        isWin: true,
      );
      // 0 + 500 + 300 + 20*150 (3000) + 180*5 (900) - 0 = 4700
      expect(score, 4700);
    });
  });

  group('RoomHub authorization', () {
    test('enforces strict role permissions on roomChannel messages', () {
      // Controller 1 may send input/guard for left only
      expect(
        RoomHub.isMessageAllowed(
          senderRole: ParticipantRole.player1,
          message: RoomMessage(
            type: RoomMessageType.input,
            roomCode: 'ABCD',
            senderRole: ParticipantRole.player1,
            seq: 1,
            side: 'left',
          ),
        ),
        isTrue,
      );
      // Controller 1 CANNOT send input for right
      expect(
        RoomHub.isMessageAllowed(
          senderRole: ParticipantRole.player1,
          message: RoomMessage(
            type: RoomMessageType.input,
            roomCode: 'ABCD',
            senderRole: ParticipantRole.player1,
            seq: 2,
            side: 'right',
          ),
        ),
        isFalse,
      );
      // Controller CANNOT send host-only hit/roomState/matchEvent
      expect(
        RoomHub.isMessageAllowed(
          senderRole: ParticipantRole.player1,
          message: RoomMessage(
            type: RoomMessageType.hit,
            roomCode: 'ABCD',
            senderRole: ParticipantRole.player1,
            seq: 3,
          ),
        ),
        isFalse,
      );
      // Spectator may ONLY send roar or ping
      expect(
        RoomHub.isMessageAllowed(
          senderRole: ParticipantRole.spectator,
          message: RoomMessage(
            type: RoomMessageType.roar,
            roomCode: 'ABCD',
            senderRole: ParticipantRole.spectator,
            seq: 4,
            level: 0.7,
          ),
        ),
        isTrue,
      );
      expect(
        RoomHub.isMessageAllowed(
          senderRole: ParticipantRole.spectator,
          message: RoomMessage(
            type: RoomMessageType.input,
            roomCode: 'ABCD',
            senderRole: ParticipantRole.spectator,
            seq: 5,
          ),
        ),
        isFalse,
      );
      // Host may send hit/roomState/matchEvent, NOT controller input
      expect(
        RoomHub.isMessageAllowed(
          senderRole: ParticipantRole.host,
          message: RoomMessage(
            type: RoomMessageType.hit,
            roomCode: 'ABCD',
            senderRole: ParticipantRole.host,
            seq: 6,
          ),
        ),
        isTrue,
      );
      expect(
        RoomHub.isMessageAllowed(
          senderRole: ParticipantRole.host,
          message: RoomMessage(
            type: RoomMessageType.input,
            roomCode: 'ABCD',
            senderRole: ParticipantRole.host,
            seq: 7,
          ),
        ),
        isFalse,
      );
      // Host may broadcast fighterState matchEvent sync to controllers
      expect(
        RoomHub.isMessageAllowed(
          senderRole: ParticipantRole.host,
          message: RoomMessage(
            type: RoomMessageType.matchEvent,
            roomCode: 'ABCD',
            senderRole: ParticipantRole.host,
            seq: 8,
            side: 'left',
            level: 1.0,
            damage: 100.0,
            text: 'fighterState:normal',
          ),
        ),
        isTrue,
      );
      // Both P1 and P2 may send ROAR BLAST input events for their own side only
      for (final text in <String>[
        'micCharge',
        'superStart',
        'superCharge',
        'superRelease',
      ]) {
        expect(
          RoomHub.isMessageAllowed(
            senderRole: ParticipantRole.player1,
            message: RoomMessage(
              type: RoomMessageType.input,
              roomCode: 'ABCD',
              senderRole: ParticipantRole.player1,
              seq: 9,
              side: 'left',
              text: text,
              level: 0.8,
            ),
          ),
          isTrue,
        );
        expect(
          RoomHub.isMessageAllowed(
            senderRole: ParticipantRole.player2,
            message: RoomMessage(
              type: RoomMessageType.input,
              roomCode: 'ABCD',
              senderRole: ParticipantRole.player2,
              seq: 10,
              side: 'right',
              text: text,
              level: 0.8,
            ),
          ),
          isTrue,
        );
        expect(
          RoomHub.isMessageAllowed(
            senderRole: ParticipantRole.player2,
            message: RoomMessage(
              type: RoomMessageType.input,
              roomCode: 'ABCD',
              senderRole: ParticipantRole.player2,
              seq: 11,
              side: 'left',
              text: text,
              level: 0.8,
            ),
          ),
          isFalse,
        );
      }
    });

    test('generates 4-char codes without confusing characters', () {
      for (int i = 0; i < 40; i++) {
        final code = RoomHub.generateRoomCode();
        expect(code.length, 4);
        expect(RegExp(r'[0O1IL]').hasMatch(code), isFalse);
      }
    });
  });

  group('RoomRoarAggregator', () {
    test(
      'smooths per-side roar, weights by crowd count, caps at 1.0, prunes stale',
      () {
        final agg = RoomRoarAggregator(roomCode: 'ABCD', smoothingAlpha: 0.5);
        agg.recordRoar(token: 's1', side: 'left', level: 0.8, nowMs: 1000);
        agg.recordRoar(token: 's2', side: 'left', level: 0.8, nowMs: 1000);
        agg.recordRoar(token: 's3', side: 'right', level: 0.4, nowMs: 1000);

        final update = agg.step(nowMs: 1100);
        expect(update.leftRoar, greaterThan(update.rightRoar!));
        expect(update.leftRoar, inInclusiveRange(0.0, 1.0));
        expect(update.crowdCount, 3);

        // After 2 seconds with no new roar, stale samples drop cleanly.
        final pruned = agg.step(nowMs: 3200);
        expect(pruned.crowdCount, 0);
        expect(pruned.leftRoar!, lessThan(update.leftRoar!));
      },
    );
  });

  group('RateLimiter', () {
    test('blocks events beyond maxEvents inside the sliding window', () {
      final limiter = RateLimiter(
        maxEvents: 15,
        window: const Duration(seconds: 1),
      );
      for (int i = 0; i < 15; i++) {
        expect(limiter.allow('spec1', nowMs: 1000 + i * 10), isTrue);
      }
      expect(limiter.allow('spec1', nowMs: 1200), isFalse);
      // Window advances past 1 s -> allowed again
      expect(limiter.allow('spec1', nowMs: 2100), isTrue);
    });
  });
}
