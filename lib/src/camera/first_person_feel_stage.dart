import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:just_game_engine/just_game_engine.dart';

import 'first_person_camera_component.dart';

/// Noise: lays a first-person camera's feel over the shot its eyes rig
/// made — the offset (head bob, landing dip, lean, steps) in the view's own
/// axes, the roll, a shot's kick, the hands' clips' turns and the field of
/// view —
/// as [FirstPersonLookSystem] left them on the [FirstPersonCameraComponent].
class FirstPersonFeelStage extends CameraStage<FirstPersonCameraComponent> {
  /// Stateless; the kit registers one with every brain of the engine.
  const FirstPersonFeelStage();

  @override
  CameraStagePhase get phase => CameraStagePhase.noise;

  @override
  int get order => -10;

  @override
  CameraState apply(
    CameraStageContext context,
    FirstPersonCameraComponent c,
    CameraState state,
    double dt,
  ) {
    final pitch = state.pitch, yaw = state.yaw;
    final cp = math.cos(pitch), sp = math.sin(pitch);
    final cy = math.cos(yaw), sy = math.sin(yaw);
    // The view's axes (+Y down): forward, right, and down = forward × right.
    final fx = cp * sy, fy = -sp, fz = cp * cy;
    final rx = cy, rz = -sy;
    final dx = fy * rz, dy = fz * rx - fx * rz, dz = -fy * rx;
    final o = c.offset;
    final x = state.position.dx + rx * o.x + dx * o.y + fx * o.z;
    final y = state.position.dy + dy * o.y + fy * o.z;
    final z = state.z + rz * o.x + dz * o.y + fz * o.z;
    final lens = state.lens;
    final fov = (lens.fieldOfView * c.fovScale + c.fovAdd).clamp(0.2, 2.6);
    return state.copyWith(
      position: Offset(x, y),
      z: z,
      pitch: pitch + c.pitchOffset + c.clipPitch,
      yaw: yaw + c.yawOffset + c.clipYaw,
      rotation: state.rotation + c.roll + c.flinch + c.clipRoll,
      lens: CameraLens(
        projection: lens.projection,
        fieldOfView: fov,
        near: lens.near,
        far: lens.far,
      ),
    );
  }
}
