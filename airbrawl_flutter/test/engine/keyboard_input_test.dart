import 'package:airbrawl/core/config/controls_config.dart';
import 'package:airbrawl/features/engine/core/engine_models.dart';
import 'package:airbrawl/features/engine/core/fight_engine.dart';
import 'package:airbrawl/features/engine/core/input_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('KeyboardInput final V5 control scheme', () {
    MatchState dummyState() => FightEngine(
      leftInput: BufferedInputSource(),
      rightInput: BufferedInputSource(),
    ).state;

    test('P1 maps W=Uppercut, A=Hook, D=Straight, S=Guard, SPACE=Roar', () {
      final input = KeyboardInput();
      final state = dummyState();

      input.handleKeyLabel(
        label: 'D',
        isDown: true,
        side: FighterSide.left,
        isSuperReady: false,
        isCharging: false,
      );
      input.handleKeyLabel(
        label: 'A',
        isDown: true,
        side: FighterSide.left,
        isSuperReady: false,
        isCharging: false,
      );
      input.handleKeyLabel(
        label: 'W',
        isDown: true,
        side: FighterSide.left,
        isSuperReady: false,
        isCharging: false,
      );
      input.handleKeyLabel(
        label: 'S',
        isDown: true,
        side: FighterSide.left,
        isSuperReady: false,
        isCharging: false,
      );
      input.handleKeyLabel(
        label: 'S',
        isDown: true,
        isRepeat: true,
        side: FighterSide.left,
        isSuperReady: false,
        isCharging: false,
      );
      input.handleKeyLabel(
        label: 'S',
        isDown: false,
        side: FighterSide.left,
        isSuperReady: false,
        isCharging: false,
      );
      input.handleKeyLabel(
        label: ' ',
        isDown: true,
        side: FighterSide.left,
        isSuperReady: true,
        isCharging: false,
      );
      input.handleKeyLabel(
        label: ' ',
        isDown: true,
        isRepeat: true,
        side: FighterSide.left,
        isSuperReady: true,
        isCharging: true,
      );
      input.handleKeyLabel(
        label: ' ',
        isDown: false,
        side: FighterSide.left,
        isSuperReady: true,
        isCharging: true,
      );

      final actions = input.pollActions(state, FighterSide.left);
      expect(actions.length, 8);
      expect(actions[0].punchKind, PunchKind.straight);
      expect(actions[1].punchKind, PunchKind.hook);
      expect(actions[2].punchKind, PunchKind.uppercut);
      expect(actions[3].type, ActionType.guardOn);
      expect(actions[4].type, ActionType.guardOff);
      expect(actions[5].type, ActionType.superStart);
      expect(actions[6].type, ActionType.superCharge);
      expect(actions[7].type, ActionType.superRelease);
    });

    test('ignores auto-repeat for punches', () {
      final input = KeyboardInput();
      final state = dummyState();

      for (final key in const <String>['W', 'A', 'D']) {
        input.handleKeyLabel(
          label: key,
          isDown: true,
          side: FighterSide.left,
          isSuperReady: false,
          isCharging: false,
          isRepeat: true,
        );
      }
      expect(input.pollActions(state, FighterSide.left), isEmpty);
    });

    test('P2 maps Arrows & ENTER without interfering with P1', () {
      final p1 = KeyboardInput();
      final p2 = KeyboardInput();
      final state = dummyState();

      final seq = const <String>[
        'Arrow Right',
        'Arrow Left',
        'Arrow Up',
        'Arrow Down',
        'Enter',
      ];
      for (final key in seq) {
        p1.handleKeyLabel(
          label: key,
          isDown: true,
          side: FighterSide.left,
          isSuperReady: true,
          isCharging: false,
        );
        p2.handleKeyLabel(
          label: key,
          isDown: true,
          side: FighterSide.right,
          isSuperReady: true,
          isCharging: false,
        );
      }
      p2.handleKeyLabel(
        label: 'Arrow Down',
        isDown: false,
        side: FighterSide.right,
        isSuperReady: false,
        isCharging: false,
      );
      p2.handleKeyLabel(
        label: 'Enter',
        isDown: false,
        side: FighterSide.right,
        isSuperReady: false,
        isCharging: true,
      );

      expect(p1.pollActions(state, FighterSide.left), isEmpty);
      final p2Actions = p2.pollActions(state, FighterSide.right);
      expect(p2Actions.length, 7);
      expect(p2Actions[0].punchKind, PunchKind.straight);
      expect(p2Actions[1].punchKind, PunchKind.hook);
      expect(p2Actions[2].punchKind, PunchKind.uppercut);
      expect(p2Actions[3].type, ActionType.guardOn);
      expect(p2Actions[4].type, ActionType.superStart);
      expect(p2Actions[5].type, ActionType.guardOff);
      expect(p2Actions[6].type, ActionType.superRelease);
    });

    test('releaseHeldKeys releases stuck guard and ROAR on focus loss', () {
      final input = KeyboardInput();
      final state = dummyState();

      input.handleKeyLabel(
        label: 'S',
        isDown: true,
        side: FighterSide.left,
        isSuperReady: false,
        isCharging: false,
      );
      input.handleKeyLabel(
        label: ' ',
        isDown: true,
        side: FighterSide.left,
        isSuperReady: true,
        isCharging: false,
      );
      expect(input.isGuardHeld, isTrue);
      expect(input.isRoarHeld, isTrue);

      input.releaseHeldKeys(isCharging: true);
      expect(input.isGuardHeld, isFalse);
      expect(input.isRoarHeld, isFalse);

      final actions = input.pollActions(state, FighterSide.left);
      expect(actions.any((a) => a.type == ActionType.guardOff), isTrue);
      expect(actions.any((a) => a.type == ActionType.superRelease), isTrue);
    });

    test(
      'isControlKeyLabel catches all game keys and ignores unrelated keys',
      () {
        for (final k in const <String>[
          'W',
          'A',
          'S',
          'D',
          ' ',
          'SPACE',
          'Arrow Up',
          'Arrow Left',
          'Arrow Right',
          'Arrow Down',
          'Enter',
        ]) {
          expect(KeyboardInput.isControlKeyLabel(k), isTrue, reason: 'key=$k');
        }
        expect(KeyboardInput.isControlKeyLabel('Q'), isFalse);
        expect(KeyboardInput.isControlKeyLabel('R'), isFalse);
        expect(KeyboardInput.isControlKeyLabel('I'), isFalse);
      },
    );

    test('ControlsConfig labels match final P1 and P2 key assignments', () {
      expect(
        ControlsConfig.player1.map((b) => b.keyLabel).toList(),
        const <String>['W', 'A', 'D', 'S', 'SPACE'],
      );
      expect(
        ControlsConfig.player2.map((b) => b.keyLabel).toList(),
        const <String>['↑', '←', '→', '↓', 'ENTER'],
      );
    });
  });
}
