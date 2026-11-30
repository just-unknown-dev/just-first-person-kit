import 'package:just_game_engine/just_game_engine.dart';

/// A first-person player left the ground in a jump.
final class FirstPersonJumped3DEvent extends GameEvent {
  /// [player] jumped.
  FirstPersonJumped3DEvent(this.player);

  /// Who.
  final Entity player;
}

/// A first-person player came down on the ground after being in the air.
final class FirstPersonLanded3DEvent extends GameEvent {
  /// [player] landed, falling at [fallSpeed] m/s, on [surface].
  FirstPersonLanded3DEvent(this.player, this.fallSpeed, this.surface);

  /// Who.
  final Entity player;

  /// How fast it was falling, m/s (the fastest on the way down): small for
  /// a step down, large for a long fall. Fall damage reads it.
  final double fallSpeed;

  /// What it landed on ([Surface3DComponent]), or ''.
  final String surface;
}

/// A first-person player's foot came down.
final class FirstPersonFootstep3DEvent extends GameEvent {
  /// [player] stepped on [surface], [loudness] 0–1 (a crouch is quiet, a
  /// sprint loud).
  FirstPersonFootstep3DEvent(this.player, this.surface, this.loudness);

  /// Who.
  final Entity player;

  /// What it stepped on ([Surface3DComponent]), or ''.
  final String surface;

  /// How loud, 0–1.
  final double loudness;
}

/// A first-person player started a slide.
final class FirstPersonSlid3DEvent extends GameEvent {
  /// [player] slid.
  FirstPersonSlid3DEvent(this.player);

  /// Who.
  final Entity player;
}

/// A first-person player began climbing onto a ledge, or vaulting.
final class FirstPersonMantled3DEvent extends GameEvent {
  /// [player] climbs ([vault] false) or vaults, rising [height] metres.
  FirstPersonMantled3DEvent(this.player, {required this.vault, required this.height});

  /// Who.
  final Entity player;

  /// Over something low, rather than up onto it.
  final bool vault;

  /// How high the top is above its feet.
  final double height;
}

/// A first-person player got on ([on]) or off a ladder.
final class FirstPersonLadder3DEvent extends GameEvent {
  /// [player] got on or off [ladder].
  FirstPersonLadder3DEvent(this.player, this.ladder, {required this.on});

  /// Who.
  final Entity player;

  /// Which ladder.
  final Entity ladder;

  /// On, or off.
  final bool on;
}

/// A first-person player was put back at its spawn point (after a fall, or
/// after dying).
final class FirstPersonRespawned3DEvent extends GameEvent {
  /// [player] was put back.
  FirstPersonRespawned3DEvent(this.player);

  /// Who.
  final Entity player;
}
