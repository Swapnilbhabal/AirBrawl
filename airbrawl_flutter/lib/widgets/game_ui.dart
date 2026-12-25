import 'dart:async';

import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/features/audio/sfx_synth.dart';
import 'package:airbrawl/providers/audio_providers.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Solid comic-arcade panel with thick `#1B1030` outline, solid offset drop
/// shadow, and optional clipped accent strip (NEVER uses non-uniform `Border`
/// with `borderRadius`!).
class GamePanel extends StatelessWidget {
  const GamePanel({
    super.key,
    required this.child,
    this.color = AppTheme.bgCard,
    this.accentStripColor,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 20,
    this.outlineWidth = 3.0,
    this.shadowOffset = 5.0,
  });

  final Widget child;
  final Color color;
  final Color? accentStripColor;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double outlineWidth;
  final double shadowOffset;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.outline,
        borderRadius: radius,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppTheme.outline,
            offset: Offset(0, shadowOffset),
            blurRadius: 0,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: <Widget>[
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: color,
                borderRadius: radius,
                border: Border.all(
                  color: AppTheme.outline,
                  width: outlineWidth,
                ),
              ),
              padding: padding.add(
                accentStripColor != null
                    ? const EdgeInsets.only(left: 10)
                    : EdgeInsets.zero,
              ),
              child: child,
            ),
            if (accentStripColor != null)
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: 9,
                child: ColoredBox(color: accentStripColor!),
              ),
          ],
        ),
      ),
    );
  }
}

/// Chunky arcade "sticker" button with thick dark outline, bottom bevel shadow,
/// gradient fill, bounce on hover, 4 px press travel, and UI click sound.
class GameButton extends ConsumerStatefulWidget {
  const GameButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.subtitle,
    this.topColor = AppTheme.hotOrange,
    this.bottomColor = const Color(0xFFD94E00),
    this.textColor = AppTheme.cream,
    this.fontSize = 18,
    this.height = 58,
    this.pulse = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final String? subtitle;
  final Color topColor;
  final Color bottomColor;
  final Color textColor;
  final double fontSize;
  final double height;
  final bool pulse;
  final bool expand;

  @override
  ConsumerState<GameButton> createState() => _GameButtonState();
}

class _GameButtonState extends ConsumerState<GameButton>
    with SingleTickerProviderStateMixin {
  bool _hovered = false;
  bool _pressed = false;
  AnimationController? _pulseCtrl;

  @override
  void initState() {
    super.initState();
    if (widget.pulse) {
      _pulseCtrl = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1150),
      )..repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulseCtrl?.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (widget.onPressed == null) return;
    unawaited(ref.read(audioServiceProvider).playSfx(SfxId.uiClick));
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final pressOffset = _pressed ? 4.0 : 0.0;
    final hoverScale = (!enabled || _pressed) ? 1.0 : (_hovered ? 1.025 : 1.0);
    final radius = BorderRadius.circular(18);

    Widget buildBody(double pulseVal) {
      final scale =
          hoverScale + (widget.pulse && !_pressed ? pulseVal * 0.022 : 0.0);
      return Transform.scale(
        scale: scale,
        child: MouseRegion(
          cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
            onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
            onTapCancel: enabled
                ? () => setState(() => _pressed = false)
                : null,
            onTap: enabled ? _handleTap : null,
            child: Opacity(
              opacity: enabled ? 1.0 : 0.5,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    // Solid dark bevel base
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 5,
                      bottom: -5,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppTheme.outline,
                          borderRadius: radius,
                        ),
                      ),
                    ),
                    // Top sticker face (travels down 4 px when pressed)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 70),
                      transform: Matrix4.translationValues(0, pressOffset, 0),
                      constraints: BoxConstraints(minHeight: widget.height),
                      width: widget.expand ? double.infinity : null,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: radius,
                        border: Border.all(
                          color: AppTheme.outline,
                          width: 3.2,
                        ),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[widget.topColor, widget.bottomColor],
                        ),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: <Widget>[
                          // Top inner glossy sticker highlight
                          Positioned(
                            top: -4,
                            left: 8,
                            right: 8,
                            height: 7,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.25),
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                          Row(
                            mainAxisSize: widget.expand
                                ? MainAxisSize.max
                                : MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              if (widget.icon != null) ...<Widget>[
                                Icon(
                                  widget.icon,
                                  color: widget.textColor,
                                  size: widget.fontSize + 6,
                                ),
                                const SizedBox(width: 10),
                              ],
                              Flexible(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: widget.subtitle != null
                                      ? CrossAxisAlignment.start
                                      : CrossAxisAlignment.center,
                                  children: <Widget>[
                                    Text(
                                      widget.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          AppTheme.displayTitle(
                                            size: widget.fontSize,
                                            color: widget.textColor,
                                          ).copyWith(
                                            shadows: const <Shadow>[
                                              Shadow(
                                                color: AppTheme.outline,
                                                offset: Offset(0, 2),
                                              ),
                                            ],
                                          ),
                                    ),
                                    if (widget.subtitle != null)
                                      Text(
                                        widget.subtitle!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTheme.bodyStyle(
                                          size: 11.5,
                                          color: widget.textColor.withValues(
                                            alpha: 0.9,
                                          ),
                                          weight: FontWeight.w800,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (_pulseCtrl != null) {
      return AnimatedBuilder(
        animation: _pulseCtrl!,
        builder: (context, _) => buildBody(_pulseCtrl!.value),
      );
    }
    return buildBody(0.0);
  }
}

/// Compact outlined sticker badge (e.g., `LIVE`, `OFFLINE`, `TOUCH`).
class GameBadge extends StatelessWidget {
  const GameBadge({
    super.key,
    required this.label,
    this.color = AppTheme.sunnyYellow,
    this.textColor = AppTheme.outline,
  });

  final String label;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.outline, width: 2.2),
      ),
      child: Text(
        label,
        style: AppTheme.displayTitle(
          size: 10.5,
          color: textColor,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

/// Bold comic-outlined display title with subtle shine gradient.
class GameTitle extends StatelessWidget {
  const GameTitle({
    super.key,
    required this.text,
    this.size = 48,
    this.topColor = AppTheme.sunnyYellow,
    this.bottomColor = AppTheme.hotOrange,
    this.strokeWidth = 6.0,
    this.textAlign = TextAlign.left,
  });

  final String text;
  final double size;
  final Color topColor;
  final Color bottomColor;
  final double strokeWidth;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final baseStyle = AppTheme.displayTitle(
      size: size,
      letterSpacing: 1.8,
    );
    return Stack(
      children: <Widget>[
        // Thick drop shadow
        Transform.translate(
          offset: Offset(0, strokeWidth * 0.65),
          child: Text(
            text,
            textAlign: textAlign,
            style: baseStyle.copyWith(
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = strokeWidth
                ..strokeJoin = StrokeJoin.round
                ..color = AppTheme.outline,
            ),
          ),
        ),
        // Crisp outline
        Text(
          text,
          textAlign: textAlign,
          style: baseStyle.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = strokeWidth
              ..strokeJoin = StrokeJoin.round
              ..color = AppTheme.outline,
          ),
        ),
        // Gradient fill
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[topColor, bottomColor],
          ).createShader(bounds),
          child: Text(
            text,
            textAlign: textAlign,
            style: baseStyle.copyWith(color: Colors.white),
          ),
        ),
      ],
    );
  }
}

/// Chunky circular sticker icon button for top-right utility controls.
class GameRoundIconButton extends StatelessWidget {
  const GameRoundIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.color = AppTheme.bgCard,
    this.iconColor = AppTheme.cream,
    this.size = 46,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color color;
  final Color iconColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.outline, width: 2.8),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: AppTheme.outline,
                  offset: Offset(0, 3),
                  blurRadius: 0,
                ),
              ],
            ),
            child: Icon(icon, color: iconColor, size: size * 0.48),
          ),
        ),
      ),
    );
  }
}
