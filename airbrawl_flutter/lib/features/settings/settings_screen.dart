import 'dart:async';

import 'package:airbrawl/core/config/sensor_config.dart';
import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/features/sensors/sensor_models.dart';
import 'package:airbrawl/providers/sensor_providers.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Local device settings (nickname, charge method, sensitivity, commute mode,
/// reduce effects). Persisted via `shared_preferences` with no server needed.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final TextEditingController _nameController = TextEditingController();
  bool _seededName = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final calAsync = ref.watch(calibrationProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('SETTINGS')),
      body: calAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error loading settings: $e')),
        data: (cal) {
          if (!_seededName) {
            _seededName = true;
            _nameController.text = cal.nickname;
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'Fighter Name',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _nameController,
                        maxLength: 20,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          hintText: 'Enter nickname',
                        ),
                        onSubmitted: (value) => _saveName(value),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: ElevatedButton(
                          onPressed: () => _saveName(_nameController.text),
                          child: const Text('Save Name'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'ROAR BLAST Charge Method',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 10),
                      SegmentedButton<ChargeMethod>(
                        segments: const <ButtonSegment<ChargeMethod>>[
                          ButtonSegment(
                            value: ChargeMethod.scream,
                            label: Text('Scream'),
                          ),
                          ButtonSegment(
                            value: ChargeMethod.blow,
                            label: Text('Blow'),
                          ),
                          ButtonSegment(
                            value: ChargeMethod.holdButton,
                            label: Text('Hold'),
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
                      const SizedBox(height: 16),
                      Text(
                        'Punch Sensitivity: ${cal.sensitivity.toStringAsFixed(2)}x',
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
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Commute Mode'),
                        subtitle: const Text(
                          'Higher punch threshold & minimum flick duration for noisy travel.',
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
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Reduce Visual Effects'),
                        subtitle: const Text(
                          'Lowers particle count and heavy glow passes for older phones.',
                        ),
                        value: cal.reduceEffects,
                        onChanged: (value) {
                          unawaited(
                            ref
                                .read(calibrationProvider.notifier)
                                .updateCalibration(
                                  (c) => c.copyWith(reduceEffects: value),
                                ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'Privacy',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.successGreen,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'No raw sensor streams, no audio recordings, and no location data are stored or uploaded. Only numeric levels and discrete events leave your device.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _saveName(String raw) {
    final trimmed = raw.trim();
    final safeName = trimmed.isEmpty ? 'Fighter' : trimmed;
    unawaited(
      ref
          .read(calibrationProvider.notifier)
          .updateCalibration((c) => c.copyWith(nickname: safeName)),
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved fighter name: $safeName')),
      );
    }
  }
}
