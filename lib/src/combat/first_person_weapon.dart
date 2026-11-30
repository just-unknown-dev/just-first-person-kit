/// How a first-person weapon deals its damage.
enum FirstPersonWeaponKind {
  /// Fists: a blow a short way ahead, left and right in turn.
  melee,

  /// A gun whose shot lands at once along the view (a ray).
  hitscan,
}

/// A weapon a first-person player can hold: its damage and handling, and
/// the hands' clips that show it. The kit's own are [fists] and [pistol];
/// a game adds its own to [FirstPersonWeapons.all] (by [id]) and gives
/// players them through `FirstPersonCombatComponent.items`.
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
    this.automatic = false,
    this.magazine = 0,
    this.reloadTime = 0,
    this.recoilPitch = 0,
    this.recoilYaw = 0,
    this.kick = 0,
    this.spread = 0,
    this.aimSpread = 0,
    this.aimTime = 0.18,
    this.aimFov = 0.78,
    this.impulse = 3,
    this.radius = 0,
    this.bone = '',
    this.idle = '',
    this.aim = '',
    this.fire = const [],
    this.aimFire = '',
    this.reload = '',
    this.draw = '',
    this.holster = '',
    this.sprint = '',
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

  /// Fires while the trigger is held.
  final bool automatic;

  /// Rounds a full magazine holds; 0 for none (fists).
  final int magazine;

  /// Seconds a reload takes.
  final double reloadTime;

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

  /// The hands' bone that carries it, shown while it is held ('' for
  /// none).
  final String bone;

  /// The hands' clips: at rest, aimed, firing (melee: one per hand, in
  /// turn), firing aimed, reloading, drawing, putting away, sprinting.
  final String idle, aim, aimFire, reload, draw, holster, sprint;

  /// See [idle]. Melee blows take each in turn.
  final List<String> fire;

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
    draw: 'fists_draw',
    holster: 'fists_holster',
    sprint: 'fists_sprint',
  );

  /// The sample pistol: semi-automatic, twelve rounds.
  static const FirstPersonWeapon pistol = FirstPersonWeapon(
    id: 'pistol',
    name: 'Pistol',
    kind: FirstPersonWeaponKind.hitscan,
    damage: 34,
    range: 150,
    interval: 0.16,
    magazine: 12,
    reloadTime: 1.6,
    recoilPitch: 0.03,
    recoilYaw: 0.008,
    kick: 0.012,
    spread: 0.022,
    aimSpread: 0.002,
    aimTime: 0.16,
    aimFov: 0.76,
    impulse: 6,
    bone: 'Pistol',
    idle: 'pistol_idle',
    aim: 'pistol_aim',
    fire: ['pistol_fire'],
    aimFire: 'pistol_aim_fire',
    reload: 'pistol_reload',
    draw: 'pistol_draw',
    holster: 'pistol_holster',
    sprint: 'pistol_sprint',
  );
}

/// The weapons players can hold, by id.
abstract final class FirstPersonWeapons {
  /// Every weapon known: the kit's, and any a game adds.
  static final Map<String, FirstPersonWeapon> all = {
    FirstPersonWeapon.fists.id: FirstPersonWeapon.fists,
    FirstPersonWeapon.pistol.id: FirstPersonWeapon.pistol,
  };

  /// The weapon [id], or the fists.
  static FirstPersonWeapon of(String id) => all[id] ?? FirstPersonWeapon.fists;
}
