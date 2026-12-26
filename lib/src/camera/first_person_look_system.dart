import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:just_game_engine/just_game_engine.dart';

import '../character/first_person_controller_component.dart';
import '../character/first_person_events.dart';
import 'first_person_camera_component.dart';
import 'spring.dart';

/// Turns [FirstPersonCameraComponent] cameras from the look actions and
/// works out how the view moves with the player, once per rendered frame,
/// so it is smooth at any rate.
///
/// It runs just before the camera brain ([SystemPriorities.camera] + 1): a
/// frame's look is in the view that frame is drawn with. It turns the
/// camera's `FirstPersonComponent` (yaw and pitch, with recoil and its
/// recovery), sets its eyes' height from the player's stance (smoothed,
/// and smoothed over steps and stairs), and leaves the head bob, the
/// landing dip, the tilt and lean, and the field of view on the component
/// for [FirstPersonFeelStage] to apply. Time standing still (paused, or an
/// editor authoring the level) drops the look rather than turning by it
/// all at once later.
class FirstPersonLookSystem extends System implements PerFrame {
  /// A system reading looks through [actions].
  FirstPersonLookSystem({required this.actions});

  /// Where the look actions are read.
  final InputActions actions;

  /// The look actions' reader while the system is in a world.
  LookInput? get look => _look;
  LookInput? _look;

  EventSubscription? _landings;
  final Map<Entity, double> _dips = {};
  Offset _smoothed = Offset.zero;

  @override
  int get priority => SystemPriorities.camera + 1;

  @override
  List<Type> get requiredComponents => const [FirstPersonComponent, FirstPersonCameraComponent];

  @override
  void onAddedToWorld() {
    super.onAddedToWorld();
    _look ??= LookInput(actions);
    _landings ??= world.events.on<FirstPersonLanded3DEvent>((e) {
      _dips[e.player] = (_dips[e.player] ?? 0) + e.fallSpeed;
    });
  }

  @override
  void onRemovedFromWorld() {
    _look?.dispose();
    _look = null;
    _landings?.cancel();
    _landings = null;
    super.onRemovedFromWorld();
  }

  @override
  void update(double deltaTime) {}

  @override
  void frame(double deltaTime, double alpha) {
    final look = _look;
    if (look == null) return;
    if (deltaTime <= 0) {
      look.reset();
      return;
    }
    var turn = look.read(deltaTime);
    for (final entity in entities) {
      if (!entity.isActive) continue;
      final eyes = entity.getComponent<FirstPersonComponent>()!;
      final c = entity.getComponent<FirstPersonCameraComponent>()!;
      final player = world.findEntityByName(c.player);
      final controller = player?.getComponent<FirstPersonControllerComponent>();
      if (c.smoothing > 0) {
        final k = CameraStage.damp(c.smoothing, deltaTime);
        _smoothed = Offset(
          _smoothed.dx + (turn.dx - _smoothed.dx) * k,
          _smoothed.dy + (turn.dy - _smoothed.dy) * k,
        );
        turn = _smoothed;
      }
      if (controller != null && controller.respawns != c.respawnsSeen) {
        c.respawnsSeen = controller.respawns;
        eyes
          ..yaw = controller.spawnFacing
          ..pitch = 0;
      }
      applyLook(eyes, c, turn);
      applyRecoil(eyes, c, deltaTime);
      if (controller != null && player != null) {
        feel(c, eyes, controller, player, deltaTime, _dips.remove(player) ?? 0);
      }
    }
  }

  /// [eyes] turned by [turn] (radians: x right, y down) as [c] says.
  static void applyLook(FirstPersonComponent eyes, FirstPersonCameraComponent c, Offset turn) {
    if (turn == Offset.zero) return;
    final s = c.sensitivity * (1 + (c.aimSensitivity - 1) * c.aim);
    eyes.yaw += turn.dx * s;
    final dy = turn.dy * s * (c.invertY ? -1 : 1);
    eyes.pitch = (eyes.pitch - dy).clamp(eyes.minPitch, eyes.maxPitch);
  }

  /// Turns [eyes] by the recoil [c] has been given, quickly, and wins back
  /// most of the climb once the shots stop.
  static void applyRecoil(FirstPersonComponent eyes, FirstPersonCameraComponent c, double dt) {
    final k = 1 - math.exp(-dt / 0.045);
    final p = c.recoilPitch * k, y = c.recoilYaw * k;
    c
      ..recoilPitch -= p
      ..recoilYaw -= y
      ..recovery += p * 0.65;
    eyes
      ..pitch = (eyes.pitch + p).clamp(eyes.minPitch, eyes.maxPitch)
      ..yaw += y;
    if (c.recoilPitch.abs() < 1e-3 && c.recovery > 0) {
      final back = math.min(c.recovery, c.recovery * (1 - math.exp(-dt / 0.18)) + 0.02 * dt);
      c.recovery -= back;
      eyes.pitch = (eyes.pitch - back).clamp(eyes.minPitch, eyes.maxPitch);
    }
    // The visual jolt: a stiff spring back to rest.
    final (kick, kickSpeed) = Spring.step(c.kickAngle, c.kickSpeed, dt, stiffness: 320, damping: 26);
    c
      ..kickAngle = kick
      ..kickSpeed = kickSpeed;
  }

  /// How the view moves with [controller]'s player this frame: [c]'s eye
  /// height, offset, roll and field of view; [landed] is the fall speed of
  /// a landing since the last frame (0 for none).
  static void feel(
    FirstPersonCameraComponent c,
    FirstPersonComponent eyes,
    FirstPersonControllerComponent controller,
    Entity player,
    double dt,
    double landed,
  ) {
    // Eye height: standing, crouched, sliding lower still; smoothed.
    final want = switch (controller.stance) {
      FirstPersonStance.standing => c.standingEye,
      FirstPersonStance.crouching => c.crouchEye,
      FirstPersonStance.sliding => c.crouchEye - 0.12,
    };
    if (c.eyeHeight < 0) c.eyeHeight = want;
    c.eyeHeight += (want - c.eyeHeight) * CameraStage.damp(c.eyeSmoothing, dt);
    eyes.eye.setValues(0, -c.eyeHeight, 0);

    // Steps and stairs: a sudden rise on the ground is eased, not jumped.
    final feet = player.getComponent<TransformComponent>()?.position;
    if (feet != null) {
      final last = _lastFeet[player];
      if (last != null && controller.isGrounded && !controller.isBusy) {
        final rise = feet.y - last;
        if (rise.abs() > 0.02 && rise.abs() < 0.55) c.stepOffset -= rise;
      }
      _lastFeet[player] = feet.y;
    }
    c.stepOffset *= 1 - CameraStage.damp(0.11, dt);
    if (c.stepOffset.abs() < 1e-4) c.stepOffset = 0;

    // Landing: a dip that springs back.
    if (landed > 2.5) {
      c.dipSpeed += math.min(landed * 0.16, c.landingDip * 12);
    }
    final (dip, dipSpeed) = Spring.step(c.dip, c.dipSpeed, dt, stiffness: 170, damping: 22);
    c
      ..dip = dip.clamp(-c.landingDip, c.landingDip)
      ..dipSpeed = dipSpeed;

    // The bob, in step with the feet; less while aiming.
    final speed = controller.planarSpeed;
    final moving =
        controller.isGrounded &&
        !controller.isBusy &&
        controller.stance != FirstPersonStance.sliding &&
        speed > 0.3;
    final weightWant = moving ? (speed / controller.walkSpeed).clamp(0.0, 1.5) : 0.0;
    c.bobWeight += (weightWant - c.bobWeight) * CameraStage.damp(0.15, dt);
    final bob = c.headBob * c.bobWeight * (1 - 0.8 * c.aim);
    final s = controller.stepPhase;
    final bobY = c.bobHeight * bob * (0.5 + 0.5 * math.cos(2 * math.pi * s));
    final bobX = c.bobSway * bob * math.sin(math.pi * s);

    // Lean and tilt.
    final lean = controller.lean;
    final tiltWant = controller.isGrounded ? -controller.strafe * c.strafeTilt * (1 - c.aim) : 0.0;
    final mantleRoll = controller.isBusy && controller.move != FirstPersonMove.climbing ? 0.04 : 0.0;
    final rollWant = tiltWant + lean * c.leanRoll + mantleRoll;
    c.roll += (rollWant - c.roll) * CameraStage.damp(0.12, dt);
    c.flinch *= 1 - CameraStage.damp(0.35, dt);

    c.offset.setValues(
      bobX + lean * 0.38,
      bobY + c.dip + c.stepOffset + lean.abs() * 0.04,
      0,
    );

    // Field of view: wider at a sprint or a slide, narrower aimed.
    final kick = switch (controller.stance) {
      FirstPersonStance.sliding => c.slideFov,
      _ => controller.isSprinting ? c.sprintFov : 0.0,
    };
    c.fovAdd += (kick * (1 - c.aim) - c.fovAdd) * CameraStage.damp(0.25, dt);
    c.fovScale = 1 + (c.aimFov - 1) * c.aim;
    c.pitchOffset = c.kickAngle;
  }

  static final Expando<double> _lastFeet = Expando('first person feet');
}
