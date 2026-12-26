import 'package:just_game_engine/just_game_engine.dart';

/// A player's reach into the world: what it looks at ([focus], and the
/// [prompt] a game shows for it), using it with `interact`, and what it
/// carries ([holding]) — thrown with `fire`, put down with `interact`.
/// Goes on the player.
class FirstPersonInteractorComponent extends Component {
  /// A reach of [reach] metres.
  FirstPersonInteractorComponent({
    this.reach = 2.4,
    this.holdDistance = 1.5,
    this.maxHoldMass = 40,
    this.throwSpeed = 11,
    this.touchTime = 0.24,
    this.interactAction = 'interact',
    this.throwAction = 'fire',
  });

  /// How far it reaches, from the eyes, metres.
  double reach;

  /// How far ahead of the eyes it carries things.
  double holdDistance;

  /// The heaviest thing it lifts, kg.
  double maxHoldMass;

  /// How fast it throws, m/s (a heavy thing slower).
  double throwSpeed;

  /// Seconds from the press until the hand is there and a door opens, a
  /// pickup is taken, a switch goes; 0 does it at once.
  double touchTime;

  /// The button that uses, takes, opens, picks up and puts down.
  String interactAction;

  /// The button that throws what it carries.
  String throwAction;

  // ── Runtime, not saved ──────────────────────────────────────────────────

  /// What it looks at that it could use, or null.
  Entity? focus;

  /// What using [focus] would do ("Open", "Pick up", "Take Pistol"…), or ''.
  String prompt = '';

  /// What it carries, or null.
  Entity? holding;

  /// Times it has used something: the hands reach out each time it
  /// changes, as [useKind] says.
  int uses = 0;

  /// How it last used something.
  FirstPersonUse useKind = FirstPersonUse.press;

  /// What its hand is on the way to, or null.
  Entity? reaching;

  /// Seconds until the hand is there.
  double reachTime = 0;

  /// Times it has thrown something.
  int throws = 0;

  /// Whether this step's press of `fire` threw something: the weapon in
  /// its hands leaves it alone.
  bool usedFire = false;
}

/// How a hand uses something.
enum FirstPersonUse {
  /// Pressed: a switch.
  press,

  /// Pushed: a door.
  push,

  /// Taken: a pickup, a thing to carry.
  take,
}

/// Something a player can use: looked at within reach, [prompt] shows, and
/// `interact` tells the game ([Interacted3DEvent]). Give its entity a
/// collider so the player's look finds it.
class Interactable3DComponent extends Component {
  /// A thing to use, saying [prompt].
  Interactable3DComponent({this.prompt = 'Use', this.enabled = true, this.once = false});

  /// What using it does, as the player reads it.
  String prompt;

  /// Whether it can be used now.
  bool enabled;

  /// Whether it can be used only once.
  bool once;
}

/// A door turning about its entity's origin (its hinge), about the up
/// axis: `interact` opens it away from the player and closes it again.
/// Give it a kinematic rigid body and a collider offset to cover the door.
class Door3DComponent extends Component {
  /// A door opening [openAngle] radians.
  Door3DComponent({this.openAngle = 1.65, this.speed = 3.0, this.locked = false, this.closeAfter = 0});

  /// How far it opens, radians.
  double openAngle;

  /// How fast it swings, radians a second.
  double speed;

  /// Whether it will not open.
  bool locked;

  /// Seconds before it closes by itself; 0 stays open.
  double closeAfter;

  // ── Runtime, not saved ──────────────────────────────────────────────────

  /// Whether it is (going) open.
  bool open = false;

  /// Which way it opens: 1 or −1, away from who opened it.
  double side = 1;

  /// How far it is open now, radians.
  double angle = 0;

  /// Its yaw when shut (read when it is first moved).
  double? closedYaw;

  /// Seconds it has stood open.
  double openFor = 0;
}

/// A dynamic body a player can pick up, carry, put down and throw (with
/// `interact` and `fire`), if it is no heavier than the player can lift.
class Grabbable3DComponent extends Component {
  /// A thing to carry.
  Grabbable3DComponent({this.prompt = 'Pick up'});

  /// What picking it up says.
  String prompt;

  // ── Runtime, not saved ──────────────────────────────────────────────────

  /// Whether a player carries it.
  bool held = false;
}

/// An item lying in the world: `interact` gives the player [item] (a
/// weapon's id), [ammo] spare rounds, [grenades] and [syringes], and it is
/// gone.
class ItemPickup3DComponent extends Component {
  /// A pickup of [item] and [ammo].
  ItemPickup3DComponent({
    this.item = 'pistol',
    this.ammo = 24,
    this.grenades = 0,
    this.syringes = 0,
    this.jamChance = 0,
    this.prompt = '',
  });

  /// The weapon it gives ('' for ammunition alone).
  String item;

  /// Spare rounds it gives.
  int ammo;

  /// Grenades it gives.
  int grenades;

  /// Syringes it gives.
  int syringes;

  /// How likely the gun is to jam at a shot, 0–1: a worn one.
  double jamChance;

  /// What taking it says ('' for "Take" and its name).
  String prompt;
}

/// [player] used [target] (an [Interactable3DComponent]).
final class Interacted3DEvent extends GameEvent {
  /// A use.
  Interacted3DEvent(this.player, this.target);

  /// Who.
  final Entity player;

  /// What.
  final Entity target;
}

/// [player] opened (or shut, [open] false) [door].
final class DoorMoved3DEvent extends GameEvent {
  /// A door moved.
  DoorMoved3DEvent(this.player, this.door, {required this.open});

  /// Who.
  final Entity? player;

  /// Which door.
  final Entity door;

  /// Opened, or shut.
  final bool open;
}

/// [player] took [item] and [ammo] rounds from a pickup.
final class ItemTaken3DEvent extends GameEvent {
  /// A pickup taken.
  ItemTaken3DEvent(this.player, this.item, this.ammo);

  /// Who.
  final Entity player;

  /// The weapon's id, or ''.
  final String item;

  /// Rounds.
  final int ammo;
}

/// [player] picked [thing] up ([held]), or let go of it.
final class Grabbed3DEvent extends GameEvent {
  /// A pickup or a drop.
  Grabbed3DEvent(this.player, this.thing, {required this.held, this.thrown = false});

  /// Who.
  final Entity player;

  /// What.
  final Entity thing;

  /// Picked up, or let go.
  final bool held;

  /// Let go by throwing it.
  final bool thrown;
}
