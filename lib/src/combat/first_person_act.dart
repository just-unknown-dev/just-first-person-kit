/// Something the hands do that takes a moment — a reload, a look at the
/// gun, a grenade thrown: the clip that shows it, and when in it things
/// happen. All in seconds of the clip as made; [speed] plays it faster.
///
/// The rules run on these times, not on the clip, so a game plays the same
/// with no model loaded (a test, a server).
final class FirstPersonAct {
  /// [clip], [length] seconds long as made.
  const FirstPersonAct(
    this.clip,
    this.length, {
    this._at,
    this._free,
    this.speed = 1,
    this.left = false,
    this.cues = const [],
  });

  /// The hands' clip.
  final String clip;

  /// How long the clip is, as made.
  final double length;

  final double? _at, _free;

  /// How fast it plays: 2 takes half the time.
  final double speed;

  /// Whether the left hand does it alone, over whatever the right holds
  /// (the clip moves the left arm only).
  final bool left;

  /// What is heard, and when: `(0.4, 'magOut')`. Told as
  /// `WeaponCue3DEvent`s; a game gives each its sound.
  final List<(double, String)> cues;

  /// When it takes effect (the magazine is in, the blow lands, the grenade
  /// leaves the hand), as played.
  double get at => (_at ?? _free ?? length) / speed;

  /// When the hands may do something else, as played: the rest of the clip
  /// is them settling.
  double get free => (_free ?? length) / speed;

  /// How long it takes as played.
  double get seconds => length / speed;

  /// This, taking [seconds] in all.
  FirstPersonAct taking(double seconds) =>
      FirstPersonAct(clip, length, at: _at, free: _free, speed: length / seconds, left: left, cues: cues);
}

/// What a player's hands are doing ([FirstPersonAct]s have the times).
enum FirstPersonDoing {
  /// Nothing that keeps them: they may fire, aim, start something.
  nothing,

  /// Taking the item out.
  draw,

  /// Putting it away.
  holster,

  /// Changing its magazine.
  reload,

  /// Loading it one shell at a time: turned over, each shell, turned back.
  loadStart,

  /// See [loadStart].
  loadShell,

  /// See [loadStart].
  loadEnd,

  /// Looking how many rounds are left.
  check,

  /// Looking the gun over.
  inspect,

  /// Moving its selector.
  mode,

  /// Clearing a jam.
  clear,

  /// Striking with it.
  strike,

  /// Fitting a suppressor, or taking it off.
  attach,

  /// Putting its bipod's legs down, or folding them.
  bipod,

  /// Throwing a grenade.
  grenade,

  /// Using a syringe.
  heal,
}
