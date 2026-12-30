import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:airbrawl/features/sensors/motion_sensor_interface.dart';
import 'package:web/web.dart' as web;

/// Creates the browser [MotionSensorService] backed by the standard
/// `DeviceMotionEvent` API (bypassing `sensors_plus` web's buggy
/// `LinearAccelerationSensor` implementation).
MotionSensorService createMotionSensorService() => WebMotionSensorService();

class WebMotionSensorService implements MotionSensorService {
  static const Duration _noEventTimeout = Duration(milliseconds: 2500);

  final StreamController<MotionSample> _sampleController =
      StreamController<MotionSample>.broadcast();
  final StreamController<MotionStatusInfo> _statusController =
      StreamController<MotionStatusInfo>.broadcast();
  final HighPassGravityFilter _gravityFilter = HighPassGravityFilter();

  JSFunction? _listener;
  Timer? _noEventTimer;
  MotionStatusInfo _status = MotionStatusInfo.idle;
  bool _hasReceivedEvent = false;
  bool _permissionGranted = false;
  bool _disposed = false;
  int _generation = 0;

  @override
  Stream<MotionSample> get sampleStream => _sampleController.stream;

  @override
  Stream<MotionStatusInfo> get statusStream => _statusController.stream;

  @override
  MotionStatusInfo get status => _status;

  @override
  bool get isListening => _listener != null;

  @override
  bool get hasReceivedEvent => _hasReceivedEvent;

  void _setStatus(MotionStatusInfo next) {
    if (_status == next) return;
    _status = next;
    if (!_statusController.isClosed) {
      _statusController.add(next);
    }
  }

  MotionEnvironmentSnapshot _inspectEnvironment() {
    bool isSecure = false;
    bool hasMotion = false;
    bool hasOrientation = false;
    bool needsPermission = false;

    try {
      isSecure = web.window.isSecureContext;
    } catch (_) {
      isSecure = false;
    }

    try {
      final motionCtor = web.window.getProperty('DeviceMotionEvent'.toJS);
      hasMotion = motionCtor != null && motionCtor.isDefinedAndNotNull;
      if (hasMotion && motionCtor.isA<JSObject>()) {
        final reqPerm = (motionCtor as JSObject).getProperty(
          'requestPermission'.toJS,
        );
        needsPermission =
            reqPerm != null &&
            reqPerm.isDefinedAndNotNull &&
            reqPerm.typeofEquals('function');
      }
    } catch (_) {
      hasMotion = false;
      needsPermission = false;
    }

    try {
      final orientCtor = web.window.getProperty('DeviceOrientationEvent'.toJS);
      hasOrientation = orientCtor != null && orientCtor.isDefinedAndNotNull;
    } catch (_) {
      hasOrientation = false;
    }

    return MotionEnvironmentSnapshot(
      isWeb: true,
      isSecureContext: isSecure,
      hasDeviceMotion: hasMotion,
      hasDeviceOrientation: hasOrientation,
      requiresPermissionRequest: needsPermission,
    );
  }

  @override
  Future<MotionStatusInfo> start({bool fromUserGesture = false}) async {
    if (_disposed) {
      return const MotionStatusInfo(
        state: MotionAvailabilityState.temporarilyUnavailable,
      );
    }
    if (_listener != null) {
      return _status;
    }

    final gen = ++_generation;
    final env = _inspectEnvironment();

    // If permission was already granted earlier in this session, skip re-prompt.
    if (env.requiresPermissionRequest && _permissionGranted) {
      final ready = evaluateMotionEnvironment(
        env,
        fromUserGesture: fromUserGesture,
        permissionResult: 'granted',
      );
      if (ready.isUnavailable) {
        _setStatus(ready);
        return ready;
      }
      _attachListener(env);
      return _status;
    }

    // Fast path for insecure context / unsupported device / permission required
    // when NOT invoked from a user gesture.
    final preCheck = evaluateMotionEnvironment(
      env,
      fromUserGesture: fromUserGesture,
    );
    if (preCheck.isUnavailable) {
      _setStatus(preCheck);
      return preCheck;
    }

    // Browsers implementing `DeviceMotionEvent.requestPermission()` (e.g. iOS Safari)
    // require it to run strictly inside a user gesture.
    if (env.requiresPermissionRequest && fromUserGesture) {
      String? permResult;
      try {
        final motionCtor =
            web.window.getProperty('DeviceMotionEvent'.toJS) as JSObject?;
        final promise = motionCtor?.callMethod<JSPromise<JSString>?>(
          'requestPermission'.toJS,
        );
        if (promise != null) {
          final result = await promise.toDart;
          permResult = result.toDart.trim().toLowerCase();
        } else {
          permResult = 'denied';
        }
      } catch (_) {
        permResult = 'denied';
      }

      if (_disposed || gen != _generation) {
        return _status;
      }

      final postCheck = evaluateMotionEnvironment(
        env,
        fromUserGesture: true,
        permissionResult: permResult,
      );
      if (postCheck.isUnavailable) {
        _permissionGranted = false;
        _setStatus(postCheck);
        return postCheck;
      }
      _permissionGranted = true;
    }

    if (_disposed || gen != _generation) {
      return _status;
    }

    _attachListener(env);
    return _status;
  }

  void _attachListener(MotionEnvironmentSnapshot env) {
    _noEventTimer?.cancel();
    _gravityFilter.reset();
    _hasReceivedEvent = false;

    final handler = ((web.Event rawEvent) {
      final sample = _extractSample(rawEvent);
      if (sample == null) return;

      if (!_hasReceivedEvent) {
        _hasReceivedEvent = true;
        _noEventTimer?.cancel();
        _setStatus(
          MotionStatusInfo(
            state: MotionAvailabilityState.active,
            eventsReceived: true,
            isSecureContext: env.isSecureContext,
            hasDeviceMotion: env.hasDeviceMotion,
            hasDeviceOrientation: env.hasDeviceOrientation,
          ),
        );
      }

      if (!_sampleController.isClosed) {
        _sampleController.add(sample);
      }
    }).toJS;

    _listener = handler;
    web.window.addEventListener('devicemotion', handler);

    _setStatus(
      MotionStatusInfo(
        state: MotionAvailabilityState.waitingForEvents,
        message: motionMessageForState(
          MotionAvailabilityState.waitingForEvents,
          isSecureContext: env.isSecureContext,
          hasDeviceOrientation: env.hasDeviceOrientation,
        ),
        isSecureContext: env.isSecureContext,
        hasDeviceMotion: env.hasDeviceMotion,
        hasDeviceOrientation: env.hasDeviceOrientation,
      ),
    );

    _noEventTimer = Timer(_noEventTimeout, () {
      if (_disposed || _listener == null || _hasReceivedEvent) return;
      _setStatus(
        MotionStatusInfo(
          state: MotionAvailabilityState.temporarilyUnavailable,
          message: motionMessageForState(
            MotionAvailabilityState.temporarilyUnavailable,
            isSecureContext: env.isSecureContext,
            hasDeviceOrientation: env.hasDeviceOrientation,
          ),
          isSecureContext: env.isSecureContext,
          hasDeviceMotion: env.hasDeviceMotion,
          hasDeviceOrientation: env.hasDeviceOrientation,
        ),
      );
    });
  }

  MotionSample? _extractSample(web.Event rawEvent) {
    try {
      final jsEvent = rawEvent as JSObject;
      final linear = _readVec3(jsEvent.getProperty('acceleration'.toJS));
      if (linear != null) {
        return MotionSample(
          x: linear.$1,
          y: linear.$2,
          z: linear.$3,
          includesGravity: false,
        );
      }

      final withGravity = _readVec3(
        jsEvent.getProperty('accelerationIncludingGravity'.toJS),
      );
      if (withGravity != null) {
        return _gravityFilter.filter(
          withGravity.$1,
          withGravity.$2,
          withGravity.$3,
        );
      }
    } catch (_) {}
    return null;
  }

  (double, double, double)? _readVec3(JSAny? accelObj) {
    if (accelObj == null || !accelObj.isDefinedAndNotNull) return null;
    if (!accelObj.isA<JSObject>()) return null;
    final obj = accelObj as JSObject;
    final x = _readFiniteDouble(obj.getProperty('x'.toJS));
    final y = _readFiniteDouble(obj.getProperty('y'.toJS));
    final z = _readFiniteDouble(obj.getProperty('z'.toJS));
    if (x == null || y == null || z == null) return null;
    return (x, y, z);
  }

  double? _readFiniteDouble(JSAny? raw) {
    if (raw == null || !raw.isDefinedAndNotNull) return null;
    if (!raw.isA<JSNumber>()) return null;
    final value = (raw as JSNumber).toDartDouble;
    return value.isFinite ? value : null;
  }

  @override
  void stop() {
    _generation++;
    _noEventTimer?.cancel();
    _noEventTimer = null;
    final current = _listener;
    if (current != null) {
      try {
        web.window.removeEventListener('devicemotion', current);
      } catch (_) {}
      _listener = null;
    }
    _gravityFilter.reset();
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
