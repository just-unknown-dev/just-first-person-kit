import 'first_person_act.dart';

/// How a first-person weapon deals its damage.
enum FirstPersonWeaponKind {
  /// Fists: a blow a short way ahead, left and right in turn.
  melee,

  /// A gun whose shot lands at once along the view (a ray, or one for each
  /// pellet).
  hitscan,
}

/// How a gun fires while the trigger is held.
enum FirstPersonFireMode {
  /// One shot a press.
  single,

  /// Shot after shot.
  automatic,
}

/// A weapon a first-person player can hold: its damage and handling, and
/// the hands' clips that show it. The kit's own are [fists], [pistol],
/// [rifle] and [shotgun]; a game adds its own to [FirstPersonWeapons.all]
/// (by [id]) and gives players them through
/// `FirstPersonCombatComponent.items`.
///
/// A gun does what it has a [FirstPersonAct] for: one with no [inspect] is
/// never looked over, one with no [suppress] takes no suppressor.
final class FirstPersonWeapon {
  /// A weapon.
  const FirstPersonWeapon({
    required this.id,
    required this.name,
    required this.kind,
    required this.damage,
    required this.range,
    required this.interval,
    this.hitDelay = 0,
    this.modes = const [FirstPersonFireMode.single],
    this.magazine = 0,
    this.pellets = 1,
    this.jamChance = 0,
    this.recoilPitch = 0,
    this.recoilYaw = 0,
    this.kick = 0,
    this.spread = 0,
    this.aimSpread = 0,
    this.aimTime = 0.18,
    this.aimFov = 0.78,
    this.impulse = 3,
    this.radius = 0,
    this.strikeDamage = 40,
    this.strikeRange = 1.45,
    this.bipodRecoil = 0.35,
    this.muzzle = const (0, 0.2, 0.05),
    this.suppressorLength = 0,
    this.bone = '',
    this.lockBone = '',
    this.lockBack = 0,
    this.suppressorBone = '',
    this.bipodBone = '',
    this.idle = '',
    this.walk = '',
    this.sprint = '',
    this.sprintInBothHands = false,
    this.fidget = '',
    this.aim = '',
    this.fire = const [],
    this.aimFire = '',
    this.draw,
    this.ready,
    this.holster,
    this.reload,
    this.reloadEmpty,
    this.loadStart,
    this.loadShell,
    this.loadEnd,
    this.check,
    this.inspect,
    this.modeSwitch,
    this.clear = const [],
    this.strikes = const [],
    this.suppress,
    this.unsuppress,
    this.bipodDown,
    this.bipodUp,
  });

  /// What the game knows it by.
  final String id;

  /// What the player sees.
  final String name;

  /// How it deals damage.
  final FirstPersonWeaponKind kind;

  /// Health a hit takes.
  final double damage;

  /// How far it reaches, metres.
  final double range;

  /// Seconds between shots (or blows).
  final double interval;

  /// Seconds from a blow's start to when it lands (melee).
  final double hitDelay;

  /// The ways it can fire; with more than one, a selector switches between
  /// them ([modeSwitch]).
  final List<FirstPersonFireMode> modes;

  /// Rounds a full magazine holds; 0 for none (fists).
  final int magazine;

  /// Rays a shot sends out, each doing [damage]: more than one for a
  /// shotgun.
  final int pellets;

  /// How likely a shot is to jam it, 0–1 (a worn gun: see also
  /// `ItemPickup3DComponent.jamChance`).
  final double jamChance;

  /// How far a shot turns the view up, radians (most of it won back).
  final double recoilPitch;

  /// How far a shot may turn it sideways, either way at random, radians.
  final double recoilYaw;

  /// A shot's jolt to the view, radians.
  final double kick;

  /// How far from the aim a shot may stray from the hip, radians.
  final double spread;

  /// The same, aimed down sights.
  final double aimSpread;

  /// Seconds to raise it to the eye.
  final double aimTime;

  /// The field of view aimed, as a share of the camera's (0 for none: it
  /// cannot be aimed).
  final double aimFov;

  /// How hard a hit pushes a body, N·s.
  final double impulse;

  /// A blow's reach sideways: what a sphere this round swept ahead hits.
  final double radius;

  /// Health a blow with it takes ([strikes]).
  final double strikeDamage;

  /// How far that blow reaches, metres.
  final double strikeRange;

  /// How much of its recoil (and its stray) is left on its bipod.
  final double bipodRecoil;

  /// Where its muzzle is on it, metres from [bone] in the bone's own axes:
  /// right, along the barrel, up. `FirstPersonViewmodelComponent.muzzleInto`
  /// gives it in the world, for a flash.
  final (double, double, double) muzzle;

  /// How much further out its suppressor puts the muzzle, metres.
  final double suppressorLength;

  /// The hands' bone that carries it, shown while it is held ('' for
  /// none).
  final String bone;

  /// The bone that stays back while its magazine is empty (a pistol's
  /// slide, a rifle's bolt), and how far, metres along its barrel.
  final String lockBone;

  /// See [lockBone].
  final double lockBack;

  /// The bone of its suppressor, shown while it is on, and of its bipod's
  /// legs, folded under the barrel or turned [bipodAngle] down.
  final String suppressorBone, bipodBone;

  /// How far its bipod's legs turn from folded to down, radians about the
  /// gun's own right.
  static const double bipodAngle = -1.502;

  /// The hands' clips that go on: at rest, walking (a loop of two steps),
  /// sprinting, a fidget now and then, aimed.
  final String idle, walk, sprint, fidget, aim;

  /// Whether [sprint] carries it in both hands, across the body. It is then
  /// held as in [walk] while the left hand is at something else (a syringe,
  /// a grenade, a door), or that hand would go through it.
  final bool sprintInBothHands;

  /// The hands' clips for a shot; melee blows take each in turn.
  final List<String> fire;

  /// The clip for a shot fired aimed.
  final String aimFire;

  /// Taking it out; [ready] the first time instead (a round chambered);
  /// putting it away.
  final FirstPersonAct? draw, ready, holster;

  /// Changing its magazine with a round still in the chamber, and from
  /// empty ([reload] if null).
  final FirstPersonAct? reload, reloadEmpty;

  /// Loading it one shell at a time, for a gun with no magazine to change:
  /// turned over ([reloadEmpty] first, if it was empty), a shell in — again
  /// for each — and turned back.
  final FirstPersonAct? loadStart, loadShell, loadEnd;

  /// Looking how many rounds are left; looking it over; moving its
  /// selector.
  final FirstPersonAct? check, inspect, modeSwitch;

  /// Clearing a jam: a light one, then more stubborn ones.
  final List<FirstPersonAct> clear;

  /// Blows struck with it, in turn.
  final List<FirstPersonAct> strikes;

  /// Fitting its suppressor and taking it off; its bipod's legs down and
  /// up.
  final FirstPersonAct? suppress, unsuppress, bipodDown, bipodUp;

  /// Whether it is loaded a shell at a time.
  bool get loadsShells => loadShell != null;

  /// Seconds a reload takes from a round left (or for one shell).
  double get reloadTime => (loadShell ?? reload)?.free ?? 0;

  /// Whether it can be aimed down its sights.
  bool get canAim => aimFov > 0 && aim.isNotEmpty;

  /// Bare fists: a jab, then a cross.
  static const FirstPersonWeapon fists = FirstPersonWeapon(
    id: 'fists',
    name: 'Fists',
    kind: FirstPersonWeaponKind.melee,
    damage: 22,
    range: 1.35,
    radius: 0.22,
    interval: 0.34,
    hitDelay: 0.11,
    impulse: 4,
    kick: 0.006,
    aimFov: 0,
    idle: 'fists_idle',
    fire: ['punch_left', 'punch_right'],
    walk: 'fists_walk',
    sprint: 'fists_sprint',
    draw: FirstPersonAct('fists_draw', 0.4, free: 0.32),
    holster: FirstPersonAct('fists_holster', 0.3, free: 0.25),
  );

  /// The sample pistol: a shot a press, twelve rounds. Up close the free
  /// hand strikes.
  static const FirstPersonWeapon pistol = FirstPersonWeapon(
    id: 'pistol',
    name: 'Pistol',
    kind: FirstPersonWeaponKind.hitscan,
    damage: 34,
    range: 150,
    interval: 0.16,
    magazine: 12,
    recoilPitch: 0.03,
    recoilYaw: 0.008,
    kick: 0.012,
    spread: 0.022,
    aimSpread: 0.002,
    aimTime: 0.16,
    aimFov: 0.76,
    impulse: 6,
    strikeDamage: 26,
    muzzle: (0, 0.137, 0.06),
    bone: 'Pistol',
    lockBone: 'Pistol_Slide',
    lockBack: 0.032,
    idle: 'pistol_idle',
    walk: 'pistol_walk',
    sprint: 'pistol_sprint',
    fidget: 'pistol_fidget',
    aim: 'pistol_aim',
    fire: ['pistol_fire'],
    aimFire: 'pistol_aim_fire',
    draw: FirstPersonAct('pistol_draw', 0.42, free: 0.34, cues: [(0.08, 'draw')]),
    ready: FirstPersonAct('pistol_ready', 1.5, free: 1.12, cues: [(0.08, 'draw'), (0.55, 'slideBack'), (0.82, 'slideHome')]),
    holster: FirstPersonAct('pistol_holster', 0.34, free: 0.28),
    reload: FirstPersonAct(
      'pistol_reload', 1.9, at: 1.2, free: 1.5, cues: [(0.4, 'magOut'), (1.18, 'magIn')], //
    ),
    reloadEmpty: FirstPersonAct(
      'pistol_reload_empty', 2.2, at: 1.56, free: 1.78, cues: [(0.24, 'magOut'), (1.08, 'magIn'), (1.55, 'slideHome')], //
    ),
    check: FirstPersonAct('pistol_check', 2.0, at: 0.8, cues: [(0.42, 'magOut'), (1.26, 'magIn')]),
    inspect: FirstPersonAct('pistol_inspect', 3.8, cues: [(0.15, 'cloth'), (1.7, 'cloth'), (2.35, 'slideBack'), (2.85, 'slideHome')]),
    clear: [
      FirstPersonAct('pistol_clear', 1.35, at: 0.82, free: 1.1, cues: [(0.29, 'tap'), (0.72, 'slideBack'), (0.82, 'slideHome')]),
    ],
    strikes: [FirstPersonAct('left_jab', 0.52, at: 0.17, free: 0.42, left: true)],
  );

  /// The sample rifle: thirty rounds, shot after shot or one at a time
  /// (its selector), a suppressor and a bipod to fit.
  static const FirstPersonWeapon rifle = FirstPersonWeapon(
    id: 'rifle',
    name: 'Rifle',
    kind: FirstPersonWeaponKind.hitscan,
    damage: 27,
    range: 260,
    interval: 0.095,
    modes: [FirstPersonFireMode.automatic, FirstPersonFireMode.single],
    magazine: 30,
    recoilPitch: 0.014,
    recoilYaw: 0.009,
    kick: 0.007,
    spread: 0.028,
    aimSpread: 0.0015,
    aimTime: 0.22,
    aimFov: 0.66,
    impulse: 7,
    strikeDamage: 45,
    muzzle: (0, 0.5738, 0.0833),
    suppressorLength: 0.128,
    bone: 'Rifle',
    lockBone: 'Rifle_Bolt',
    lockBack: 0.05,
    suppressorBone: 'Rifle_Suppressor',
    bipodBone: 'Rifle_Bipod',
    idle: 'rifle_idle',
    walk: 'rifle_walk',
    sprint: 'rifle_sprint',
    fidget: 'rifle_fidget',
    aim: 'rifle_aim',
    fire: ['rifle_fire'],
    aimFire: 'rifle_aim_fire',
    draw: FirstPersonAct('rifle_draw', 0.5, free: 0.4, cues: [(0.06, 'draw')]),
    ready: FirstPersonAct('rifle_ready', 1.7, free: 1.25, cues: [(0.06, 'draw'), (0.68, 'boltBack'), (0.92, 'boltHome')]),
    holster: FirstPersonAct('rifle_holster', 0.4, free: 0.34),
    reload: FirstPersonAct(
      'rifle_reload', 2.3, at: 1.36, free: 1.85, cues: [(0.45, 'magOut'), (1.35, 'magIn'), (1.59, 'tap')], //
    ),
    reloadEmpty: FirstPersonAct(
      'rifle_reload_empty', 2.6, at: 1.74, free: 2.1, cues: [(0.27, 'magOut'), (1.17, 'magIn'), (1.72, 'boltHome')], //
    ),
    check: FirstPersonAct('rifle_check', 2.5, at: 1.0, cues: [(0.45, 'magOut'), (1.79, 'magIn')]),
    inspect: FirstPersonAct('rifle_inspect', 4.6, cues: [(0.15, 'cloth'), (1.9, 'cloth'), (3.6, 'cloth')]),
    modeSwitch: FirstPersonAct('rifle_mode', 0.8, at: 0.32, free: 0.55, cues: [(0.32, 'selector')]),
    clear: [
      FirstPersonAct('rifle_clear_rack', 1.35, at: 0.68, free: 1.05, cues: [(0.46, 'boltBack'), (0.68, 'boltHome')]),
      FirstPersonAct('rifle_clear_tap', 2.1, at: 1.54, free: 1.85, cues: [(0.94, 'tap'), (1.32, 'boltBack'), (1.54, 'boltHome')]),
    ],
    strikes: [
      FirstPersonAct('rifle_strike_front', 0.85, at: 0.31, free: 0.6),
      FirstPersonAct('rifle_strike_right', 0.85, at: 0.32, free: 0.6),
      FirstPersonAct('rifle_strike_left', 0.85, at: 0.32, free: 0.6),
    ],
    suppress: FirstPersonAct('rifle_suppress_on', 2.8, at: 1.76, free: 2.35, cues: [(0.2, 'cloth'), (1.15, 'screw'), (1.55, 'screw')]),
    unsuppress: FirstPersonAct('rifle_suppress_off', 2.4, at: 1.6, free: 2.0, cues: [(0.58, 'screw'), (0.95, 'screw'), (1.4, 'cloth')]),
    bipodDown: FirstPersonAct('rifle_bipod_down', 1.2, at: 0.6, free: 0.95, cues: [(0.56, 'selector')]),
    bipodUp: FirstPersonAct('rifle_bipod_up', 1.1, at: 0.56, free: 0.9, cues: [(0.56, 'selector')]),
  );

  /// The sample shotgun: nine pellets a shot, six shells loaded one at a
  /// time — firing stops the loading.
  static const FirstPersonWeapon shotgun = FirstPersonWeapon(
    id: 'shotgun',
    name: 'Shotgun',
    kind: FirstPersonWeaponKind.hitscan,
    damage: 13,
    pellets: 9,
    range: 45,
    interval: 0.42,
    magazine: 6,
    recoilPitch: 0.055,
    recoilYaw: 0.012,
    kick: 0.02,
    spread: 0.058,
    aimSpread: 0.036,
    aimTime: 0.2,
    aimFov: 0.8,
    impulse: 5,
    strikeDamage: 50,
    muzzle: (0, 0.585, 0.082),
    bone: 'Shotgun',
    lockBone: 'Shotgun_Bolt',
    lockBack: 0.052,
    idle: 'shotgun_idle',
    walk: 'shotgun_walk',
    sprint: 'shotgun_sprint',
    sprintInBothHands: true,
    fidget: 'shotgun_fidget',
    aim: 'shotgun_aim',
    fire: ['shotgun_fire'],
    aimFire: 'shotgun_aim_fire',
    draw: FirstPersonAct('shotgun_draw', 0.55, free: 0.44, cues: [(0.06, 'draw')]),
    ready: FirstPersonAct('shotgun_ready', 1.7, free: 1.25, cues: [(0.06, 'draw'), (0.66, 'boltBack'), (0.9, 'boltHome')]),
    holster: FirstPersonAct('shotgun_holster', 0.42, free: 0.36),
    reloadEmpty: FirstPersonAct('shotgun_reload_empty', 1.75, at: 1.03, free: 1.6, cues: [(0.68, 'shellIn'), (1.02, 'boltHome')]),
    loadStart: FirstPersonAct('shotgun_reload_start', 0.55, free: 0.5, cues: [(0.1, 'cloth')]),
    loadShell: FirstPersonAct('shotgun_reload_shell', 0.62, at: 0.35, cues: [(0.33, 'shellIn')]),
    loadEnd: FirstPersonAct('shotgun_reload_end', 0.5, free: 0.28),
    inspect: FirstPersonAct('shotgun_inspect', 4.2, cues: [(0.15, 'cloth'), (1.8, 'cloth'), (3.2, 'cloth')]),
    strikes: [FirstPersonAct('shotgun_strike', 0.95, at: 0.36, free: 0.7)],
  );
}

/// The weapons players can hold, by id, and what the free hand does over
/// any of them.
abstract final class FirstPersonWeapons {
  /// Every weapon known: the kit's, and any a game adds.
  static final Map<String, FirstPersonWeapon> all = {
    FirstPersonWeapon.fists.id: FirstPersonWeapon.fists,
    FirstPersonWeapon.pistol.id: FirstPersonWeapon.pistol,
    FirstPersonWeapon.rifle.id: FirstPersonWeapon.rifle,
    FirstPersonWeapon.shotgun.id: FirstPersonWeapon.shotgun,
  };

  /// The weapon [id], or the fists.
  static FirstPersonWeapon of(String id) => all[id] ?? FirstPersonWeapon.fists;

  /// Throwing a grenade: it leaves the hand at [FirstPersonAct.at].
  static FirstPersonAct throwGrenade = const FirstPersonAct(
    'left_throw', 1.0667, at: 0.6, free: 0.9, left: true, cues: [(0.26, 'pin'), (0.56, 'throw')], //
  );

  /// Using a syringe: it goes in at [FirstPersonAct.at].
  static FirstPersonAct useSyringe = const FirstPersonAct(
    'left_heal', 2.5, at: 1.25, free: 2.15, left: true, cues: [(0.3, 'cloth'), (1.24, 'inject')], //
  );

  /// The free hand reaching out to something used: pressed, pushed (a
  /// door) or taken. It touches at [FirstPersonAct.at].
  static FirstPersonAct press = const FirstPersonAct('left_press', 0.7, at: 0.24, left: true);

  /// See [press].
  static FirstPersonAct push = const FirstPersonAct('left_push', 0.9333, at: 0.42, left: true);

  /// See [press].
  static FirstPersonAct grab = const FirstPersonAct('left_grab', 0.8667, at: 0.33, left: true);
}
