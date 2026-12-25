import 'dart:collection';

import 'package:airbrawl/features/engine/core/engine_models.dart';
import 'package:airbrawl/features/engine/core/sparring_bot.dart';

/// Abstraction decoupling [FightEngine] from where fighter inputs originate
/// (local sensors, keyboard, recorded rival replay, bot AI, or network room).
abstract class InputSource {
  List<FighterAction> pollActions(MatchState state, FighterSide side);
}

/// Queue-backed input source pushed into by sensors, UI buttons, keyboard,
/// or future WebSocket room streams.
class BufferedInputSource implements InputSource {
  final ListQueue<FighterAction> _queue = ListQueue<FighterAction>();

  void push(FighterAction action) => _queue.addLast(action);

  void clear() => _queue.clear();

  @override
  List<FighterAction> pollActions(MatchState state, FighterSide side) {
    if (_queue.isEmpty) return const <FighterAction>[];
    final drained = _queue.toList(growable: false);
    _queue.clear();
    return drained;
  }
}

/// Wraps [SparringBot] as an [InputSource].
class BotInput implements InputSource {
  BotInput(this.bot);

  final SparringBot bot;

  @override
  List<FighterAction> pollActions(MatchState state, FighterSide side) =>
      bot.decide(state, side);
}

/// Deterministic replay of a recorded [InputRecord] list at original ticks
/// (used for Rival Replays and deterministic engine tests).
class RivalReplayInput implements InputSource {
  RivalReplayInput(
    List<InputRecord> records, {
    this.sourceSide = FighterSide.left,
  }) : _records = List<InputRecord>.from(records)
         ..sort((a, b) => a.tick.compareTo(b.tick));

  final List<InputRecord> _records;
  final FighterSide sourceSide;
  int _cursor = 0;

  @override
  List<FighterAction> pollActions(MatchState state, FighterSide side) {
    final out = <FighterAction>[];
    while (_cursor < _records.length && _records[_cursor].tick <= state.tick) {
      final rec = _records[_cursor++];
      if (rec.side == sourceSide) {
        out.add(rec.action);
      }
    }
    return out;
  }
}

/// Standard key-code mapper for desktop/web keyboard play (matches `ControlsConfig`):
/// - Player 1: `W` Uppercut, `A` Hook, `D` Straight, `S` Guard (hold),
///   `SPACE` ROAR (hold to charge, release to fire)
/// - Player 2: `Arrow Up` Uppercut, `Arrow Left` Hook, `Arrow Right` Straight,
///   `Arrow Down` Guard (hold), `ENTER` ROAR
class KeyboardInput extends BufferedInputSource {
  bool _guardHeld = false;
  bool _roarHeld = false;

  bool get isGuardHeld => _guardHeld;
  bool get isRoarHeld => _roarHeld;

  /// Returns `true` if [label] belongs to either P1 or P2 keyboard bindings
  /// (used to call `preventDefault` / `KeyEventResult.handled` so Space and
  /// Arrow keys never scroll the browser page).
  static bool isControlKeyLabel(String label) {
    if (label == ' ') return true;
    final key = label.trim().toUpperCase();
    return key == 'W' ||
        key == 'A' ||
        key == 'S' ||
        key == 'D' ||
        key == 'SPACE' ||
        key == 'ENTER' ||
        key == 'ARROW UP' ||
        key == 'ARROWUP' ||
        key == 'ARROW LEFT' ||
        key == 'ARROWLEFT' ||
        key == 'ARROW RIGHT' ||
        key == 'ARROWRIGHT' ||
        key == 'ARROW DOWN' ||
        key == 'ARROWDOWN';
  }

  /// Releases any held Guard or ROAR state when the browser/window loses focus
  /// so keys never stay stuck.
  void releaseHeldKeys({required bool isCharging}) {
    if (_guardHeld) {
      _guardHeld = false;
      push(FighterAction.guardOff());
    }
    if (_roarHeld) {
      _roarHeld = false;
      if (isCharging) {
        push(FighterAction.superRelease(0.7));
      }
    }
  }

  void handleKeyLabel({
    required String label,
    required bool isDown,
    required FighterSide side,
    required bool isSuperReady,
    required bool isCharging,
    bool isRepeat = false,
  }) {
    final isSpace = label == ' ' || label.trim().toUpperCase() == 'SPACE';
    final key = label.trim().toUpperCase();
    final isP1 = side == FighterSide.left;

    final isStraight = isP1
        ? key == 'D'
        : (key == 'ARROW RIGHT' || key == 'ARROWRIGHT');
    final isHook = isP1
        ? key == 'A'
        : (key == 'ARROW LEFT' || key == 'ARROWLEFT');
    final isUpper = isP1 ? key == 'W' : (key == 'ARROW UP' || key == 'ARROWUP');
    final isGuard = isP1
        ? key == 'S'
        : (key == 'ARROW DOWN' || key == 'ARROWDOWN');
    final isRoar = isP1 ? isSpace : key == 'ENTER';

    if (isDown) {
      if (isStraight && !isRepeat) {
        push(FighterAction.punch(PunchKind.straight, PunchTier.medium));
      } else if (isHook && !isRepeat) {
        push(FighterAction.punch(PunchKind.hook, PunchTier.medium));
      } else if (isUpper && !isRepeat) {
        push(FighterAction.punch(PunchKind.uppercut, PunchTier.heavy));
      } else if (isGuard && !_guardHeld) {
        _guardHeld = true;
        push(FighterAction.guardOn());
      } else if (isRoar) {
        _roarHeld = true;
        if (isSuperReady && !isCharging && !isRepeat) {
          push(FighterAction.superStart());
        } else if (isCharging) {
          push(FighterAction.superCharge(0.9));
        }
      }
    } else {
      if (isGuard && _guardHeld) {
        _guardHeld = false;
        push(FighterAction.guardOff());
      } else if (isRoar) {
        _roarHeld = false;
        if (isCharging) {
          push(FighterAction.superRelease(0.85));
        }
      }
    }
  }
}
