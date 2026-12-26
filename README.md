# just_first_person_kit

First-person gameplay for [just_game_engine](https://engine.justunknown.com/) in 3D. Runs where the engine's 3-D runs: Windows, macOS, Linux, Android, iOS, and a browser with WebGL 2.

| | |
|---|---|
| **Movement** | `FirstPersonControllerComponent`: walk, sprint on stamina, crouch (hold or toggle), slide from a run, jump with coyote time and a buffered press, climb onto ledges and vault low walls (jump against them), ladders (`Ladder3DComponent`), lean round corners (walls cut it short), footsteps by surface (`Surface3DComponent`). |
| **Camera** | `FirstPersonCameraComponent` on a virtual camera with the engine's `FirstPersonComponent`: mouse and stick look, eye height by stance (smoothed over steps and stairs), head bob in step with the feet (`headBob: 0` turns it off), landing dip, strafe tilt, lean, wider at a sprint or a slide, narrower aimed, recoil that mostly comes back. |
| **Hands** | `FirstPersonViewmodelComponent`: a model drawn in the engine's viewmodel layer (`ModelComponent(layer: Model3DLayer.viewmodel)`) through its own lens, so it never sinks into a wall: sway, inertia, bob, a jolt on landing, tucked in near walls; its clips follow the player (a walk in step with the feet, a fidget at rest, the free hand reaching out to a door or a switch over the gun). |
| **Body** | `FirstPersonBodyComponent`: the player's own body with its head and arms hidden, walking with it; a second copy with `shadowOnly` casts the whole figure's shadow. |
| **Interaction** | `FirstPersonInteractorComponent`: look-at prompts; `Door3DComponent`, `ItemPickup3DComponent`, `Grabbable3DComponent` (carry, drop, throw), `Interactable3DComponent` (the game hears `Interacted3DEvent`). |
| **Combat** | `FirstPersonCombatComponent` and `FirstPersonWeapon`: fists (a jab, then a cross), a pistol, an automatic rifle and a shotgun (aim down sights, spread, recoil; reloads with a round chambered, from empty and shell by shell; jams; blows; a suppressor and a bipod on the rifle), switched by slot; grenades and explosive barrels (`Grenade3DComponent`), healing syringes; `Health3DComponent` (regeneration, respawn), `HitReaction3DComponent` (flinch, ragdoll, get up), fall damage. |

## Setup

```dart
final engine = Engine(config: EngineConfig(
  extensions: [FirstPersonKit.extension],
  services: [Graphics3D(), Physics3D()],
));
await engine.initialize();
engine.camera.brain.updateMode = CameraUpdateMode.frame;
FirstPersonKit.registerSystems(
  engine.world,
  input: engine.input,
  camera: engine.camera.mainCamera,
  setViewmodelFieldOfView: (fov) {
    final g = engine.graphics3D;
    if (g != null && g.isStarted) g.sceneRenderer.viewmodelFieldOfView = fov;
  },
);
```

The game's pubspec builds Jolt (`hooks: user_defines: just_jolt: build: true`).

A player is five entities (the first-person template writes them):

- **Player**: `CharacterBody3DComponent`, `FirstPersonControllerComponent`, `FirstPersonInteractorComponent`, `FirstPersonCombatComponent`, `Health3DComponent`, `InputComponent`.
- **Camera**: `VirtualCameraComponent(follow: Player)`, `FirstPersonComponent`, `FirstPersonCameraComponent`.
- **Hands**: `ModelComponent(layer: viewmodel, castShadows: false)`, `AnimationPlayerComponent`, `FirstPersonViewmodelComponent`. The model's origin is at the eyes, facing its file's +Z.
- **Body** and **Shadow**: children of the Player, each a `ModelComponent` of the character and `FirstPersonBodyComponent`; the Shadow's model is `shadowOnly` and hides nothing.

The actions it reads, by default: `move`, `look`, `lookStick`, `jump`, `sprint`, `crouch`, `leanLeft`, `leanRight`, `interact`, `fire`, `aim`, `reload`, `nextItem`, `slot1` to `slot4`, `strike`, `grenade`, `heal`, `fireMode`, `attach` (the suppressor), `steady` (the bipod), `checkRounds`, `inspect`. One a game's controls do not have is never pressed.

## Weapons and their clips

A `FirstPersonWeapon` names the hands' clips that go on (idle, walk, sprint, aim) and describes what they do once as `FirstPersonAct`s:

```dart
reload: FirstPersonAct(
  'rifle_reload', 2.3,           // the clip and how long it is
  at: 1.36,                      // the rounds are in: broken off before this, they are not
  free: 1.85,                    // the hands can do the next thing
  cues: [(0.45, 'magOut'), (1.35, 'magIn'), (1.59, 'tap')],   // told by WeaponCue3DEvent
),
```

The rules run on these times, so they are the same with other hands, or with none in a test. `FirstPersonAct.taking(seconds)` plays one faster or slower. A weapon without an act cannot do that thing; add your own to `FirstPersonWeapons.all`.

## Events

`FirstPersonJumped3DEvent`, `FirstPersonLanded3DEvent`, `FirstPersonFootstep3DEvent`, `FirstPersonSlid3DEvent`, `FirstPersonMantled3DEvent`, `FirstPersonLadder3DEvent`, `FirstPersonRespawned3DEvent`, `WeaponFired3DEvent`, `Struck3DEvent`, `WeaponHandled3DEvent`, `WeaponCue3DEvent`, `GrenadeThrown3DEvent`, `Exploded3DEvent`, `Damaged3DEvent`, `Died3DEvent`, `Interacted3DEvent`, `DoorMoved3DEvent`, `ItemTaken3DEvent`, `Grabbed3DEvent`.

## The editor

`package:just_first_person_kit/editor.dart` is the design-time half: `FirstPersonModule` gives the Level Designer a "First Person" kit for 3-D scenes, with crates, doors, ladders, switches, the guns, ammunition, grenades, syringes, explosive barrels, targets and sparring dummies, and scene-tree icons. Import it only from a debug entry point.

## Tests

```
flutter test        # on Jolt: moving, ledges, ladders, leaning, doors, pickups, carrying, fists, the guns and all they do, grenades, falls, respawn; the hands' clips
```
