import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/features/sensors/sensor_debug_overlay.dart';
import 'package:airbrawl/providers/sensor_providers.dart';
import 'package:flutter/foundation.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Platform-aware Home screen. Runs 100% locally with zero blocking server calls.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final calibration = ref.watch(calibrationProvider).asData?.value;

    return Scaffold(
      body: Stack(
        children: <Widget>[
          // Neon night-city atmospheric gradient backdrop
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Color(0xFF0A0F2C),
                  AppTheme.bgDeep,
                  Color(0xFF140B29),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 28,
                  ),
                  children: <Widget>[
                    // Long-press title to toggle live Sensor Debug Overlay
                    GestureDetector(
                      onLongPress: () => ref
                          .read(debugOverlayVisibleProvider.notifier)
                          .toggle(),
                      child: Column(
                        children: <Widget>[
                          Text(
                            'AIRBRAWL',
                            style: AppTheme.displayTitle(
                              size: 40,
                              color: AppTheme.heroOrange,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'SUPERPOWERS IN YOUR POCKET',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2.0,
                              color: AppTheme.roarCyan,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Long-press title for live Sensor Debug',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),

                    // Direct Phase 1 entry point
                    _ModeTile(
                      title: 'Sensor Lab',
                      subtitle:
                          'Calibration, live accel graph, mic meter & haptics',
                      icon: Icons.sensors_rounded,
                      accent: AppTheme.roarCyan,
                      badge: 'LIVE',
                      onTap: () => context.push('/sensor-lab'),
                    ),
                    const SizedBox(height: 12),

                    if (!kIsWeb) ...<Widget>[
                      _ModeTile(
                        title: 'Solo Ghost Fight',
                        subtitle: 'Phone-only boxing vs Bot or Ghost',
                        icon: Icons.sports_mma_rounded,
                        accent: AppTheme.heroOrange,
                        badge: 'PHASE 2',
                        onTap: () => context.push('/solo'),
                      ),
                      const SizedBox(height: 12),
                      _ModeTile(
                        title: 'Join Arena as Player',
                        subtitle: 'Use this phone as a wireless controller',
                        icon: Icons.gamepad_rounded,
                        accent: AppTheme.villainPurple,
                        badge: 'PHASE 4A',
                        onTap: () => context.push('/join'),
                      ),
                      const SizedBox(height: 12),
                      _ModeTile(
                        title: 'Calibrate',
                        subtitle: calibration?.hasPunchTemplates == true
                            ? '3 punch templates saved'
                            : 'Personalize straight, hook & uppercut',
                        icon: Icons.tune_rounded,
                        accent: AppTheme.successGreen,
                        onTap: () => context.push('/calibrate'),
                      ),
                    ] else ...<Widget>[
                      _ModeTile(
                        title: 'Host Arena',
                        subtitle: 'Big-screen ring display + QR join code',
                        icon: Icons.tv_rounded,
                        accent: AppTheme.heroOrange,
                        badge: 'PHASE 4A',
                        onTap: () => context.push('/arena'),
                      ),
                      const SizedBox(height: 12),
                      _ModeTile(
                        title: 'Join as Spectator',
                        subtitle: 'Pick a fighter & shout to fuel ROAR BLAST',
                        icon: Icons.campaign_rounded,
                        accent: AppTheme.villainPurple,
                        badge: 'PHASE 4B',
                        onTap: () => context.push('/join'),
                      ),
                    ],
                    const SizedBox(height: 12),
                    _ModeTile(
                      title: 'Leaderboard',
                      subtitle: 'Top fighters & recorded ghosts',
                      icon: Icons.leaderboard_rounded,
                      accent: AppTheme.heroGlow,
                      badge: 'PHASE 3',
                      onTap: () => context.push('/leaderboard'),
                    ),
                    const SizedBox(height: 12),
                    _ModeTile(
                      title: 'Settings',
                      subtitle:
                          'Charge: ${calibration?.chargeMethod.name ?? 'scream'} • '
                          'Commute: ${calibration?.commuteMode == true ? 'ON' : 'OFF'}',
                      icon: Icons.settings_rounded,
                      accent: AppTheme.textMuted,
                      onTap: () => context.push('/settings'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const FloatingSensorDebugOverlay(),
        ],
      ),
    );
  }
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.onTap,
    this.badge,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.bgCard,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: accent.withValues(alpha: 0.45),
              width: 1.2,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: accent, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (badge != null) ...<Widget>[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              badge!,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: accent,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: accent.withValues(alpha: 0.8),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
