import 'package:just_game_engine/just_game_engine.dart';

/// A first-person camera's player controls and feel: on a virtual camera
/// with a `FirstPersonComponent` (the engine's eyes rig), following the
/// player. The look actions (`look`, the mouse; `lookStick`, a stick) turn
/// it; the player's controller ([player]) sets how high the eyes are and
/// how the view moves with it: a head bob in step with the feet, a dip on
/// landing, a tilt into strafes, a lean round corners, a wider view at a
/// sprint or a slide. Aiming narrows it ([aim], set by the combat system),
/// and shots kick it ([kick]).
class FirstPersonCameraComponent extends Component {
  /// Camera controls and feel; the defaults suit a person 1.8 m tall.
  FirstPersonCameraComponent({
    this.player = 'Player',
    this.sensitivity = 1,
    this.aimSensitivity = 0.6,
    this.invertY = false,
    this.smoothing = 0,
    this.standingEye = 1.62,
    this.crouchEye = 1.02,
    this.eyeSmoothing = 0.12,
    this.headBob = 1,
    this.bobHeight = 0.04,
    this.bobSway = 0.025,
    this.strafeTilt = 0.03,
    this.leanRoll = 0.17,
    this.landingDip = 0.14,
    this.sprintFov = 0.1,
    this.slideFov = 0.18,
  });

  /// The name of the player entity whose controller moves the eyes.
  String player;

  /// Scales the look settings' turn: 2 turns twice as far.
  double sensitivity;

  /// While aiming down sights, the turn is this much of it.
  double aimSensitivity;

  /// Whether moving up looks down.
  bool invertY;

  /// Seconds the view takes to catch up with the mouse; 0 is raw.
  double smoothing;

  /// How high the eyes are standing, metres above the feet.
  double standingEye;

  /// How high crouching (and a little lower, sliding).
  double crouchEye;

  /// Seconds the eyes take to settle at a new height (a crouch, a step).
  double eyeSmoothing;

  /// How much of the head bob there is: 0 turns it off (some players feel
  /// sick with it), 1 is as made.
  double headBob;

  /// How far the eyes drop at each footfall, walking (more at a run).
  double bobHeight;

  /// How far they sway from side to side over two strides.
  double bobSway;

  /// How far the view rolls into a strafe, radians.
  double strafeTilt;

  /// How far it rolls at a full lean, radians.
  double leanRoll;

  /// How far the eyes dip on a hard landing, at most, metres.
  double landingDip;

  /// How much wider the view is at a sprint, radians.
  double sprintFov;

  /// How much wider, sliding.
  double slideFov;

  // ── Runtime, not saved ──────────────────────────────────────────────────

  /// How far the view is aimed down sights, 0–1 (the combat system sets
  /// it).
  double aim = 0;

  /// The field of view aiming narrows to, as a share of the camera's (the
  /// weapon's).
  double aimFov = 0.75;

  /// Where the eyes are moved from the rig's, in the view's own axes: x
  /// right, y down, z forward (metres). What the feel stage adds.
  final Vector3 offset = Vector3.zero();

  /// The view's roll, radians (a lean, a strafe).
  double roll = 0;

  /// Pitch and yaw added to the view for now (a shot's kick), radians.
  double pitchOffset = 0, yawOffset = 0;

  /// The view turned with what the hands do, as their clips have it — a
  /// glance at a magazine, a shove at a door — radians: pitch up, yaw
  /// right, roll right (the hands' system sets it).
  double clipPitch = 0, clipYaw = 0, clipRoll = 0;

  /// The field of view, times this, plus [fovAdd] radians.
  double fovScale = 1, fovAdd = 0;

  /// The eyes' height now (smoothed), and what the step smoothing still
  /// owes, metres.
  double eyeHeight = -1, stepOffset = 0;

  /// The landing dip's spring: where, and how fast.
  double dip = 0, dipSpeed = 0;

  /// How much the bob is under way, 0–1+.
  double bobWeight = 0;

  /// Recoil still to turn the view by, radians (pitch up, yaw right), and
  /// how much of it the view wins back.
  double recoilPitch = 0, recoilYaw = 0, recovery = 0;

  /// The visual kick's spring: where, and how fast.
  double kickAngle = 0, kickSpeed = 0;

  /// A shake from a blow taken, radians of roll, fading.
  double flinch = 0;

  /// The player's respawns seen: a new one turns the view round to its
  /// spawn facing.
  int respawnsSeen = 0;

  /// Kicks the view: [pitch] (radians, up) and [yaw] (right) of recoil the
  /// view turns by and partly wins back, and a visual jolt of [visual].
  void kick({double pitch = 0, double yaw = 0, double visual = 0}) {
    recoilPitch += pitch;
    recoilYaw += yaw;
    // Up is a higher pitch.
    kickSpeed += visual * 60;
  }
}
