import 'dart:async';

import 'package:airbrawl/features/sensors/mic_level_interface.dart';
import 'package:airbrawl/features/sensors/motion_sensor_interface.dart';
import 'package:airbrawl/features/sensors/sensor_input_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeMicService implements MicLevelService {
  @override
  Stream<double> get rawRmsStream => const Stream<double>.empty();

  @override
  Stream<MicFrameFeatures> get frameFeaturesStream =>
      const Stream<MicFrameFeatures>.empty();

  @override
  bool get isListening => false;

  @override
  int get sampleCount => 0;

  @override
  String? get lastError => null;

  @override
  Future<MicPermissionState> checkPermission() async =>
      MicPermissionState.unavailable;

  @override
  Future<MicPermissionState> requestPermission() async =>
      MicPermissionState.unavailable;

  @override
  Future<MicPermissionState> start() async => MicPermissionState.unavailable;

  @override
  Future<void> stop() async {}

  @override
  Future<bool> openSettings() async => false;

  @override
  Future<void> dispose() async {}
}

class _FakeMotionService implements MotionSensorService {
  final StreamController<MotionSample> sampleCtrl =
      StreamController<MotionSample>.broadcast();
  final StreamController<MotionStatusInfo> statusCtrl =
      StreamController<MotionStatusInfo>.broadcast();

  MotionStatusInfo _status = MotionStatusInfo.idle;
  bool _listening = false;
  bool _received = false;

  @override
  Stream<MotionSample> get sampleStream => sampleCtrl.stream;

  @override
  Stream<MotionStatusInfo> get statusStream => statusCtrl.stream;

  @override
  MotionStatusInfo get status => _status;

  @override
  bool get isListening => _listening;

  @override
  bool get hasReceivedEvent => _received;

  @override
  Future<MotionStatusInfo> start({bool fromUserGesture = false}) async {
    _listening = true;
    _status = MotionStatusInfo(
      state: MotionAvailabilityState.waitingForEvents,
      message: motionMessageForState(MotionAvailabilityState.waitingForEvents),
    );
    statusCtrl.add(_status);
    return _status;
  }

  void emitWatchdogTimeout() {
    if (_received || !_listening) return;
    _status = MotionStatusInfo(
      state: MotionAvailabilityState.temporarilyUnavailable,
      isSecureContext: true,
      message: motionMessageForState(
        MotionAvailabilityState.temporarilyUnavailable,
        isSecureContext: true,
      ),
    );
    statusCtrl.add(_status);
  }

  void emitSample(MotionSample sample) {
    if (!_received) {
      _received = true;
      _status = const MotionStatusInfo(
        state: MotionAvailabilityState.active,
        eventsReceived: true,
      );
      statusCtrl.add(_status);
    }
    sampleCtrl.add(sample);
  }

  @override
  void stop() {
    _listening = false;
    _status = MotionStatusInfo.idle;
  }

  @override
  Future<void> dispose() async {
    await sampleCtrl.close();
    await statusCtrl.close();
  }
}

void main() {
  group('evaluateMotionEnvironment', () {
    test(
      'HTTPS Android Chrome (secure, DeviceMotion available, no requestPermission) starts waiting for events',
      () {
        final info = evaluateMotionEnvironment(
          const MotionEnvironmentSnapshot(
            isWeb: true,
            isSecureContext: true,
            hasDeviceMotion: true,
            hasDeviceOrientation: true,
            requiresPermissionRequest: false,
          ),
        );

        expect(info.state, MotionAvailabilityState.waitingForEvents);
        expect(info.isUsable, isTrue);
        expect(info.isUnavailable, isFalse);
        expect(info.message, isNot(contains('HTTP LAN')));
      },
    );

    test(
      'requires user gesture before calling requestPermission on iOS-like browsers',
      () {
        const iosEnv = MotionEnvironmentSnapshot(
          isWeb: true,
          isSecureContext: true,
          hasDeviceMotion: true,
          hasDeviceOrientation: true,
          requiresPermissionRequest: true,
        );

        final withoutGesture = evaluateMotionEnvironment(
          iosEnv,
          fromUserGesture: false,
        );
        expect(
          withoutGesture.state,
          MotionAvailabilityState.permissionRequired,
        );
        expect(withoutGesture.isUnavailable, isTrue);
        expect(withoutGesture.message, contains('Tap MOTION'));

        final denied = evaluateMotionEnvironment(
          iosEnv,
          fromUserGesture: true,
          permissionResult: 'denied',
        );
        expect(denied.state, MotionAvailabilityState.permissionDenied);
        expect(denied.message, contains('permission was denied'));
        expect(denied.message, isNot(contains('HTTP LAN')));

        final granted = evaluateMotionEnvironment(
          iosEnv,
          fromUserGesture: true,
          permissionResult: 'granted',
        );
        expect(granted.state, MotionAvailabilityState.waitingForEvents);
        expect(granted.isUsable, isTrue);
      },
    );

    test(
      'reports insecure context accurately when window.isSecureContext is false',
      () {
        final info = evaluateMotionEnvironment(
          const MotionEnvironmentSnapshot(
            isWeb: true,
            isSecureContext: false,
            hasDeviceMotion: true,
            hasDeviceOrientation: true,
          ),
        );

        expect(info.state, MotionAvailabilityState.insecureContext);
        expect(info.message, contains('HTTPS'));
        expect(info.message, contains('Touch Pad'));
      },
    );

    test(
      'reports unsupported device accurately with and without orientation',
      () {
        final noSensors = evaluateMotionEnvironment(
          const MotionEnvironmentSnapshot(
            isWeb: true,
            isSecureContext: true,
            hasDeviceMotion: false,
            hasDeviceOrientation: false,
          ),
        );
        expect(noSensors.state, MotionAvailabilityState.unsupported);
        expect(noSensors.message, contains('not supported'));
        expect(noSensors.message, isNot(contains('HTTP LAN')));

        final orientationOnly = evaluateMotionEnvironment(
          const MotionEnvironmentSnapshot(
            isWeb: true,
            isSecureContext: true,
            hasDeviceMotion: false,
            hasDeviceOrientation: true,
          ),
        );
        expect(orientationOnly.state, MotionAvailabilityState.unsupported);
        expect(orientationOnly.message, contains('orientation'));
      },
    );

    test(
      'temporarilyUnavailable message on HTTPS never blames HTTP LAN',
      () {
        final message = motionMessageForState(
          MotionAvailabilityState.temporarilyUnavailable,
          isSecureContext: true,
        );
        expect(message, contains('temporarily unavailable'));
        expect(message, isNot(contains('HTTP LAN')));
      },
    );
  });

  group('HighPassGravityFilter', () {
    test('strips constant gravity while preserving dynamic flick spike', () {
      final filter = HighPassGravityFilter(alpha: 0.8);
      // Warm up with stationary gravity vector (0, 9.81, 0)
      MotionSample settled = const MotionSample(x: 0, y: 0, z: 0);
      for (int i = 0; i < 40; i++) {
        settled = filter.filter(0, 9.81, 0);
      }
      expect(settled.y.abs(), lessThan(0.05));

      // Sharp punch spike along Z
      final spike = filter.filter(0, 9.81, 22.0);
      expect(spike.z, greaterThan(15.0));
    });
  });

  group('SensorInputService motion coordination', () {
    test(
      'transitions from waitingForEvents to active when events arrive',
      () async {
        final fake = _FakeMotionService();
        final service = SensorInputService(
          motionService: fake,
          micService: _FakeMicService(),
        );
        addTearDown(service.dispose);

        final statuses = <MotionAvailabilityState>[];
        final sub = service.motionStatusStream.listen(
          (s) => statuses.add(s.state),
        );
        addTearDown(sub.cancel);

        final startStatus = await service.startMotionAsync(
          fromUserGesture: true,
        );
        expect(startStatus.state, MotionAvailabilityState.waitingForEvents);
        expect(service.motionStatus, MotionSensorStatus.active);
        expect(service.hasReceivedMotionEvent, isFalse);

        fake.emitSample(const MotionSample(x: 0, y: 0, z: 1.0));
        await Future<void>.delayed(Duration.zero);

        expect(service.hasReceivedMotionEvent, isTrue);
        expect(service.motionStatusInfo.state, MotionAvailabilityState.active);
        expect(
          statuses,
          equals(<MotionAvailabilityState>[
            MotionAvailabilityState.waitingForEvents,
            MotionAvailabilityState.active,
          ]),
        );
      },
    );

    test(
      'watchdog timeout marks temporarilyUnavailable without stopping listener and recovers on late event',
      () async {
        final fake = _FakeMotionService();
        final service = SensorInputService(
          motionService: fake,
          micService: _FakeMicService(),
        );
        addTearDown(service.dispose);

        final statuses = <MotionAvailabilityState>[];
        final sub = service.motionStatusStream.listen(
          (s) => statuses.add(s.state),
        );
        addTearDown(sub.cancel);

        await service.startMotionAsync(fromUserGesture: true);
        expect(
          service.motionStatusInfo.state,
          MotionAvailabilityState.waitingForEvents,
        );

        fake.emitWatchdogTimeout();
        await Future<void>.delayed(Duration.zero);

        expect(
          service.motionStatusInfo.state,
          MotionAvailabilityState.temporarilyUnavailable,
        );
        expect(fake.isListening, isTrue);
        expect(service.motionUnavailableMessage, isNot(contains('HTTP LAN')));

        // Late event arrives after watchdog -> recovers cleanly to active.
        fake.emitSample(const MotionSample(x: 0.2, y: 0.1, z: 2.0));
        await Future<void>.delayed(Duration.zero);

        expect(service.hasReceivedMotionEvent, isTrue);
        expect(service.motionStatusInfo.state, MotionAvailabilityState.active);
        expect(
          statuses,
          equals(<MotionAvailabilityState>[
            MotionAvailabilityState.waitingForEvents,
            MotionAvailabilityState.temporarilyUnavailable,
            MotionAvailabilityState.active,
          ]),
        );
      },
    );
  });
}
