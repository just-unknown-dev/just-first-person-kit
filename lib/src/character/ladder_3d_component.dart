import 'package:just_game_engine/just_game_engine.dart';

/// A ladder: give its entity a sensor collider covering where a player
/// climbs it (from the floor to the top rung). A first-person player inside
/// it pressing forward towards [facing] — or off the ground — gets on and
/// climbs: forward is up, back is down, jump lets go. At the top it steps
/// off forward onto what is there.
class Ladder3DComponent extends Component {
  /// A ladder climbed facing [facing] radians about the up axis (0 faces
  /// +Z: the climber looks along +Z, at the rungs).
  Ladder3DComponent({this.facing = 0, this.speedScale = 1});

  /// Which way a climber faces it, radians about the up axis (0: +Z).
  double facing;

  /// The climber's ladder speed times this.
  double speedScale;
}

/// What a surface is made of, for footsteps and landings: give it to an
/// entity with a collider — a floor of `metal`, `wood`, `grass`,
/// `concrete`, `water`… — and the steps on it say so
/// (`FirstPersonFootstep3DEvent.surface`). The names are the game's own.
class Surface3DComponent extends Component {
  /// A surface of [surface].
  Surface3DComponent({this.surface = 'concrete'});

  /// What it is made of.
  String surface;
}
