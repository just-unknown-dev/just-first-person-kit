import 'package:just_game_engine/just_game_engine.dart';

import 'first_person_act.dart';
import 'first_person_weapon.dart';

/// What a first-person arsenal is at, in broad strokes
/// ([FirstPersonCombatComponent.doing] has it exactly).
enum FirstPersonCombatState {
  /// Ready: it may fire, aim, reload, switch.
  ready,

  /// Putting the held item away, to draw [FirstPersonCombatComponent.next].
  holstering,

  /// Drawing the held item.
  drawing,

  /// Reloading.
  reloading,

  /// At something else its hands are needed for: a jam, a blow, a grenade,
  /// a syringe, a look at the gun.
  busy,
}

/// A first-person player's arsenal: the items it holds ([items], ids of
/// [FirstPersonWeapons]), which is in its hands, the rounds in each
/// magazine and in reserve, its grenades and syringes. Goes on the player,
/// with its `FirstPersonControllerComponent`.
///
/// `fire` uses the held item (a blow, a shot), `aim` raises a gun to the
/// eye, `reload` refills it (or clears a jam), `nextItem` and `slot1`…
/// switch; `strike` hits with it, `grenade` throws one, `heal` uses a
/// syringe, `fireMode` moves its selector, `attach` fits its suppressor or
/// takes it off, `steady` puts its bipod down on something, `checkRounds`
/// looks into its magazine and `inspect` looks it over. An action the
/// game's controls lack is simply never pressed.
class FirstPersonCombatComponent extends Component {
  /// An arsenal of [items] (the fists, unless said).
  FirstPersonCombatComponent({
    List<String>? items,
    this.reserve = 36,
    this.grenades = 0,
    this.syringes = 0,
    this.healAmount = 60,
    this.grenadeModel = '',
    this.grenadeSpeed = 15,
    this.grenadeFuse = 2.2,
    this.grenadeDamage = 130,
    this.grenadeRadius = 5,
    this.fireAction = 'fire',
    this.aimAction = 'aim',
    this.reloadAction = 'reload',
    this.nextAction = 'nextItem',
    this.slotActions = const ['slot1', 'slot2', 'slot3', 'slot4'],
    this.strikeAction = 'strike',
    this.grenadeAction = 'grenade',
    this.healAction = 'heal',
    this.modeAction = 'fireMode',
    this.attachAction = 'attach',
    this.steadyAction = 'steady',
    this.checkAction = 'checkRounds',
    this.inspectAction = 'inspect',
    this.aimToggle = false,
  }) : items = items ?? ['fists'];

  /// The ids of the weapons it holds, in slot order.
  List<String> items;

  /// Spare rounds, shared by its guns.
  int reserve;

  /// Grenades it has.
  int grenades;

  /// Syringes it has.
  int syringes;

  /// Health a syringe gives back.
  double healAmount;

  /// The model of a grenade in the air ('' for none seen).
  String grenadeModel;

  /// How fast a grenade is thrown, m/s.
  double grenadeSpeed;

  /// Seconds from the throw until it goes off.
  double grenadeFuse;

  /// Health it takes at its centre, less further out.
  double grenadeDamage;

  /// How far it hurts, metres.
  double grenadeRadius;

  /// The button that fires (and strikes, with fists).
  String fireAction;

  /// The button that aims down sights.
  String aimAction;

  /// The button that reloads, and clears a jam.
  String reloadAction;

  /// The button that switches to the next item.
  String nextAction;

  /// The buttons that pick slots 1, 2, 3…
  List<String> slotActions;

  /// The button that strikes with the held gun.
  String strikeAction;

  /// The button that throws a grenade.
  String grenadeAction;

  /// The button that uses a syringe.
  String healAction;

  /// The button that moves the gun's selector.
  String modeAction;

  /// The button that fits the gun's suppressor, and takes it off.
  String attachAction;

  /// The button that rests the gun on its bipod, and folds it.
  String steadyAction;

  /// The button that looks how many rounds are left.
  String checkAction;

  /// The button that looks the gun over.
  String inspectAction;

  /// Whether a press of `aim` aims until the next (else it is held).
  bool aimToggle;

  // ── Runtime, not saved ──────────────────────────────────────────────────

  /// Which of [items] is in its hands.
  int current = 0;

  /// The one it switches to once [current] is put away.
  int next = 0;

  /// What its hands are doing.
  FirstPersonDoing doing = FirstPersonDoing.nothing;

  /// How [doing] is shown and timed, or null for nothing.
  FirstPersonAct? act;

  /// Seconds [act] has gone on.
  double actTime = 0;

  /// Whether [act] has taken effect.
  bool actDone = false;

  /// How many of [act]'s cues have been told.
  int cues = 0;

  /// Acts started so far: the hands start a clip each time it changes.
  int acts = 0;

  /// Whether it has taken anything out yet.
  bool started = false;

  /// What it is at, in broad strokes.
  FirstPersonCombatState get state => switch (doing) {
    FirstPersonDoing.nothing => FirstPersonCombatState.ready,
    FirstPersonDoing.draw => FirstPersonCombatState.drawing,
    FirstPersonDoing.holster => FirstPersonCombatState.holstering,
    FirstPersonDoing.reload ||
    FirstPersonDoing.loadStart ||
    FirstPersonDoing.loadShell ||
    FirstPersonDoing.loadEnd => FirstPersonCombatState.reloading,
    _ => FirstPersonCombatState.busy,
  };

  /// Seconds until it may fire again.
  double cooldown = 0;

  /// A blow under way: seconds until it lands, or a negative number.
  double pendingHit = -1;

  /// How far it is aimed, 0–1.
  double aim = 0;

  /// Whether a toggled aim is on.
  bool aimLatched = false;

  /// Shots fired (and blows thrown) so far: the hands restart a firing
  /// clip each time it changes.
  int shots = 0;

  /// Which hand threw the last blow (0 left, 1 right).
  int hand = 1;

  /// Rounds in each gun's magazine, by id.
  final Map<String, int> loaded = {};

  /// Which of its ways to fire each gun is set to, by id.
  final Map<String, int> modes = {};

  /// How stubborn a jam each jammed gun has, by id: which of
  /// [FirstPersonWeapon.clear] clears it.
  final Map<String, int> jams = {};

  /// How likely each gun is to jam at a shot, by id, over its own
  /// [FirstPersonWeapon.jamChance]: a worn one picked up.
  final Map<String, double> wear = {};

  /// The guns with their suppressor on, by id.
  final Set<String> suppressed = {};

  /// The guns taken out before (the first time, a round is chambered).
  final Set<String> readied = {};

  /// Whether the held gun stands on its bipod.
  bool steadied = false;

  /// Whether there is something under the held gun's bipod to stand on, and
  /// the player stands still enough.
  bool canSteady = false;

  /// Blows struck with a gun so far (each of its kinds in turn).
  int strikes = 0;

  /// Whether to stop loading after the shell in hand.
  bool stopLoading = false;

  /// Seconds since it last looked into its magazine; infinity for never.
  double sinceCheck = double.infinity;

  /// Shots fired with an empty magazine (a click).
  int dryFires = 0;

  /// The weapon in its hands.
  FirstPersonWeapon get weapon =>
      FirstPersonWeapons.of(items.isEmpty ? 'fists' : items[current.clamp(0, items.length - 1)]);

  /// Rounds in the held weapon's magazine (0 for fists).
  int get rounds => loaded[weapon.id] ?? 0;

  /// How the held weapon fires now.
  FirstPersonFireMode get mode {
    final w = weapon;
    return w.modes.isEmpty ? FirstPersonFireMode.single : w.modes[(modes[w.id] ?? 0) % w.modes.length];
  }

  /// Whether the held weapon is jammed.
  bool get isJammed => jams.containsKey(weapon.id);

  /// Whether the held weapon has its suppressor on.
  bool get isSuppressed => suppressed.contains(weapon.id);

  /// Whether the held gun's magazine is empty.
  bool get isEmpty => weapon.magazine > 0 && rounds <= 0;
}
