import 'package:airbrawl/core/config/controls_config.dart';
import 'package:airbrawl/core/theme/app_theme.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Compact 3D keycap pill widget matching AirBrawl's arcade aesthetic.
class KeycapBadge extends StatelessWidget {
  const KeycapBadge({
    super.key,
    required this.keyLabel,
    this.actionLabel,
    this.accent = AppTheme.cyan,
    this.compact = false,
  });

  final String keyLabel;
  final String? actionLabel;
  final Color accent;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 5 : 7,
            vertical: compact ? 2 : 3,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFF281A4A),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
              color: accent.withValues(alpha: 0.78),
              width: 1.4,
            ),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0xFF0E0822),
                offset: Offset(0, 2),
                blurRadius: 0,
              ),
            ],
          ),
          child: Text(
            keyLabel,
            style: TextStyle(
              fontFamily: 'Nunito',
              fontSize: compact ? 9.5 : 11,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              letterSpacing: 0.4,
            ),
          ),
        ),
        if (actionLabel != null) ...<Widget>[
          SizedBox(width: compact ? 3 : 4),
          Text(
            actionLabel!,
            style: TextStyle(
              fontFamily: 'Nunito',
              fontSize: compact ? 9.5 : 11,
              fontWeight: FontWeight.w800,
              color: AppTheme.creamMuted,
            ),
          ),
        ],
      ],
    );
  }
}

/// Reusable desktop/web keyboard controls bar driven by [ControlsConfig].
class ControlsLegendStrip extends StatelessWidget {
  const ControlsLegendStrip({
    super.key,
    this.showPlayer2 = true,
    this.compact = false,
    this.showPauseHint = false,
  });

  final bool showPlayer2;
  final bool compact;
  final bool showPauseHint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 14,
        vertical: compact ? 5 : 7,
      ),
      decoration: BoxDecoration(
        color: const Color(0xCC110B2A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x557C8CE0), width: 1.2),
      ),
      child: Wrap(
        spacing: compact ? 8 : 12,
        runSpacing: compact ? 4 : 6,
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          _playerRow(
            tag: 'P1',
            color: AppTheme.hotOrange,
            bindings: ControlsConfig.player1,
          ),
          if (showPlayer2)
            _playerRow(
              tag: 'P2',
              color: AppTheme.magenta,
              bindings: ControlsConfig.player2,
            ),
          if (showPauseHint)
            KeycapBadge(
              keyLabel: 'ESC',
              actionLabel: 'PAUSE',
              accent: Colors.white54,
              compact: compact,
            ),
        ],
      ),
    );
  }

  Widget _playerRow({
    required String tag,
    required Color color,
    required List<ControlBinding> bindings,
  }) {
    return Wrap(
      spacing: compact ? 6 : 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Text(
          tag,
          style: TextStyle(
            fontFamily: 'LilitaOne',
            fontSize: compact ? 11 : 12.5,
            color: color,
            letterSpacing: 0.6,
          ),
        ),
        for (final b in bindings)
          KeycapBadge(
            keyLabel: b.keyLabel,
            actionLabel: compact ? b.shortAction : b.action,
            accent: color,
            compact: compact,
          ),
      ],
    );
  }
}
