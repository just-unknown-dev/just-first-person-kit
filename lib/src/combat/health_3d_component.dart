import 'package:just_game_engine/just_game_engine.dart';

/// Health: a player's, an enemy's, a target's. Damage comes through
/// `FirstPersonCombatSystem.damage` (blows, shots, falls) and is told by
/// a [Damaged3DEvent]; at none left, [Died3DEvent]. A player with a
/// `FirstPersonControllerComponent` is put back at its spawn point
/// [respawnTime] seconds after dying, healed; [regenRate] heals it after
/// [regenDelay] seconds without harm.
class Health3DComponent extends Component {
  /// Health of [max].
  Health3DComponent({
    this.max = 100,
    this.regenRate = 0,
    this.regenDelay = 4,
    this.respawnTime = 2.5,
  }) : current = max;

  /// Health when whole.
  double max;

  /// Health won back a second, after [regenDelay]; 0 for none.
  double regenRate;

  /// Seconds without harm before it heals.
  double regenDelay;

  /// Seconds a dead player waits to be put back (a player only).
  double respawnTime;

  // ── Runtime, not saved ──────────────────────────────────────────────────

  /// Health now.
  double current;

  /// Seconds since it was last hurt.
  double sinceHurt = double.infinity;

  /// Seconds since it died, while dead.
  double deadFor = 0;

  /// How hard it was last hurt, 0–1 (a fraction of [max]), fading: what a
  /// screen's red edge shows.
  double hurt = 0;

  /// Whether it has none left.
  bool get isDead => current <= 0;

  /// Its health as a share of [max].
  double get fraction => max <= 0 ? 0 : (current / max).clamp(0.0, 1.0);
}

/// [target] lost [amount] health to [source] (null for a fall) — at
/// [point], pushed along [direction] — with [weapon] ('fall' for a fall).
final class Damaged3DEvent extends GameEvent {
  /// A hit.
  Damaged3DEvent(this.target, this.amount, {this.source, this.point, this.direction, this.weapon = ''});

  /// Who was hurt.
  final Entity target;

  /// How much.
  final double amount;

  /// Who hurt it, or null.
  final Entity? source;

  /// Where it was hit, or null.
  final Vector3? point;

  /// Which way the blow went, or null.
  final Vector3? direction;

  /// With what: a weapon's id, or 'fall'.
  final String weapon;
}

/// [target] has no health left.
final class Died3DEvent extends GameEvent {
  /// [target] died, finished by [source].
  Died3DEvent(this.target, {this.source});

  /// Who.
  final Entity target;

  /// Who finished it, or null.
  final Entity? source;
}

/// Something that reacts to being hit, on an entity with a model playing
/// clips (an `AnimationPlayerComponent`) and [Health3DComponent]: each hit
/// plays [hitClip] then goes back to [idleClip]; at no health left it goes
/// limp (with a `Ragdoll3DComponent`, pushed by the blow) or plays
/// [downClip], and [recoverTime] seconds later it gets up, healed.
class HitReaction3DComponent extends Component {
  /// A reaction.
  HitReaction3DComponent({
    this.idleClip = 'combat_idle',
    this.hitClip = 'hit',
    this.downClip = 'dejected',
    this.recoverTime = 3.5,
  });

  /// What it plays at rest.
  String idleClip;

  /// What it plays when hit.
  String hitClip;

  /// What it plays when beaten, without a ragdoll.
  String downClip;

  /// Seconds down before it gets up again.
  double recoverTime;

  // ── Runtime, not saved ──────────────────────────────────────────────────

  /// Seconds left of the hit clip; 0 when at rest.
  double reacting = 0;

  /// Seconds left down; 0 when standing.
  double down = 0;

  /// Whether going limp made its body a sensor, to be made solid again as
  /// it gets up.
  bool madeSensor = false;
}
