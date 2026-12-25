/// Single source of truth for AirBrawl keyboard control bindings & UI labels.
///
/// Final V5 specification — used by `KeyboardInput`, `HomeScreen`,
/// `HowToPlayScreen`, `SoloSetupScreen`, `SoloFightScreen`, `ArenaHostScreen`,
/// and unit tests so instructions can never drift from real input handling.
class ControlBinding {
  const ControlBinding({
    required this.keyLabel,
    required this.shortAction,
    required this.action,
  });

  final String keyLabel;
  final String shortAction;
  final String action;
}

class ControlsConfig {
  ControlsConfig._();

  static const List<ControlBinding> player1 = <ControlBinding>[
    ControlBinding(keyLabel: 'W', shortAction: 'UPPER', action: 'Uppercut'),
    ControlBinding(keyLabel: 'A', shortAction: 'HOOK', action: 'Hook'),
    ControlBinding(
      keyLabel: 'D',
      shortAction: 'STRAIGHT',
      action: 'Straight',
    ),
    ControlBinding(keyLabel: 'S', shortAction: 'GUARD', action: 'Guard (hold)'),
    ControlBinding(
      keyLabel: 'SPACE',
      shortAction: 'ROAR',
      action: 'Hold to ROAR',
    ),
  ];

  static const List<ControlBinding> player2 = <ControlBinding>[
    ControlBinding(keyLabel: '↑', shortAction: 'UPPER', action: 'Uppercut'),
    ControlBinding(keyLabel: '←', shortAction: 'HOOK', action: 'Hook'),
    ControlBinding(
      keyLabel: '→',
      shortAction: 'STRAIGHT',
      action: 'Straight',
    ),
    ControlBinding(keyLabel: '↓', shortAction: 'GUARD', action: 'Guard (hold)'),
    ControlBinding(keyLabel: 'ENTER', shortAction: 'ROAR', action: 'ROAR'),
  ];

  static const String player1Summary =
      'W Uppercut • A Hook • D Straight • S Guard (hold) • SPACE Hold to ROAR';

  static const String player2Summary =
      '↑ Uppercut • ← Hook • → Straight • ↓ Guard (hold) • ENTER ROAR';
}
