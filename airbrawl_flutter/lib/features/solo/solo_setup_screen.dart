import 'dart:async';

import 'package:airbrawl/core/config/controls_config.dart';
import 'package:airbrawl/core/config/demo_config.dart';
import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/features/audio/sfx_synth.dart';
import 'package:airbrawl/features/engine/core/engine_models.dart';
import 'package:airbrawl/features/sensors/sensor_models.dart';
import 'package:airbrawl/providers/audio_providers.dart';
import 'package:airbrawl/providers/sensor_providers.dart';
import 'package:airbrawl/widgets/keycap_hint.dart';
import 'package:flutter/foundation.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Arguments passed from Practice Setup into the landscape Fight screen.
class PracticeFightConfig {
  const PracticeFightConfig({
    required this.difficulty,
    required this.quickMatch,
    required this.playerName,
    required this.controlScheme,
  });

  final BotDifficulty difficulty;
  final bool quickMatch;
  final String playerName;
  final ControlScheme controlScheme;
}

/// Offline Practice mode setup screen.
/// Enforces strictly ONE control scheme at a time (TOUCH, MOTION, or KEYBOARD).
class SoloSetupScreen extends ConsumerStatefulWidget {
  const SoloSetupScreen({super.key});

  @override
  ConsumerState<SoloSetupScreen> createState() => _SoloSetupScreenState();
}

class _SoloSetupScreenState extends ConsumerState<SoloSetupScreen> {
  BotDifficulty _difficulty = BotDifficulty.medium;
  bool _quickMatch = DemoConfig.quickMatch;
  ControlScheme? _selectedScheme;

  ControlScheme _effectiveScheme(CalibrationData? cal) {
    if (_selectedScheme != null) return _selectedScheme!;
    if (cal?.controlScheme != null) {
      if (kIsWeb && cal!.controlScheme == ControlScheme.motion) {
        return ControlScheme.keyboard;
      }
      return cal!.controlScheme!;
    }
    return kIsWeb ? ControlScheme.keyboard : ControlScheme.touch;
  }

  void _pickScheme(ControlScheme scheme) {
    unawaited(ref.read(audioServiceProvider).playSfx(SfxId.uiClick));
    if (kIsWeb && scheme == ControlScheme.motion) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Motion sensors require a real phone — switched to TOUCH.',
          ),
        ),
      );
      setState(() => _selectedScheme = ControlScheme.touch);
      return;
    }
    setState(() => _selectedScheme = scheme);
    unawaited(
      ref
          .read(calibrationProvider.notifier)
          .updateCalibration((c) => c.copyWith(controlScheme: scheme)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cal = ref.watch(calibrationProvider).asData?.value;
    final playerName = cal?.nickname ?? 'BLAZE';
    final scheme = _effectiveScheme(cal);
    final needsCalibration =
        scheme == ControlScheme.motion && !(cal?.hasPunchTemplates ?? false);

    return Scaffold(
      appBar: AppBar(title: const Text('PRACTICE')),
      body: SingleChildScrollView(
        child: Container(
          width: double.infinity,
          alignment: Alignment.topCenter,
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // 1. Prominent Control Scheme Switch (ONE active at a time)
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(
                      color: AppTheme.roarCyan,
                      width: 1.5,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'Control Scheme (one active at a time)',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        SegmentedButton<ControlScheme>(
                          segments: <ButtonSegment<ControlScheme>>[
                            const ButtonSegment(
                              value: ControlScheme.touch,
                              label: Text('TOUCH'),
                              icon: Icon(Icons.touch_app_rounded, size: 16),
                            ),
                            const ButtonSegment(
                              value: ControlScheme.motion,
                              label: Text('MOTION'),
                              icon: Icon(Icons.sensors_rounded, size: 16),
                            ),
                            if (kIsWeb)
                              const ButtonSegment(
                                value: ControlScheme.keyboard,
                                label: Text('KEYS'),
                                icon: Icon(Icons.keyboard_rounded, size: 16),
                              ),
                          ],
                          selected: <ControlScheme>{scheme},
                          onSelectionChanged: (sel) => _pickScheme(sel.first),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          switch (scheme) {
                            ControlScheme.touch =>
                              'Big thumb buttons on screen. Motion sensors & mic stay completely OFF.',
                            ControlScheme.motion =>
                              'Flick phone to punch, hold still to guard, shout/blow for ROAR. No clutter buttons.',
                            ControlScheme.keyboard =>
                              ControlsConfig.player1Summary,
                          },
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted,
                          ),
                        ),
                        if (kIsWeb &&
                            scheme == ControlScheme.keyboard) ...<Widget>[
                          const SizedBox(height: 8),
                          const ControlsLegendStrip(
                            showPlayer2: false,
                            compact: true,
                          ),
                        ],
                        if (needsCalibration) ...<Widget>[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppTheme.heroOrange.withValues(
                                alpha: 0.14,
                              ),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppTheme.heroOrange.withValues(
                                  alpha: 0.7,
                                ),
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                const Icon(
                                  Icons.tune_rounded,
                                  color: AppTheme.heroOrange,
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Text(
                                    'Not calibrated yet — axis fallback will be used.',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => context.push('/lab'),
                                  child: const Text('CALIBRATE NOW'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // 2. Sparring Bot opponent card
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(
                      color: AppTheme.heroOrange,
                      width: 1.4,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Row(
                          children: <Widget>[
                            Icon(
                              Icons.smart_toy_rounded,
                              color: AppTheme.heroOrange,
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Sparring Bot (VOLTAGE)',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Chip(
                              label: Text('OFFLINE'),
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SegmentedButton<BotDifficulty>(
                          segments: const <ButtonSegment<BotDifficulty>>[
                            ButtonSegment(
                              value: BotDifficulty.easy,
                              label: Text('Easy'),
                            ),
                            ButtonSegment(
                              value: BotDifficulty.medium,
                              label: Text('Medium'),
                            ),
                            ButtonSegment(
                              value: BotDifficulty.hard,
                              label: Text('Hard'),
                            ),
                          ],
                          selected: <BotDifficulty>{_difficulty},
                          onSelectionChanged: (sel) =>
                              setState(() => _difficulty = sel.first),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // 3. Disabled Rival Replay option (stretch)
                Opacity(
                  opacity: 0.56,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.auto_awesome_rounded,
                            color: AppTheme.villainGlow,
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Rival Replay',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'Battle recorded real players (optional stretch mode).',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // 4. Match Format
                Card(
                  child: SwitchListTile(
                    title: const Text('Quick Match'),
                    subtitle: Text(
                      _quickMatch
                          ? '1 round × ${DemoConfig.quickMatchDurationSeconds}s'
                          : 'Best of 3 rounds × 40s',
                      style: const TextStyle(fontSize: 12),
                    ),
                    value: _quickMatch,
                    onChanged: (v) => setState(() => _quickMatch = v),
                  ),
                ),
                const SizedBox(height: 20),

                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.8,
                    ),
                  ),
                  onPressed: () {
                    unawaited(
                      ref.read(audioServiceProvider).playSfx(SfxId.uiConfirm),
                    );
                    context.push(
                      '/practice/fight',
                      extra: PracticeFightConfig(
                        difficulty: _difficulty,
                        quickMatch: _quickMatch,
                        playerName: playerName.toUpperCase(),
                        controlScheme: scheme,
                      ),
                    );
                  },
                  icon: const Icon(Icons.sports_mma_rounded),
                  label: const Text('FIGHT!'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
