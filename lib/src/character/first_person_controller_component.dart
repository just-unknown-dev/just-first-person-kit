import 'dart:math' as math;

import 'package:just_game_engine/just_game_engine.dart';

/// How a first-person character stands.
enum FirstPersonStance {
  /// On its feet.
  standing,

  /// Crouched: lower, slower, quieter.
  crouching,

  /// Sliding along the ground on its momentum, crouched.
  sliding,
}

/// What a first-person character is busy with, apart from walking about.
enum FirstPersonMove {
  /// Walking, running, crouching, sliding, in the air: moved by its input.
  free,

  /// Climbing onto a ledge ([FirstPersonControllerComponent.mantleHeight]).
  mantling,

  /// Vaulting over something low.
  vaulting,

  /// On a ladder.
  climbing,
}

/// A first-person hero: moved by the `move` action relative to where the
/// camera looks. It sprints (on stamina), crouches (its body lowered to
/// [crouchHeight]), slides when it crouches at a run, jumps (with coyote
/// time and a buffered press), climbs onto ledges and vaults over low walls
/// (a jump against them), climbs ladders ([Ladder3DComponent]), and leans
/// round corners. Goes on an entity with a `CharacterBody3DComponent`
/// (`package:just_game_engine/just_game_engine_3d.dart`) and an
/// `InputComponent`, whose origin is at its feet; the character does the
/// walking — slopes, steps, platforms — this decides where to.
///
/// Its runtime state (below the settings) is what the camera, the hands
/// and the game read: [stance], [move], [isSprinting], [stamina], [lean],
/// [stepPhase] for head bob in step with the feet.
class FirstPersonControllerComponent extends Component implements ShiftsWithOrigin {
  /// A controller; the defaults suit a person-sized character in metres.
  FirstPersonControllerComponent({
    this.walkSpeed = 4.2,
    this.sprintSpeed = 6.8,
    this.crouchSpeed = 2.0,
    this.backwardScale = 0.8,
    this.crouchHeight = 1.2,
    this.acceleration = 45,
    this.deceleration = 35,
    this.airAcceleration = 9,
    this.jumpSpeed = 5.2,
    this.coyoteTime = 0.12,
    this.jumpBuffer = 0.15,
    this.slideSpeed = 8.6,
    this.slideMinSpeed = 5.2,
    this.slideFriction = 5.5,
    this.slideCooldown = 0.6,
    this.mantleHeight = 1.9,
    this.vaultHeight = 1.15,
    this.mantleReach = 0.75,
    this.ladderSpeed = 2.6,
    this.leanDistance = 0.38,
    this.staminaDrain = 0.18,
    this.staminaRegen = 0.3,
    this.staminaDelay = 0.8,
    this.jumpStamina = 0.08,
    this.stepLength = 1.7,
    this.crouchToggle = false,
    this.fallLimit = 40,
    this.moveAction = 'move',
    this.jumpAction = 'jump',
    this.sprintAction = 'sprint',
    this.crouchAction = 'crouch',
    this.leanLeftAction = 'leanLeft',
    this.leanRightAction = 'leanRight',
  });

  /// Top speed on foot, metres a second.
  double walkSpeed;

  /// Top speed while `sprint` is held, moving forward, with stamina left.
  double sprintSpeed;

  /// Top speed while crouching.
  double crouchSpeed;

  /// Walking backwards (and sideways, on the way to it) is this much of
  /// walking forwards.
  double backwardScale;

  /// Its body's height while crouching or sliding, metres: it ducks under
  /// what it could not walk under standing, and stands again only where
  /// there is room. Set through the body's runtime `heightOverride`, never
  /// its saved `height`.
  double crouchHeight;

  /// How fast it reaches its speed on the ground, m/s².
  double acceleration;

  /// How fast it stops on the ground with no input, m/s².
  double deceleration;

  /// How fast it changes speed in the air: a jump keeps its line, but can
  /// be steered.
  double airAcceleration;

  /// Upward speed of a jump, m/s.
  double jumpSpeed;

  /// Seconds after running off an edge that a jump still works.
  double coyoteTime;

  /// Seconds a jump pressed just before landing is remembered.
  double jumpBuffer;

  /// The speed a slide starts at, m/s: crouching at a run of at least
  /// [slideMinSpeed] slides.
  double slideSpeed;

  /// The least speed a crouch turns into a slide at.
  double slideMinSpeed;

  /// How fast a slide slows on level ground, m/s² (going downhill speeds
  /// it up).
  double slideFriction;

  /// Seconds after a slide before the next one.
  double slideCooldown;

  /// The highest ledge (above its feet) it climbs onto, metres.
  double mantleHeight;

  /// The highest wall it vaults over: one this low with room beyond it is
  /// vaulted, not climbed onto.
  double vaultHeight;

  /// How far ahead of its body a ledge may be to reach it, metres.
  double mantleReach;

  /// Climbing speed on a ladder, m/s.
  double ladderSpeed;

  /// How far a full lean moves the eyes sideways, metres.
  double leanDistance;

  /// Stamina (0–1) a second of sprinting uses.
  double staminaDrain;

  /// Stamina won back a second at rest.
  double staminaRegen;

  /// Seconds after using stamina before it comes back.
  double staminaDelay;

  /// Stamina a jump uses.
  double jumpStamina;

  /// Metres a stride covers at walking speed (longer at a run): the head
  /// bob and the footsteps keep to it.
  double stepLength;

  /// Whether a press of `crouch` crouches until the next (else it is held).
  bool crouchToggle;

  /// How far it may fall below its spawn point (metres, +Y is down) before
  /// it is put back.
  double fallLimit;

  /// The vector action that moves it (y down: up on the stick is forward).
  String moveAction;

  /// The button that jumps (and climbs onto ledges).
  String jumpAction;

  /// The button held to sprint.
  String sprintAction;

  /// The button that crouches (held, or toggled with [crouchToggle]); at a
  /// run, it slides.
  String crouchAction;

  /// The button held to lean left.
  String leanLeftAction;

  /// The button held to lean right.
  String leanRightAction;

  // ── Runtime, not saved ──────────────────────────────────────────────────

  /// How it stands.
  FirstPersonStance stance = FirstPersonStance.standing;

  /// What it is doing.
  FirstPersonMove move = FirstPersonMove.free;

  /// Its velocity along the ground this step, m/s.
  final Vector3 planarVelocity = Vector3.zero();

  /// How fast it moves along the ground.
  double get planarSpeed => math.sqrt(
    planarVelocity.x * planarVelocity.x + planarVelocity.z * planarVelocity.z,
  );

  /// The move stick this step, in the character's own terms: x right, y
  /// forward (−1..1).
  double strafe = 0, forward = 0;

  /// Whether it stood on ground at the last step.
  bool isGrounded = false;

  /// Whether it is in a jump and has not landed yet.
  bool isJumping = false;

  /// Whether it sprints: `sprint` held, moving forward, stamina left.
  bool isSprinting = false;

  /// Stamina, 0–1.
  double stamina = 1;

  /// Seconds until stamina comes back.
  double staminaWait = 0;

  /// Out of breath: sprinting waits until stamina is back above a third.
  bool exhausted = false;

  /// How far it leans, −1 (left) to 1 (right), as far as walls allow.
  double lean = 0;

  /// Its facing, radians about the up axis (0 faces +Z): the camera's yaw.
  double facing = 0;

  /// Seconds since it last stood on ground.
  double airTime = 0;

  /// The fastest it has fallen since it left the ground, m/s.
  double fallSpeed = 0;

  /// Seconds since `jump` was pressed and not used; infinity for none.
  double sincePressed = double.infinity;

  /// Whether a toggled crouch is on.
  bool crouchLatched = false;

  /// Seconds until it may slide again.
  double slideWait = 0;

  /// Strides walked: whole numbers are footfalls, so a head bob of
  /// `sin(π · stepPhase)` drops as each foot lands.
  double stepPhase = 0;

  /// The surface under its feet at the last footfall ('' for none known).
  String surface = '';

  /// A mantle or vault under way: where it started, where it ends, how far
  /// through (0–1) and how long it takes.
  final Vector3 moveFrom = Vector3.zero();

  /// See [moveFrom].
  final Vector3 moveTo = Vector3.zero();

  /// See [moveFrom].
  double moveTime = 0, moveDuration = 0;

  /// The ladder it is on, while [move] is climbing.
  Entity? ladder;

  /// Where it is put back after a fall.
  Vector3? spawnPoint;

  /// The world moved back by [by]: where it respawns, and a mantle's or
  /// vault's ends, with it.
  @override
  void shiftOrigin(Vector3 by) {
    spawnPoint?.sub(by);
    moveFrom.sub(by);
    moveTo.sub(by);
  }

  /// The facing it is put back with.
  double spawnFacing = 0;

  /// How many times it has been put back: a camera turns round to
  /// [spawnFacing] when this changes.
  int respawns = 0;

  /// Whether it is crouched or sliding (its body lowered).
  bool get isLow => stance != FirstPersonStance.standing;

  /// Whether a move of its own (a mantle, a vault, a ladder) has it.
  bool get isBusy => move != FirstPersonMove.free;
}
