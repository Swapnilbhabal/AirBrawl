import 'dart:async';

/// Detailed state of motion sensor availability across mobile and web.
enum MotionAvailabilityState {
  idle,
  waitingForEvents,
  active,
  insecureContext,
  permissionRequired,
  permissionDenied,
  unsupported,
  temporarilyUnavailable,
}

/// Gravity-free (or flagged) 3-axis acceleration sample in m/s².
class MotionSample {
  const MotionSample({
    required this.x,
    required this.y,
    required this.z,
    this.includesGravity = false,
  });

  final double x;
  final double y;
  final double z;
  final bool includesGravity;
}

/// Browser / platform motion capability snapshot (pure Dart for testing).
class MotionEnvironmentSnapshot {
  const MotionEnvironmentSnapshot({
    required this.isWeb,
    required this.isSecureContext,
    required this.hasDeviceMotion,
    required this.hasDeviceOrientation,
    this.requiresPermissionRequest = false,
  });

  final bool isWeb;
  final bool isSecureContext;
  final bool hasDeviceMotion;
  final bool hasDeviceOrientation;
  final bool requiresPermissionRequest;
}

/// Current motion sensor status and accurate user-facing explanation.
class MotionStatusInfo {
  const MotionStatusInfo({
    required this.state,
    this.message,
    this.eventsReceived = false,
    this.isSecureContext = true,
    this.hasDeviceMotion = true,
    this.hasDeviceOrientation = true,
  });

  static const MotionStatusInfo idle = MotionStatusInfo(
    state: MotionAvailabilityState.idle,
  );

  final MotionAvailabilityState state;
  final String? message;
  final bool eventsReceived;
  final bool isSecureContext;
  final bool hasDeviceMotion;
  final bool hasDeviceOrientation;

  bool get isUsable =>
      state == MotionAvailabilityState.active ||
      state == MotionAvailabilityState.waitingForEvents;

  bool get isUnavailable =>
      state == MotionAvailabilityState.insecureContext ||
      state == MotionAvailabilityState.permissionRequired ||
      state == MotionAvailabilityState.permissionDenied ||
      state == MotionAvailabilityState.unsupported ||
      state == MotionAvailabilityState.temporarilyUnavailable;

  @override
  bool operator ==(Object other) {
    return other is MotionStatusInfo &&
        other.state == state &&
        other.message == message &&
        other.eventsReceived == eventsReceived &&
        other.isSecureContext == isSecureContext &&
        other.hasDeviceMotion == hasDeviceMotion &&
        other.hasDeviceOrientation == hasDeviceOrientation;
  }

  @override
  int get hashCode => Object.hash(
    state,
    message,
    eventsReceived,
    isSecureContext,
    hasDeviceMotion,
    hasDeviceOrientation,
  );
}

/// Returns an accurate, user-friendly message for each motion state.
/// Never mislabels HTTPS / permission / device issues as HTTP/LAN failures.
String motionMessageForState(
  MotionAvailabilityState state, {
  bool isSecureContext = true,
  bool hasDeviceOrientation = false,
}) {
  return switch (state) {
    MotionAvailabilityState.idle => '',
    MotionAvailabilityState.waitingForEvents =>
      'Waiting for motion sensor data — move your phone gently, or use Touch Pad.',
    MotionAvailabilityState.active => '',
    MotionAvailabilityState.insecureContext =>
      'Motion sensors require a secure HTTPS connection. This page is not in a secure context — use Touch Pad instead.',
    MotionAvailabilityState.permissionRequired =>
      'Tap MOTION to allow motion sensor access, or use Touch Pad.',
    MotionAvailabilityState.permissionDenied =>
      'Motion sensor permission was denied. Allow Motion & Orientation access in your browser settings, or use Touch Pad.',
    MotionAvailabilityState.unsupported =>
      hasDeviceOrientation
          ? 'This browser provides orientation events but not DeviceMotion acceleration. Use Touch Pad instead.'
          : 'Motion sensors are not supported on this device or browser. Use Touch Pad instead.',
    MotionAvailabilityState.temporarilyUnavailable =>
      isSecureContext
          ? 'Motion sensor data is temporarily unavailable (no sensor events received). Check that motion sensors are allowed in your browser settings and move your phone, or use Touch Pad.'
          : 'Motion sensors require a secure HTTPS connection. Use Touch Pad instead.',
  };
}

/// Pure decision function mapping environment capabilities and optional
/// `requestPermission()` result to a [MotionStatusInfo].
MotionStatusInfo evaluateMotionEnvironment(
  MotionEnvironmentSnapshot env, {
  bool fromUserGesture = false,
  String? permissionResult,
}) {
  if (env.isWeb && !env.isSecureContext) {
    return MotionStatusInfo(
      state: MotionAvailabilityState.insecureContext,
      message: motionMessageForState(
        MotionAvailabilityState.insecureContext,
        isSecureContext: false,
        hasDeviceOrientation: env.hasDeviceOrientation,
      ),
      isSecureContext: false,
      hasDeviceMotion: env.hasDeviceMotion,
      hasDeviceOrientation: env.hasDeviceOrientation,
    );
  }

  if (!env.hasDeviceMotion) {
    return MotionStatusInfo(
      state: MotionAvailabilityState.unsupported,
      message: motionMessageForState(
        MotionAvailabilityState.unsupported,
        isSecureContext: env.isSecureContext,
        hasDeviceOrientation: env.hasDeviceOrientation,
      ),
      isSecureContext: env.isSecureContext,
      hasDeviceMotion: false,
      hasDeviceOrientation: env.hasDeviceOrientation,
    );
  }

  if (env.requiresPermissionRequest) {
    if (!fromUserGesture && permissionResult == null) {
      return MotionStatusInfo(
        state: MotionAvailabilityState.permissionRequired,
        message: motionMessageForState(
          MotionAvailabilityState.permissionRequired,
          isSecureContext: env.isSecureContext,
          hasDeviceOrientation: env.hasDeviceOrientation,
        ),
        isSecureContext: env.isSecureContext,
        hasDeviceMotion: true,
        hasDeviceOrientation: env.hasDeviceOrientation,
      );
    }

    if (permissionResult != null && permissionResult != 'granted') {
      return MotionStatusInfo(
        state: MotionAvailabilityState.permissionDenied,
        message: motionMessageForState(
          MotionAvailabilityState.permissionDenied,
          isSecureContext: env.isSecureContext,
          hasDeviceOrientation: env.hasDeviceOrientation,
        ),
        isSecureContext: env.isSecureContext,
        hasDeviceMotion: true,
        hasDeviceOrientation: env.hasDeviceOrientation,
      );
    }
  }

  return MotionStatusInfo(
    state: MotionAvailabilityState.waitingForEvents,
    message: motionMessageForState(
      MotionAvailabilityState.waitingForEvents,
      isSecureContext: env.isSecureContext,
      hasDeviceOrientation: env.hasDeviceOrientation,
    ),
    isSecureContext: env.isSecureContext,
    hasDeviceMotion: true,
    hasDeviceOrientation: env.hasDeviceOrientation,
  );
}

/// Simple high-pass filter to remove gravity when a browser only supplies
/// `accelerationIncludingGravity` (common on budget Android devices).
class HighPassGravityFilter {
  HighPassGravityFilter({this.alpha = 0.8});

  final double alpha;
  bool _initialized = false;
  double _gx = 0.0;
  double _gy = 0.0;
  double _gz = 0.0;

  void reset() {
    _initialized = false;
    _gx = 0.0;
    _gy = 0.0;
    _gz = 0.0;
  }

  MotionSample filter(double x, double y, double z) {
    if (!_initialized) {
      _initialized = true;
      _gx = x;
      _gy = y;
      _gz = z;
      return const MotionSample(x: 0.0, y: 0.0, z: 0.0);
    }
    _gx = alpha * _gx + (1.0 - alpha) * x;
    _gy = alpha * _gy + (1.0 - alpha) * y;
    _gz = alpha * _gz + (1.0 - alpha) * z;
    return MotionSample(x: x - _gx, y: y - _gy, z: z - _gz);
  }
}

/// Cross-platform motion sensor stream abstraction.
abstract class MotionSensorService {
  Stream<MotionSample> get sampleStream;
  Stream<MotionStatusInfo> get statusStream;
  MotionStatusInfo get status;
  bool get isListening;
  bool get hasReceivedEvent;

  /// Checks capabilities/permission (prompting only when [fromUserGesture] is
  /// true) and begins listening for motion samples.
  Future<MotionStatusInfo> start({bool fromUserGesture = false});

  /// Stops listening for motion samples.
  void stop();

  /// Releases all streams and timers.
  Future<void> dispose();
}
