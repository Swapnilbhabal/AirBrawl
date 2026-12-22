import 'package:airbrawl/core/theme/app_theme.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Shown BEFORE requesting the system microphone permission so users know
/// exactly why AirBrawl asks for it and what data stays on the device.
Future<bool> showMicPermissionRationaleDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppTheme.bgCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppTheme.roarCyan, width: 1.4),
      ),
      title: const Row(
        children: <Widget>[
          Icon(Icons.mic_rounded, color: AppTheme.roarCyan),
          SizedBox(width: 10),
          Expanded(child: Text('Microphone Access')),
        ],
      ),
      content: const Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'AirBrawl uses your microphone ONLY to measure loudness while you shout or blow to charge ROAR BLAST.',
          ),
          SizedBox(height: 12),
          Text(
            'Privacy guarantee:',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: AppTheme.successGreen,
            ),
          ),
          SizedBox(height: 6),
          Text('• Zero audio is recorded or saved to your phone.'),
          Text('• Zero audio is uploaded to any server.'),
          Text('• Only a single loudness number (0–1) leaves your device.'),
          SizedBox(height: 12),
          Text(
            'You can also skip this and use the on-screen Hold to Charge button.',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Use Hold Button'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Continue'),
        ),
      ],
    ),
  );
  return result == true;
}

/// Reusable card shown when microphone permission is denied or unavailable.
class MicPermissionDeniedBanner extends StatelessWidget {
  const MicPermissionDeniedBanner({
    super.key,
    required this.permanentlyDenied,
    required this.onOpenSettings,
    required this.onUseHoldFallback,
  });

  final bool permanentlyDenied;
  final VoidCallback onOpenSettings;
  final VoidCallback onUseHoldFallback;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.dangerRed.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.dangerRed.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Row(
            children: <Widget>[
              Icon(Icons.mic_off_rounded, color: AppTheme.dangerRed, size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Microphone disabled — fallback active',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            permanentlyDenied
                ? 'Microphone permission was permanently denied. Enable it in System Settings to shout/blow, or use Hold to Charge.'
                : 'Allow microphone access to charge ROAR BLAST with your voice, or use Hold to Charge instead.',
            style: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              if (permanentlyDenied)
                OutlinedButton.icon(
                  onPressed: onOpenSettings,
                  icon: const Icon(Icons.settings_rounded, size: 18),
                  label: const Text('Open Settings'),
                ),
              TextButton.icon(
                onPressed: onUseHoldFallback,
                icon: const Icon(Icons.touch_app_rounded, size: 18),
                label: const Text('Use Hold Button'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
