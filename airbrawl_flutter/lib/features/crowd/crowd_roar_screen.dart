import 'dart:async';

import 'package:airbrawl/core/config/roar_blast_config.dart';
import 'package:airbrawl/features/sensors/mic_level_interface.dart';
import 'package:airbrawl/features/sensors/permission_rationale_dialog.dart';
import 'package:airbrawl/features/sensors/sensor_input_service.dart';
import 'package:airbrawl/providers/backend_providers.dart';
import 'package:airbrawl/providers/sensor_providers.dart';
import 'package:airbrawl_client/airbrawl_client.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Spectator Crowd Roar page (`/crowd` and `/#/join?code=ABCD`).
/// Sends numeric loudness levels (0..1) ~10 times/s over Serverpod `roomChannel`.
/// Zero audio leaves the device. Includes a CHEER tap-button fallback.
class CrowdRoarScreen extends ConsumerStatefulWidget {
  const CrowdRoarScreen({super.key, this.initialCode});

  final String? initialCode;

  @override
  ConsumerState<CrowdRoarScreen> createState() => _CrowdRoarScreenState();
}

class _CrowdRoarScreenState extends ConsumerState<CrowdRoarScreen> {
  final TextEditingController _codeCtrl = TextEditingController();
  final TextEditingController _nameCtrl = TextEditingController();

  late final SensorInputService _sensors;
  SupportedSide _side = SupportedSide.left;

  bool _joined = false;
  bool _joining = false;
  String? _error;
  String _roomCode = '';
  bool _micActive = false;
  bool _micDenied = false;
  double _liveLevel = 0.0;
  double _cheerBoost = 0.0;
  int _seq = 0;

  StreamController<RoomMessage>? _outbound;
  StreamSubscription<RoomMessage>? _inboundSub;
  StreamSubscription<double>? _micSub;
  Timer? _sendTimer;

  @override
  void initState() {
    super.initState();
    _sensors = ref.read(sensorInputServiceProvider);
    if (widget.initialCode != null) {
      _codeCtrl.text = widget.initialCode!.trim().toUpperCase();
    }
    final savedName = ref.read(calibrationProvider).asData?.value.nickname;
    _nameCtrl.text = (savedName == null || savedName.trim().isEmpty)
        ? 'Fan'
        : savedName;
  }

  Future<void> _join() async {
    final code = _codeCtrl.text.trim().toUpperCase();
    if (code.length != 4) {
      setState(() => _error = 'Enter a 4-character room code.');
      return;
    }
    setState(() {
      _joining = true;
      _error = null;
    });
    try {
      final client = await ref.read(airbrawlClientProvider.future);
      final name = _nameCtrl.text.trim().isEmpty
          ? 'Fan'
          : _nameCtrl.text.trim();
      final session = await ref.read(playerSessionProvider.future);
      await client.player.touch(session.token, nickname: name);
      await client.room.joinRoom(
        session.token,
        code,
        ParticipantRole.spectator,
        _side,
      );

      final outbound = StreamController<RoomMessage>();
      _outbound = outbound;
      final inbound = client.room.roomChannel(
        outbound.stream,
        token: session.token,
        roomCode: code,
      );
      _inboundSub = inbound.listen(
        (_) {},
        onError: (e) {
          if (mounted) setState(() => _error = 'Disconnected: $e');
        },
      );

      _roomCode = code;
      _sendTimer?.cancel();
      _sendTimer = Timer.periodic(
        const Duration(milliseconds: RoarBlastConfig.roarSendIntervalMs),
        (_) => _sendRoarSample(),
      );

      if (mounted) {
        setState(() {
          _joined = true;
          _joining = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _joining = false;
          _error = 'Could not join room: $e';
        });
      }
    }
  }

  Future<void> _enableMicWithRationale() async {
    final ok = await showMicPermissionRationaleDialog(context);
    if (!ok) {
      if (mounted) setState(() => _micDenied = true);
      return;
    }
    final status = await _sensors.requestMicPermission();
    if (status != MicPermissionState.granted) {
      if (mounted) setState(() => _micDenied = true);
      return;
    }
    final started = await _sensors.startMic();
    if (started != MicPermissionState.granted) {
      if (mounted) setState(() => _micDenied = true);
      return;
    }
    _micSub?.cancel();
    _micSub = _sensors.chargeStream.listen((lvl) {
      if (!mounted) return;
      setState(() => _liveLevel = lvl.clamp(0.0, 1.0));
    });
    if (mounted) {
      setState(() {
        _micActive = true;
        _micDenied = false;
      });
    }
  }

  void _cheerTap() {
    setState(() => _cheerBoost = 0.92);
  }

  void _sendRoarSample() {
    final outbound = _outbound;
    if (outbound == null || outbound.isClosed || !_joined) return;
    final level = (_liveLevel > _cheerBoost ? _liveLevel : _cheerBoost).clamp(
      0.0,
      1.0,
    );
    _cheerBoost = (_cheerBoost - 0.14).clamp(0.0, 1.0);
    outbound.add(
      RoomMessage(
        type: RoomMessageType.roar,
        roomCode: _roomCode,
        senderRole: ParticipantRole.spectator,
        seq: ++_seq,
        side: _side == SupportedSide.right ? 'right' : 'left',
        level: level,
        sentAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    if (mounted && _cheerBoost > 0.01) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _sendTimer?.cancel();
    _micSub?.cancel();
    _inboundSub?.cancel();
    _outbound?.close();
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    unawaited(_sensors.stopMic());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final displayLevel = (_liveLevel > _cheerBoost ? _liveLevel : _cheerBoost)
        .clamp(0.0, 1.0);

    return Scaffold(
      appBar: AppBar(title: const Text('JOIN AS CROWD')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: !_joined ? _buildJoinForm() : _buildRoarPanel(displayLevel),
          ),
        ),
      ),
    );
  }

  Widget _buildJoinForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Text(
          'Cheer for your fighter!',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        const Text(
          'Your shouts power up their ROAR BLAST. Only a loudness number (0–1) leaves your phone — zero audio is recorded.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: Colors.white70),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _codeCtrl,
          textCapitalization: TextCapitalization.characters,
          maxLength: 4,
          decoration: const InputDecoration(
            labelText: 'Room Code',
            border: OutlineInputBorder(),
            hintText: 'ABCD',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _nameCtrl,
          maxLength: 20,
          decoration: const InputDecoration(
            labelText: 'Your Nickname',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Pick a Fighter to Support',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        SegmentedButton<SupportedSide>(
          segments: const <ButtonSegment<SupportedSide>>[
            ButtonSegment(
              value: SupportedSide.left,
              label: Text('BLAZE (Left)'),
            ),
            ButtonSegment(
              value: SupportedSide.right,
              label: Text('VOLTAGE (Right)'),
            ),
          ],
          selected: <SupportedSide>{_side},
          onSelectionChanged: (sel) => setState(() => _side = sel.first),
        ),
        if (_error != null) ...<Widget>[
          const SizedBox(height: 12),
          Text(_error!, style: const TextStyle(color: Colors.redAccent)),
          const SizedBox(height: 4),
          const Text(
            'Tip: Check that your phone and laptop are on the same Wi-Fi and that Windows Firewall allows inbound connections to the laptop.',
            style: TextStyle(fontSize: 11, color: Colors.white70),
          ),
        ],
        const SizedBox(height: 20),
        ElevatedButton.icon(
          onPressed: _joining ? null : _join,
          icon: const Icon(Icons.campaign_rounded),
          label: Text(_joining ? 'Joining...' : 'JOIN CROWD'),
        ),
      ],
    );
  }

  Widget _buildRoarPanel(double level) {
    final fighterName = _side == SupportedSide.left ? 'BLAZE' : 'VOLTAGE';
    final ringSize = 190.0 + level * 26.0;
    return Column(
      children: <Widget>[
        Text(
          'ROOM $_roomCode • CHEERING $fighterName',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: 230,
          height: 230,
          child: Center(
            child: Container(
              width: ringSize,
              height: ringSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.cyanAccent.withValues(alpha: 0.14 + level * 0.3),
                border: Border.all(
                  color: Colors.cyanAccent,
                  width: 5 + level * 6,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                '${(level * 100).round()}%',
                style: const TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        if (!_micActive)
          ElevatedButton.icon(
            onPressed: _enableMicWithRationale,
            icon: const Icon(Icons.mic_rounded),
            label: Text(
              _micDenied ? 'Retry Mic Access' : 'ENABLE MIC TO SHOUT',
            ),
          ),
        if (_micDenied)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Mic unavailable — tap CHEER below to power up your fighter!',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ),
        const SizedBox(height: 16),
        GestureDetector(
          onTapDown: (_) => _cheerTap(),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 20),
            decoration: BoxDecoration(
              color: Colors.orangeAccent,
              borderRadius: BorderRadius.circular(18),
            ),
            alignment: Alignment.center,
            child: const Text(
              'CHEER! (TAP FALLBACK)',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: Colors.black,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Silent spectator page — all sound plays on the Arena big screen.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Colors.white54),
        ),
      ],
    );
  }
}
