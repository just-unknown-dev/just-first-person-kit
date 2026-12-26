import 'package:just_game_engine/just_game_engine.dart';

/// A grenade out of the hand: [fuse] seconds later it goes off, hurting
/// everything with health within [radius] that nothing shields — [damage]
/// at its centre, less further out — and throwing bodies about
/// (`Exploded3DEvent`). A player's are made by its throw
/// (`FirstPersonCombatComponent.grenadeSpeed`…); one placed in a level
/// goes off [fuse] seconds after the start, or when shot, if it has health.
class Grenade3DComponent extends Component {
  /// A grenade going off in [fuse] seconds.
  Grenade3DComponent({this.fuse = 2.2, this.damage = 130, this.radius = 5, this.impulse = 60});

  /// Seconds until it goes off; 0 for never by itself (a barrel, set off by
  /// what empties its `Health3DComponent`).
  double fuse;

  /// Health it takes at its centre.
  double damage;

  /// How far it hurts, metres.
  double radius;

  /// How hard it throws a body at its centre, N·s.
  double impulse;

  // ── Runtime, not saved ──────────────────────────────────────────────────

  /// Seconds it has burned.
  double burned = 0;

  /// Who threw it, or null.
  Entity? source;
}

/// A grenade (or a barrel) went off at [position], hurting within [radius].
final class Exploded3DEvent extends GameEvent {
  /// An explosion.
  Exploded3DEvent(this.position, this.radius, {this.source});

  /// Where.
  final Vector3 position;

  /// How far it hurt, metres.
  final double radius;

  /// Who set it off, or null.
  final Entity? source;
}
