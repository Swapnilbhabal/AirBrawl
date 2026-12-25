import 'dart:async';

import 'package:airbrawl/core/config/sensor_config.dart';
import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/features/audio/audio_service.dart';
import 'package:airbrawl/features/audio/sfx_synth.dart';
import 'package:airbrawl/features/sensors/sensor_models.dart';
import 'package:airbrawl/providers/audio_providers.dart';
import 'package:airbrawl/providers/backend_providers.dart';
import 'package:airbrawl/providers/sensor_providers.dart';
import 'package:flutter/foundation.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Local device settings: fighter name, audio volumes/mute, default control
/// scheme, charge method, sensitivity, commute mode (MOTION only), and
/// reduce visual effects.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _serverUrlController = TextEditingController();
  bool _seededName = false;
  bool _seededServerUrl = false;
  bool _testingServer = false;
  String? _serverStatus;
  bool _serverStatusOk = false;
  bool _devUnlocked = kDebugMode;
  int _versionTaps = 0;

  @override
  void dispose() {
    _nameController.dispose();
    _serverUrlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final calAsync = ref.watch(calibrationProvider);
    final audioAsync = ref.watch(audioSettingsProvider);
    final audioService = ref.watch(audioServiceProvider);
    final serverOverrideAsync = ref.watch(serverUrlOverrideProvider);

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
          if (!_seededServerUrl && serverOverrideAsync.hasValue) {
            _seededServerUrl = true;
            _serverUrlController.text = serverOverrideAsync.value ?? '';
          }
          final audio = audioAsync.asData?.value ?? const AudioSettings();
          final scheme =
              cal.controlScheme ??
              (kIsWeb ? ControlScheme.keyboard : ControlScheme.touch);

          return SingleChildScrollView(
            child: Container(
              width: double.infinity,
              alignment: Alignment.topCenter,
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    // 1. Audio settings
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text(
                              'Audio',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (audioService.warningMessage !=
                                null) ...<Widget>[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppTheme.dangerRed.withValues(
                                    alpha: 0.14,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AppTheme.dangerRed.withValues(
                                      alpha: 0.6,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  audioService.warningMessage!,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Mute All Audio'),
                              value: audio.muted,
                              onChanged: (v) {
                                unawaited(
                                  ref
                                      .read(audioSettingsProvider.notifier)
                                      .updateSettings(
                                        (s) => s.copyWith(muted: v),
                                      ),
                                );
                              },
                            ),
                            Text(
                              'Master Volume: ${(audio.masterVolume * 100).round()}%',
                            ),
                            Slider(
                              value: audio.masterVolume,
                              onChanged: (v) => unawaited(
                                ref
                                    .read(audioSettingsProvider.notifier)
                                    .updateSettings(
                                      (s) => s.copyWith(masterVolume: v),
                                    ),
                              ),
                            ),
                            Text(
                              'Music Volume: ${(audio.musicVolume * 100).round()}%',
                            ),
                            Slider(
                              value: audio.musicVolume,
                              onChanged: (v) => unawaited(
                                ref
                                    .read(audioSettingsProvider.notifier)
                                    .updateSettings(
                                      (s) => s.copyWith(musicVolume: v),
                                    ),
                              ),
                            ),
                            Text(
                              'SFX Volume: ${(audio.sfxVolume * 100).round()}%',
                            ),
                            Slider(
                              value: audio.sfxVolume,
                              onChanged: (v) => unawaited(
                                ref
                                    .read(audioSettingsProvider.notifier)
                                    .updateSettings(
                                      (s) => s.copyWith(sfxVolume: v),
                                    ),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => unawaited(
                                audioService.playSfx(SfxId.hitHeavy),
                              ),
                              icon: const Icon(
                                Icons.volume_up_rounded,
                                size: 18,
                              ),
                              label: const Text('Test Punch Sound'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 2. Fighter Name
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
                              onSubmitted: _saveName,
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: ElevatedButton(
                                onPressed: () =>
                                    _saveName(_nameController.text),
                                child: const Text('Save Name'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 3. Controls & Motion Tuning
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text(
                              'Default Control Scheme',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 10),
                            SegmentedButton<ControlScheme>(
                              segments: <ButtonSegment<ControlScheme>>[
                                const ButtonSegment(
                                  value: ControlScheme.touch,
                                  label: Text('TOUCH'),
                                ),
                                const ButtonSegment(
                                  value: ControlScheme.motion,
                                  label: Text('MOTION'),
                                ),
                                if (kIsWeb)
                                  const ButtonSegment(
                                    value: ControlScheme.keyboard,
                                    label: Text('KEYS'),
                                  ),
                              ],
                              selected: <ControlScheme>{scheme},
                              onSelectionChanged: (sel) {
                                unawaited(
                                  ref
                                      .read(calibrationProvider.notifier)
                                      .updateCalibration(
                                        (c) => c.copyWith(
                                          controlScheme: sel.first,
                                        ),
                                      ),
                                );
                              },
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'ROAR BLAST Charge Method (MOTION mode)',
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
                              'Punch Sensitivity (MOTION): ${cal.sensitivity.toStringAsFixed(2)}x',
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
                              title: const Text('Commute Mode (MOTION only)'),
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
                                'Lowers particle count, fog, rain and heavy glow passes for older phones.',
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
                    if (_devUnlocked) ...<Widget>[
                      const SizedBox(height: 12),
                      _buildAdvancedServerCard(),
                    ],
                    const SizedBox(height: 12),
                    Card(
                      child: const Padding(
                        padding: EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Privacy',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppTheme.successGreen,
                              ),
                            ),
                            SizedBox(height: 6),
                            Text(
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
                    const SizedBox(height: 12),
                    Center(
                      child: GestureDetector(
                        onTap: () {
                          _versionTaps++;
                          if (!_devUnlocked && _versionTaps >= 7) {
                            setState(() => _devUnlocked = true);
                          }
                        },
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Text(
                            'AirBrawl v1.0.0',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAdvancedServerCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Advanced — Server URL',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            if (kIsWeb)
              const Text(
                'Web uses the auto-discovered Serverpod URL automatically.',
                style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
              )
            else ...<Widget>[
              const Text(
                'Leave blank to use assets/config.json. For local phone testing, enter http://<laptop-LAN-IP>:8080',
                style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _serverUrlController,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: 'http://192.168.1.42:8080',
                ),
                onSubmitted: (_) => _saveServerUrl(),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  ElevatedButton(
                    onPressed: _saveServerUrl,
                    child: const Text('Save URL'),
                  ),
                  OutlinedButton(
                    onPressed: () {
                      _serverUrlController.clear();
                      _saveServerUrl();
                    },
                    child: const Text('Use Default'),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _testingServer ? null : _testConnection,
              icon: _testingServer
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.wifi_tethering_rounded, size: 18),
              label: const Text('Test connection'),
            ),
            if (_serverStatus != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _serverStatus!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _serverStatusOk
                      ? AppTheme.successGreen
                      : AppTheme.dangerRed,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _saveServerUrl() async {
    final raw = _serverUrlController.text.trim();
    await ref
        .read(serverUrlOverrideProvider.notifier)
        .setOverride(raw.isEmpty ? null : raw);
    if (!mounted) return;
    setState(() {
      _serverStatus = raw.isEmpty
          ? 'Cleared override — using assets/config.json'
          : 'Saved Server URL: $raw';
      _serverStatusOk = true;
    });
  }

  Future<void> _testConnection() async {
    setState(() {
      _testingServer = true;
      _serverStatus = null;
    });
    try {
      final client = await ref.read(airbrawlClientProvider.future);
      final reply = await client.player.ping();
      if (!mounted) return;
      setState(() {
        _testingServer = false;
        _serverStatusOk = true;
        _serverStatus = 'OK — $reply';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _testingServer = false;
        _serverStatusOk = false;
        _serverStatus = 'Error: $e';
      });
    }
  }

  void _saveName(String raw) {
    final trimmed = raw.trim();
    final safeName = trimmed.isEmpty ? 'BLAZE' : trimmed;
    unawaited(
      ref
          .read(calibrationProvider.notifier)
          .updateCalibration((c) => c.copyWith(nickname: safeName)),
    );
    unawaited(ref.read(audioServiceProvider).playSfx(SfxId.uiConfirm));
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Saved fighter name: $safeName')));
    }
  }
}
