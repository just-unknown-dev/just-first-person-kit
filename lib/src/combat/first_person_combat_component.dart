import 'package:just_game_engine/just_game_engine.dart';

import 'first_person_weapon.dart';

/// What a first-person combat state is doing.
enum FirstPersonCombatState {
  /// Ready: it may fire, aim, reload, switch.
  ready,

  /// Putting the held item away, to draw [FirstPersonCombatComponent.next].
  holstering,

  /// Drawing the held item.
  drawing,

  /// Reloading.
  reloading,
}

/// A first-person player's arsenal: the items it holds ([items], ids of
/// [FirstPersonWeapons]), which is in its hands, the rounds in each
/// magazine and in reserve. `fire` uses it (a blow, a shot), `aim` raises a
/// gun to the eye, `reload` refills it, `nextItem` and `slot1`… switch.
/// Goes on the player, with its `FirstPersonControllerComponent`.
class FirstPersonCombatComponent extends Component {
  /// An arsenal of [items] (the fists, unless said).
  FirstPersonCombatComponent({
    List<String>? items,
    this.reserve = 36,
    this.fireAction = 'fire',
    this.aimAction = 'aim',
    this.reloadAction = 'reload',
    this.nextAction = 'nextItem',
    this.slotActions = const ['slot1', 'slot2', 'slot3'],
    this.aimToggle = false,
  }) : items = items ?? ['fists'];

  /// The ids of the weapons it holds, in slot order.
  List<String> items;

  /// Spare rounds, shared by its guns.
  int reserve;

  /// The button that fires (and strikes).
  String fireAction;

  /// The button that aims down sights.
  String aimAction;

  /// The button that reloads.
  String reloadAction;

  /// The button that switches to the next item.
  String nextAction;

  /// The buttons that pick slots 1, 2, 3…
  List<String> slotActions;

  /// Whether a press of `aim` aims until the next (else it is held).
  bool aimToggle;

  // ── Runtime, not saved ──────────────────────────────────────────────────

  /// Which of [items] is in its hands.
  int current = 0;

  /// The one it switches to once [current] is put away.
  int next = 0;

  /// What it is doing.
  FirstPersonCombatState state = FirstPersonCombatState.drawing;

  /// Seconds left of [state] (switching, reloading).
  double stateTime = 0.3;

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

  /// Shots fired with an empty magazine (a click).
  int dryFires = 0;

  /// The weapon in its hands.
  FirstPersonWeapon get weapon =>
      FirstPersonWeapons.of(items.isEmpty ? 'fists' : items[current.clamp(0, items.length - 1)]);

  /// Rounds in the held weapon's magazine (0 for fists).
  int get rounds => loaded[weapon.id] ?? 0;
}
