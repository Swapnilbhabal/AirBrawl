import 'dart:async';

import 'package:airbrawl/core/config/controls_config.dart';
import 'package:airbrawl/core/config/sensor_config.dart';
import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/features/sensors/mic_level_interface.dart';
import 'package:airbrawl/features/sensors/permission_rationale_dialog.dart';
import 'package:airbrawl/features/sensors/sensor_debug_overlay.dart';
import 'package:airbrawl/features/sensors/sensor_input_service.dart';
import 'package:airbrawl/features/sensors/sensor_models.dart';
import 'package:airbrawl/features/sensors/sensor_processor.dart';
import 'package:airbrawl/providers/sensor_providers.dart';
import 'package:flutter/foundation.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Combined Sensor Lab & Calibration screen for Phase 1 (F1).
/// Works completely offline with no server connection required.
class CalibrationScreen extends ConsumerStatefulWidget {
  const CalibrationScreen({super.key});

  @override
  ConsumerState<CalibrationScreen> createState() => _CalibrationScreenState();
}

class _CalibrationScreenState extends ConsumerState<CalibrationScreen> {
  final FocusNode _keyboardFocus = FocusNode();

  StreamSubscription<PunchEvent>? _punchSub;
  StreamSubscription<double>? _chargeSub;

  bool _calibratingNoise = false;
  bool _calibratingMicAmbient = false;
  bool _calibratingMicBlow = false;
  PunchKind? _trainingKind;
  final List<Vec3> _trainingReps = <Vec3>[];

  MicPermissionState _micPermission = MicPermissionState.unknown;
  double _liveMic = 0.0;
  bool _holdCharging = false;
  Timer? _holdChargeTimer;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    final service = ref.read(sensorInputServiceProvider);
    service.startMotion();
    _micPermission = service.micStatus;
    unawaited(_refreshMicStatus());

    _punchSub = service.punchStream.listen((punch) {
      final kind = _trainingKind;
      if (kind == null || punch.isManual || !mounted) return;
      _recordTemplateRep(kind, punch.direction);
    });

    _chargeSub = service.chargeStream.listen((level) {
      if (!mounted) return;
      setState(() => _liveMic = level);
    });
  }

  Future<void> _refreshMicStatus() async {
    final service = ref.read(sensorInputServiceProvider);
    final status = await service.checkMicPermission();
    if (!mounted) return;
    setState(() => _micPermission = status);
  }

  void _recordTemplateRep(PunchKind kind, Vec3 direction) {
    setState(() {
      _trainingReps.add(direction.normalized());
    });
    if (_trainingReps.length >= SensorConfig.templateRepsPerKind) {
      final mean = SensorProcessor.computeTemplateMean(_trainingReps);
      _trainingKind = null;
      _trainingReps.clear();
      unawaited(
        ref.read(calibrationProvider.notifier).saveTemplate(kind, mean),
      );
      if (mounted) {
        setState(() {
          _statusMessage =
              'Saved ${kind.name.toUpperCase()} template (${SensorConfig.templateRepsPerKind} reps).';
        });
      }
    }
  }

  Future<void> _runNoiseCalibration() async {
    setState(() {
      _calibratingNoise = true;
      _statusMessage = 'Hold phone still for 2 seconds...';
    });
    try {
      final service = ref.read(sensorInputServiceProvider);
      final rms = await service.measureNoiseBaseline();
      await ref
          .read(calibrationProvider.notifier)
          .updateCalibration((c) => c.copyWith(noiseBaselineRms: rms));
      if (!mounted) return;
      setState(() {
        _statusMessage =
            'Baseline noise saved: ${rms.toStringAsFixed(2)} m/s² RMS.';
      });
    } finally {
      if (mounted) {
        setState(() => _calibratingNoise = false);
      }
    }
  }

  void _startTemplateWizard(PunchKind kind) {
    setState(() {
      _trainingKind = kind;
      _trainingReps.clear();
      _statusMessage =
          'Throw ${SensorConfig.templateRepsPerKind} ${kind.name.toUpperCase()} punches with your phone.';
    });
  }

  Future<bool> _ensureMicStarted() async {
    final service = ref.read(sensorInputServiceProvider);
    if (service.isMicListening) return true;

    final current = await service.checkMicPermission();
    if (current == MicPermissionState.granted) {
      final started = await service.startMic();
      if (mounted) setState(() => _micPermission = started);
      return started == MicPermissionState.granted;
    }

    if (!mounted) return false;
    final userAgreed = await showMicPermissionRationaleDialog(context);
    if (!userAgreed) {
      await ref
          .read(calibrationProvider.notifier)
          .updateCalibration(
            (c) => c.copyWith(chargeMethod: ChargeMethod.holdButton),
          );
      return false;
    }

    final requested = await service.requestMicPermission();
    if (mounted) setState(() => _micPermission = requested);
    if (requested != MicPermissionState.granted) return false;

    final started = await service.startMic();
    if (mounted) setState(() => _micPermission = started);
    return started == MicPermissionState.granted;
  }

  Future<void> _calibrateMicAmbient() async {
    final ready = await _ensureMicStarted();
    if (!ready || !mounted) return;
    setState(() {
      _calibratingMicAmbient = true;
      _statusMessage = 'Stay quiet for 1 second (ambient noise)...';
    });
    try {
      final ambient = await ref
          .read(sensorInputServiceProvider)
          .measureMicAmbient();
      await ref
          .read(calibrationProvider.notifier)
          .updateCalibration((c) => c.copyWith(micAmbient: ambient));
      if (!mounted) return;
      setState(() {
        _statusMessage =
            'Ambient mic level saved: ${(ambient * 100).toStringAsFixed(1)}%.';
      });
    } finally {
      if (mounted) setState(() => _calibratingMicAmbient = false);
    }
  }

  Future<void> _calibrateMicBlow() async {
    final ready = await _ensureMicStarted();
    if (!ready || !mounted) return;
    setState(() {
      _calibratingMicBlow = true;
      _statusMessage = 'Shout or blow as loud as you can for 3 seconds!';
    });
    try {
      final shoutMax = await ref
          .read(sensorInputServiceProvider)
          .measureMicBlowMax(duration: const Duration(seconds: 3));
      await ref
          .read(calibrationProvider.notifier)
          .updateCalibration((c) => c.copyWith(micBlowMax: shoutMax));
      if (!mounted) return;
      setState(() {
        _statusMessage = shoutMax <= 0.02
            ? "We can't hear you — check the microphone permission."
            : 'Shout test saved: ${(shoutMax * 100).toStringAsFixed(0)}%.';
      });
    } finally {
      if (mounted) setState(() => _calibratingMicBlow = false);
    }
  }

  void _setHoldCharge(bool active) {
    if (_holdCharging == active) return;
    final service = ref.read(sensorInputServiceProvider);
    setState(() => _holdCharging = active);
    _holdChargeTimer?.cancel();
    if (active) {
      double value = 0.25;
      service.setManualCharge(value);
      _holdChargeTimer = Timer.periodic(
        const Duration(milliseconds: 50),
        (_) {
          value = (value + 0.06).clamp(0.0, 1.0);
          service.setManualCharge(value);
        },
      );
    } else {
      service.setManualCharge(0.0);
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    final service = ref.read(sensorInputServiceProvider);
    final key = event.logicalKey;
    if (event is KeyDownEvent) {
      if (key == LogicalKeyboardKey.keyQ) {
        service.emitManualPunch(PunchKind.straight);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyW) {
        service.emitManualPunch(PunchKind.hook);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyE) {
        service.emitManualPunch(PunchKind.uppercut, tier: PunchTier.heavy);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyS) {
        service.setManualGuard(true);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyR) {
        _setHoldCharge(true);
        return KeyEventResult.handled;
      }
    } else if (event is KeyUpEvent) {
      if (key == LogicalKeyboardKey.keyS) {
        service.setManualGuard(false);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyR) {
        _setHoldCharge(false);
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    _holdChargeTimer?.cancel();
    _keyboardFocus.dispose();
    unawaited(_punchSub?.cancel());
    unawaited(_chargeSub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final calibrationAsync = ref.watch(calibrationProvider);
    final service = ref.read(sensorInputServiceProvider);

    return Focus(
      focusNode: _keyboardFocus,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('TRAINING LAB'),
          actions: <Widget>[
            IconButton(
              tooltip: 'Reset calibration',
              onPressed: () async {
                await ref.read(calibrationProvider.notifier).resetAll();
                if (!mounted) return;
                setState(
                  () => _statusMessage = 'Calibration reset to defaults.',
                );
              },
              icon: const Icon(Icons.restart_alt_rounded),
            ),
          ],
        ),
        body: calibrationAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(
                    Icons.error_outline_rounded,
                    color: AppTheme.dangerRed,
                    size: 40,
                  ),
                  const SizedBox(height: 12),
                  Text('Failed to load calibration: $error'),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () => ref.invalidate(calibrationProvider),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
          data: (cal) => ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              if (_statusMessage != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.roarCyan.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppTheme.roarCyan.withValues(alpha: 0.6),
                      ),
                    ),
                    child: Text(
                      _statusMessage!,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),

              // Live Debug Graph
              const SensorDebugPanel(),
              const SizedBox(height: 14),

              if (kIsWeb ||
                  service.motionStatus == MotionSensorStatus.unavailable)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.villainPurple.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppTheme.villainPurple.withValues(alpha: 0.6),
                      ),
                    ),
                    child: const Text(
                      'Hardware motion sensor unavailable on this device/browser. '
                      'Use the test buttons or keyboard: ${ControlsConfig.player1Summary}.',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                ),

              // 1. Noise Calibration & Commute Mode
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        '1. Noise Calibration',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Baseline RMS: ${cal.noiseBaselineRms.toStringAsFixed(2)} m/s² • '
                        'Trigger threshold: ${cal.effectivePunchThreshold.toStringAsFixed(1)} m/s²',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.textMuted,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _calibratingNoise
                                  ? null
                                  : _runNoiseCalibration,
                              icon: _calibratingNoise
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.black,
                                      ),
                                    )
                                  : const Icon(Icons.vibration_rounded),
                              label: Text(
                                _calibratingNoise
                                    ? 'Measuring...'
                                    : 'Measure 2s Noise',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Commute Mode'),
                        subtitle: const Text(
                          'Higher punch threshold & minimum flick duration for trains/buses.',
                          style: TextStyle(fontSize: 12),
                        ),
                        value: cal.commuteMode,
                        onChanged: (value) {
                          unawaited(
                            ref
                                .read(calibrationProvider.notifier)
                                .updateCalibration(
                                  (c) => c.copyWith(commuteMode: value),
                                ),
                          );
                        },
                      ),
                      Text(
                        'Sensitivity: ${cal.sensitivity.toStringAsFixed(2)}x',
                        style: const TextStyle(fontSize: 13),
                      ),
                      Slider(
                        min: SensorConfig.minSensitivity,
                        max: SensorConfig.maxSensitivity,
                        value: cal.sensitivity,
                        onChanged: (value) {
                          unawaited(
                            ref
                                .read(calibrationProvider.notifier)
                                .updateCalibration(
                                  (c) => c.copyWith(sensitivity: value),
                                ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 2. Punch Template Matching
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const Expanded(
                            child: Text(
                              '2. Punch Templates (3 reps each)',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => ref
                                .read(calibrationProvider.notifier)
                                .resetTemplates(),
                            child: const Text('Clear'),
                          ),
                        ],
                      ),
                      const Text(
                        'Uses cosine similarity to recognize your style. Falls back to axis detection if uncalibrated.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final kind in PunchKind.values)
                        _TemplateRow(
                          kind: kind,
                          calibrated: cal.punchTemplates.containsKey(kind),
                          trainingActive: _trainingKind == kind,
                          repsDone: _trainingKind == kind
                              ? _trainingReps.length
                              : 0,
                          onTrain: () => _startTemplateWizard(kind),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 3. Microphone & Charge Fallback
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        '3. ROAR BLAST Microphone',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Ambient: ${(cal.micAmbient * 100).toStringAsFixed(0)}% • '
                        'Peak: ${(cal.micBlowMax * 100).toStringAsFixed(0)}%',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.textMuted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_micPermission == MicPermissionState.denied ||
                          _micPermission ==
                              MicPermissionState.permanentlyDenied)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: MicPermissionDeniedBanner(
                            permanentlyDenied:
                                _micPermission ==
                                MicPermissionState.permanentlyDenied,
                            onOpenSettings: () => service.openMicSettings(),
                            onUseHoldFallback: () => ref
                                .read(calibrationProvider.notifier)
                                .updateCalibration(
                                  (c) => c.copyWith(
                                    chargeMethod: ChargeMethod.holdButton,
                                  ),
                                ),
                          ),
                        ),
                      SegmentedButton<ChargeMethod>(
                        segments: const <ButtonSegment<ChargeMethod>>[
                          ButtonSegment(
                            value: ChargeMethod.scream,
                            label: Text('Scream'),
                            icon: Icon(Icons.campaign_rounded, size: 16),
                          ),
                          ButtonSegment(
                            value: ChargeMethod.blow,
                            label: Text('Blow'),
                            icon: Icon(Icons.air_rounded, size: 16),
                          ),
                          ButtonSegment(
                            value: ChargeMethod.holdButton,
                            label: Text('Hold'),
                            icon: Icon(Icons.touch_app_rounded, size: 16),
                          ),
                        ],
                        selected: <ChargeMethod>{cal.chargeMethod},
                        onSelectionChanged: (selection) {
                          unawaited(
                            ref
                                .read(calibrationProvider.notifier)
                                .updateCalibration(
                                  (c) => c.copyWith(
                                    chargeMethod: selection.first,
                                  ),
                                ),
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          OutlinedButton.icon(
                            onPressed: _calibratingMicAmbient
                                ? null
                                : _calibrateMicAmbient,
                            icon: const Icon(Icons.hearing_rounded, size: 18),
                            label: Text(
                              _calibratingMicAmbient
                                  ? 'Listening...'
                                  : 'Calibrate Ambient (1s)',
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _calibratingMicBlow
                                ? null
                                : _calibrateMicBlow,
                            icon: const Icon(Icons.campaign_rounded, size: 18),
                            label: Text(
                              _calibratingMicBlow
                                  ? 'Shout or blow now (3s)...'
                                  : 'Shout Test (3s)',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: _liveMic.clamp(0.0, 1.0),
                          minHeight: 14,
                          backgroundColor: AppTheme.borderSubtle,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppTheme.roarCyan,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      GestureDetector(
                        onTapDown: (_) => _setHoldCharge(true),
                        onTapUp: (_) => _setHoldCharge(false),
                        onTapCancel: () => _setHoldCharge(false),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _holdCharging
                                ? AppTheme.roarCyan
                                : AppTheme.roarCyan.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.roarCyan),
                          ),
                          child: Text(
                            _holdCharging
                                ? 'CHARGING ROAR...'
                                : 'HOLD TO TEST CHARGE (or hold R)',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.0,
                              color: _holdCharging
                                  ? Colors.black
                                  : AppTheme.roarCyan,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 4. Haptics tester
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        '4. Haptics Check',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          OutlinedButton(
                            onPressed: () =>
                                service.haptics.punchSent(PunchTier.heavy),
                            child: const Text('Punch'),
                          ),
                          OutlinedButton(
                            onPressed: () =>
                                service.haptics.hitReceived(heavy: true),
                            child: const Text('Hit'),
                          ),
                          OutlinedButton(
                            onPressed: () => service.haptics.chargeRising(0.85),
                            child: const Text('Charge'),
                          ),
                          OutlinedButton(
                            onPressed: () => service.haptics.blast(),
                            child: const Text('Blast'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _TemplateRow extends StatelessWidget {
  const _TemplateRow({
    required this.kind,
    required this.calibrated,
    required this.trainingActive,
    required this.repsDone,
    required this.onTrain,
  });

  final PunchKind kind;
  final bool calibrated;
  final bool trainingActive;
  final int repsDone;
  final VoidCallback onTrain;

  @override
  Widget build(BuildContext context) {
    final label = switch (kind) {
      PunchKind.straight => 'Straight (forward jab)',
      PunchKind.hook => 'Hook (side swing)',
      PunchKind.uppercut => 'Uppercut (upward flick)',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: <Widget>[
          Icon(
            calibrated
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            color: calibrated ? AppTheme.successGreen : AppTheme.textMuted,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (trainingActive)
                  Text(
                    'Captured $repsDone / ${SensorConfig.templateRepsPerKind} — punch now!',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.heroOrange,
                    ),
                  ),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: onTrain,
            child: Text(trainingActive ? 'Recording' : 'Record 3'),
          ),
        ],
      ),
    );
  }
}
