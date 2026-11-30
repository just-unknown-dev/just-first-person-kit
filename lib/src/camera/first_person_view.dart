import 'dart:math' as math;

import 'package:just_game_engine/just_game_engine.dart';

/// Where a first-person view looks from and along: the output camera's
/// eye and the way it faces (+Y down), for the rays that find what the
/// player looks at, hits and shoots.
abstract final class FirstPersonView {
  /// [camera]'s eye into [out].
  static Vector3 eyeInto(OutputCamera camera, Vector3 out) =>
      out..setValues(camera.position.dx, camera.position.dy, camera.z);

  /// The way [camera] looks (unit length) into [out].
  static Vector3 forwardInto(OutputCamera camera, Vector3 out) {
    final cp = math.cos(camera.pitch);
    return out..setValues(cp * math.sin(camera.yaw), -math.sin(camera.pitch), cp * math.cos(camera.yaw));
  }

  /// [camera]'s right, level, into [out].
  static Vector3 rightInto(OutputCamera camera, Vector3 out) =>
      out..setValues(math.cos(camera.yaw), 0, -math.sin(camera.yaw));
}
