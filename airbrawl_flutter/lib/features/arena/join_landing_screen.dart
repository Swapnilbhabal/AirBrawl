import 'package:airbrawl/core/router/app_router.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Dedicated QR / mobile join landing route (`/join?code=ABCD`).
///
/// Lets players who scan the Arena Host QR code choose between:
/// - **JOIN AS FIGHTER** → `/fight?code=ABCD` ([ControllerScreen])
/// - **JOIN AS CROWD** → `/crowd?code=ABCD` ([CrowdRoarScreen])
///
/// Preserves existing Serverpod room registration, P1/P2 slot validation, and
/// direct `/fight` and `/crowd` routes.
class JoinLandingScreen extends StatefulWidget {
  const JoinLandingScreen({super.key, this.initialCode});

  final String? initialCode;

  @override
  State<JoinLandingScreen> createState() => _JoinLandingScreenState();
}

class _JoinLandingScreenState extends State<JoinLandingScreen> {
  final TextEditingController _codeCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final initial = widget.initialCode?.trim().toUpperCase() ?? '';
    if (initial.isNotEmpty) {
      _codeCtrl.text = initial;
    }
  }

  @override
  void didUpdateWidget(covariant JoinLandingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.initialCode?.trim().toUpperCase() ?? '';
    if (next.isNotEmpty && next != _codeCtrl.text) {
      _codeCtrl.text = next;
    }
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  String _targetRoute(String basePath) {
    final code = _codeCtrl.text.trim().toUpperCase();
    if (code.isEmpty) return basePath;
    return Uri(
      path: basePath,
      queryParameters: <String, String>{'code': code},
    ).toString();
  }

  void _openFighter() {
    context.push(_targetRoute(AppRoutes.fight));
  }

  void _openCrowd() {
    context.push(_targetRoute(AppRoutes.crowd));
  }

  @override
  Widget build(BuildContext context) {
    final currentCode = _codeCtrl.text.trim().toUpperCase();

    return Scaffold(
      appBar: AppBar(title: const Text('JOIN ARENA')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Icon(Icons.qr_code_2_rounded, size: 56),
                const SizedBox(height: 12),
                Text(
                  currentCode.isNotEmpty
                      ? 'ROOM $currentCode'
                      : 'ENTER ROOM CODE',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 4,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Choose how you want to join this battle.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: Colors.white70),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _codeCtrl,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 4,
                  textAlign: TextAlign.center,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Room Code',
                    border: OutlineInputBorder(),
                    hintText: 'ABCD',
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: _openFighter,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  icon: const Icon(Icons.sports_mma_rounded),
                  label: const Text(
                    'JOIN AS FIGHTER',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Control P1 (BLAZE) or P2 (VOLTAGE) in the ring.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Colors.white60),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _openCrowd,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  icon: const Icon(Icons.campaign_rounded),
                  label: const Text(
                    'JOIN AS CROWD',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Cheer and power up your fighter’s ROAR BLAST.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Colors.white60),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
