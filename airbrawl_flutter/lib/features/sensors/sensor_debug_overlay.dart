import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:airbrawl/core/config/sensor_config.dart';
import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/features/sensors/sensor_models.dart';
import 'package:airbrawl/providers/sensor_providers.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Live sensor diagnostics panel showing accelerometer magnitude graph with
/// threshold line, guard status, mic level bar, and recent detected events.
class SensorDebugPanel extends ConsumerStatefulWidget {
  const SensorDebugPanel({
    super.key,
    this.compact = false,
    this.onClose,
  });

  final bool compact;
  final VoidCallback? onClose;

  @override
  ConsumerState<SensorDebugPanel> createState() => _SensorDebugPanelState();
}

class _SensorDebugPanelState extends ConsumerState<SensorDebugPanel> {
  final ListQueue<double> _magHistory = ListQueue<double>(
    SensorConfig.debugHistoryLength,
  );
  final ListQueue<String> _events = ListQueue<String>(8);

  StreamSubscription<SensorDebugSample>? _debugSub;
  StreamSubscription<PunchEvent>? _punchSub;
  StreamSubscription<GuardChanged>? _guardSub;
  StreamSubscription<double>? _chargeSub;

  SensorDebugSample? _latest;
  double _micLevel = 0.0;

  @override
  void initState() {
    super.initState();
    final service = ref.read(sensorInputServiceProvider);
    service.startMotion();
    _micLevel = service.lastChargeLevel;

    _debugSub = service.debugStream.listen((sample) {
      if (!mounted) return;
      setState(() {
        _latest = sample;
        if (_magHistory.length >= SensorConfig.debugHistoryLength) {
          _magHistory.removeFirst();
        }
        _magHistory.addLast(sample.magnitude);
      });
    });

    _punchSub = service.punchStream.listen((punch) {
      if (!mounted) return;
      setState(() {
        final tag = punch.isManual ? ' [BTN]' : '';
        _pushEvent(
          'PUNCH ${punch.kind.name.toUpperCase()} '
          '(${punch.tier.name.toUpperCase()}) '
          '${punch.peak.toStringAsFixed(1)} m/s²$tag',
        );
      });
    });

    _guardSub = service.guardStream.listen((guard) {
      if (!mounted) return;
      setState(() {
        _pushEvent(guard.on ? 'GUARD ON' : 'GUARD OFF');
      });
    });

    _chargeSub = service.chargeStream.listen((level) {
      if (!mounted) return;
      setState(() => _micLevel = level);
    });
  }

  void _pushEvent(String text) {
    if (_events.length >= 6) _events.removeFirst();
    _events.addLast(text);
  }

  @override
  void dispose() {
    unawaited(_debugSub?.cancel());
    unawaited(_punchSub?.cancel());
    unawaited(_guardSub?.cancel());
    unawaited(_chargeSub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.read(sensorInputServiceProvider);
    final calibration =
        ref.watch(calibrationProvider).asData?.value ?? const CalibrationData();
    final threshold = _latest?.threshold ?? calibration.effectivePunchThreshold;
    final guardOn = _latest?.isGuardOn ?? service.isGuardOn;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.bgDeep.withValues(alpha: widget.compact ? 0.94 : 0.85),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppTheme.roarCyan.withValues(alpha: 0.75),
          width: 1.2,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.show_chart_rounded,
                color: AppTheme.roarCyan,
                size: 18,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'SENSOR DEBUG',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                    fontSize: 13,
                    color: AppTheme.roarCyan,
                  ),
                ),
              ),
              _StatusPill(
                label: guardOn ? 'GUARD ON' : 'OPEN',
                color: guardOn ? AppTheme.successGreen : AppTheme.textMuted,
              ),
              if (widget.onClose != null) ...<Widget>[
                const SizedBox(width: 6),
                IconButton(
                  onPressed: widget.onClose,
                  icon: const Icon(Icons.close_rounded, size: 18),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: widget.compact ? 90 : 120,
            width: double.infinity,
            child: CustomPaint(
              painter: _AccelGraphPainter(
                samples: _magHistory.toList(growable: false),
                threshold: threshold,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: <Widget>[
              Text(
                'Mag: ${(_latest?.magnitude ?? 0).toStringAsFixed(1)} m/s²',
                style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
              ),
              Text(
                'Jerk: ${(_latest?.jerk ?? 0).toStringAsFixed(1)}',
                style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
              ),
              Text(
                'Thresh: ${threshold.toStringAsFixed(1)}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.heroOrange,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (calibration.commuteMode)
                const Text(
                  'COMMUTE',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.villainGlow,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              const Icon(Icons.mic_rounded, size: 15, color: AppTheme.roarCyan),
              const SizedBox(width: 6),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: _micLevel.clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: AppTheme.borderSubtle,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppTheme.roarCyan,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${(_micLevel * 100).round()}%',
                style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
              ),
            ],
          ),
          if (!widget.compact) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                _MiniTriggerButton(
                  label: 'Straight (Q)',
                  onTap: () => service.emitManualPunch(PunchKind.straight),
                ),
                _MiniTriggerButton(
                  label: 'Hook (W)',
                  onTap: () => service.emitManualPunch(PunchKind.hook),
                ),
                _MiniTriggerButton(
                  label: 'Upper (E)',
                  onTap: () => service.emitManualPunch(
                    PunchKind.uppercut,
                    tier: PunchTier.heavy,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          if (_events.isEmpty)
            const Text(
              'No events yet — flick phone or tap a test punch button.',
              style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final event in _events.toList().reversed.take(4))
                  Text(
                    event,
                    style: const TextStyle(
                      fontSize: 11,
                      fontFamily: 'monospace',
                      color: AppTheme.textPrimary,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _MiniTriggerButton extends StatelessWidget {
  const _MiniTriggerButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        minimumSize: const Size(0, 32),
        textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
      ),
      child: Text(label),
    );
  }
}

class _AccelGraphPainter extends CustomPainter {
  const _AccelGraphPainter({
    required this.samples,
    required this.threshold,
  });

  final List<double> samples;
  final double threshold;

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = const Color(0xFF0A0D1F);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        const Radius.circular(8),
      ),
      bgPaint,
    );

    final maxVal = math.max(32.0, threshold * 1.45);
    double yFor(double v) =>
        size.height - (v.clamp(0.0, maxVal) / maxVal) * size.height;

    // Grid lines
    final gridPaint = Paint()
      ..color = AppTheme.borderSubtle.withValues(alpha: 0.45)
      ..strokeWidth = 1;
    for (int i = 1; i <= 3; i++) {
      final y = size.height * (i / 4);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Threshold line
    final threshY = yFor(threshold);
    final threshPaint = Paint()
      ..color = AppTheme.heroOrange
      ..strokeWidth = 1.6;
    const dashW = 6.0;
    for (double x = 0; x < size.width; x += dashW * 2) {
      canvas.drawLine(
        Offset(x, threshY),
        Offset(math.min(size.width, x + dashW), threshY),
        threshPaint,
      );
    }

    if (samples.length < 2) return;

    final linePaint = Paint()
      ..color = AppTheme.roarCyan
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;

    final path = Path();
    final stepX = size.width / (SensorConfig.debugHistoryLength - 1);
    final startIdx = math.max(
      0,
      SensorConfig.debugHistoryLength - samples.length,
    );
    for (int i = 0; i < samples.length; i++) {
      final x = (startIdx + i) * stepX;
      final y = yFor(samples[i]);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, linePaint);
  }

  @override
  bool shouldRepaint(covariant _AccelGraphPainter oldDelegate) => true;
}

/// Overlay shell positioned over the active screen when toggled via title long-press.
class FloatingSensorDebugOverlay extends ConsumerWidget {
  const FloatingSensorDebugOverlay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visible = ref.watch(debugOverlayVisibleProvider);
    if (!visible) return const SizedBox.shrink();

    return Positioned(
      left: 12,
      right: 12,
      bottom: 12,
      child: SafeArea(
        top: false,
        child: Material(
          color: Colors.transparent,
          child: SensorDebugPanel(
            compact: true,
            onClose: () => ref
                .read(debugOverlayVisibleProvider.notifier)
                .setVisible(false),
          ),
        ),
      ),
    );
  }
}
