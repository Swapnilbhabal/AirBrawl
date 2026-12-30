import 'dart:async';

import 'package:airbrawl/features/sensors/motion_sensor_interface.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// Creates the native mobile/desktop [MotionSensorService] backed by
/// `sensors_plus` `userAccelerometerEventStream`.
MotionSensorService createMotionSensorService() => MobileMotionSensorService();

class MobileMotionSensorService implements MotionSensorService {
  final StreamController<MotionSample> _sampleController =
      StreamController<MotionSample>.broadcast();
  final StreamController<MotionStatusInfo> _statusController =
      StreamController<MotionStatusInfo>.broadcast();

  StreamSubscription<UserAccelerometerEvent>? _sub;
  MotionStatusInfo _status = MotionStatusInfo.idle;
  bool _hasReceivedEvent = false;
  bool _disposed = false;

  @override
  Stream<MotionSample> get sampleStream => _sampleController.stream;

  @override
  Stream<MotionStatusInfo> get statusStream => _statusController.stream;

  @override
  MotionStatusInfo get status => _status;

  @override
  bool get isListening => _sub != null;

  @override
  bool get hasReceivedEvent => _hasReceivedEvent;

  void _setStatus(MotionStatusInfo next) {
    if (_status == next) return;
    _status = next;
    if (!_statusController.isClosed) {
      _statusController.add(next);
    }
  }

  @override
  Future<MotionStatusInfo> start({bool fromUserGesture = false}) async {
    if (_disposed) {
      return const MotionStatusInfo(
        state: MotionAvailabilityState.temporarilyUnavailable,
      );
    }
    if (_sub != null) return _status;

    _hasReceivedEvent = false;
    try {
      _sub =
          userAccelerometerEventStream(
            samplingPeriod: SensorInterval.gameInterval,
          ).listen(
            (event) {
              if (!_hasReceivedEvent) {
                _hasReceivedEvent = true;
                _setStatus(
                  const MotionStatusInfo(
                    state: MotionAvailabilityState.active,
                    eventsReceived: true,
                  ),
                );
              }
              if (!_sampleController.isClosed) {
                _sampleController.add(
                  MotionSample(x: event.x, y: event.y, z: event.z),
                );
              }
            },
            onError: (_) {
              _setStatus(
                MotionStatusInfo(
                  state: MotionAvailabilityState.temporarilyUnavailable,
                  message: motionMessageForState(
                    MotionAvailabilityState.temporarilyUnavailable,
                  ),
                ),
              );
              stop();
            },
            cancelOnError: false,
          );
      _setStatus(
        const MotionStatusInfo(state: MotionAvailabilityState.active),
      );
    } catch (_) {
      _setStatus(
        MotionStatusInfo(
          state: MotionAvailabilityState.unsupported,
          message: motionMessageForState(MotionAvailabilityState.unsupported),
        ),
      );
    }
    return _status;
  }

  @override
  void stop() {
    unawaited(_sub?.cancel());
    _sub = null;
    if (_status.isUsable) {
      _setStatus(MotionStatusInfo.idle);
    }
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    stop();
    await _sampleController.close();
    await _statusController.close();
  }
}
