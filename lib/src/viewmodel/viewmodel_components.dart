import 'package:just_game_engine/just_game_engine.dart';

import 'hide_bones_3d_modifier.dart';

/// First-person hands: on an entity with a `ModelComponent` (drawn in the
/// viewmodel layer, `layer: Model3DLayer.viewmodel`, casting no shadow) and
/// an `AnimationPlayerComponent`, whose model has its origin at the eyes
/// and faces its file's +Z. Each rendered frame they are put at the
/// camera, lagging its turns a little (sway), its moves (inertia), bobbing
/// with the feet, tucked in near walls, drawn through their own lens
/// ([fieldOfView]); their clips follow what the player does — fists or a
/// gun, firing, reloading, carrying, climbing, sprinting.
class FirstPersonViewmodelComponent extends Component {
  /// Hands for [player].
  FirstPersonViewmodelComponent({
    this.player = 'Player',
    this.fieldOfView = 1.0,
    this.aimFieldOfView = 0.82,
    this.sway = 1,
    this.inertia = 1,
    this.bob = 1,
    this.tuck = 1,
    this.carryClip = 'carry',
    this.carryStartClip = 'carry_start',
    this.throwClip = 'throw',
    this.useClip = 'interact',
    this.mantleClip = 'mantle',
    this.ladderClip = 'ladder',
  });

  /// The name of the player whose hands these are.
  String player;

  /// The hands' own field of view, radians (vertical): the lens they were
  /// posed for, whatever the camera's.
  double fieldOfView;

  /// Their field of view aimed down sights.
  double aimFieldOfView;

  /// How much they lag the view's turns: 0 not at all, 1 as made.
  double sway;

  /// How much they lag the body's moves (and jolt on landing).
  double inertia;

  /// How much they bob with the feet.
  double bob;

  /// How much they draw in when a wall is close.
  double tuck;

  /// Clips: carrying something, picking it up, throwing it, using
  /// something, climbing onto a ledge, on a ladder. The held weapon names
  /// the rest (`FirstPersonWeapon`).
  String carryClip, carryStartClip, throwClip, useClip, mantleClip, ladderClip;

  // ── Runtime, not saved ──────────────────────────────────────────────────

  /// Bones hidden on the hands' model (an item put away).
  final HideBones3DModifier hide = HideBones3DModifier();

  /// The view's yaw and pitch last frame.
  double? lastYaw, lastPitch;

  /// The sway's springs (radians) and how fast they move.
  double swayYaw = 0, swayPitch = 0, swayYawSpeed = 0, swayPitchSpeed = 0;

  /// The inertia's offset (x right, y down, z forward) and its speed.
  final Vector3 lag = Vector3.zero();

  /// See [lag].
  final Vector3 lagSpeed = Vector3.zero();

  /// How far they are tucked in, 0–1.
  double tucked = 0;

  /// How much the bob is under way.
  double bobWeight = 0;

  /// The clip it last chose, and whether it plays once.
  String clip = '';

  /// The counters last seen: shots, uses, throws (a change restarts a
  /// clip).
  int shotsSeen = 0, usesSeen = 0, throwsSeen = 0;

  /// A clip playing to its end before the hands choose again, or ''.
  String oneShot = '';

  /// Seconds the one-shot has played.
  double oneShotTime = 0;

  /// Whether it carried something last frame.
  bool wasCarrying = false;
}

/// A first-person player's own body, as the player sees it looking down
/// (and by its shadow): on a child of the player (`ParentComponent`) with
/// a `ModelComponent` and an `AnimationPlayerComponent`. Its [hidden]
/// bones are shrunk away — the neck and head (the eyes are in it), the arms (the
/// hands are drawn apart) — and it plays [idleClip], [walkClip] and
/// [runClip] by the player's speed, [fallClip] in the air.
///
/// A second, shadow-only copy of the body (`ModelComponent.shadowOnly`)
/// with nothing hidden gives the whole figure's shadow.
class FirstPersonBodyComponent extends Component {
  /// A body for [player].
  FirstPersonBodyComponent({
    this.player = 'Player',
    List<String>? hidden,
    this.idleClip = 'idle',
    this.walkClip = 'walk',
    this.runClip = 'run',
    this.fallClip = 'jump_fall_1',
    this.walkSpeed = 1.82,
    this.runSpeed = 5.96,
    this.lookDownShift = 0.3,
  }) : hidden = hidden ?? ['Neck', 'Shoulder.L', 'Shoulder.R'];

  /// The name of the player it belongs to.
  String player;

  /// The bones shrunk away.
  List<String> hidden;

  /// Clips: standing, walking, running, falling.
  String idleClip, walkClip, runClip, fallClip;

  /// The speeds the walk and the run were made at, m/s (the clips play
  /// faster or slower to keep the feet planted).
  double walkSpeed, runSpeed;

  /// How far back (metres) the body slides as the player looks straight
  /// down, so the eyes look past the chest at the legs.
  double lookDownShift;

  // ── Runtime, not saved ──────────────────────────────────────────────────

  /// The bones it hides, as a pose step on its player.
  HideBones3DModifier? hide;

  /// What it played last.
  String clip = '';

  /// How far back of its player it stands when looking ahead (its
  /// `ParentComponent.localPosition.z` as loaded), or null until seen.
  double? restZ;
}
