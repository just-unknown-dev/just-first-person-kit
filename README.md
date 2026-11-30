# just_first_person_kit

First-person gameplay for [just_game_engine](https://engine.justunknown.com/) in 3D. Runs where the engine's 3-D runs: Windows, macOS, Linux, Android and iOS.

| | |
|---|---|
| **Movement** | `FirstPersonControllerComponent`: walk, sprint on stamina, crouch (hold or toggle), slide from a run, jump with coyote time and a buffered press, climb onto ledges and vault low walls (jump against them), ladders (`Ladder3DComponent`), lean round corners (walls cut it short), footsteps by surface (`Surface3DComponent`). |
| **Camera** | `FirstPersonCameraComponent` on a virtual camera with the engine's `FirstPersonComponent`: mouse and stick look, eye height by stance (smoothed over steps and stairs), head bob in step with the feet (`headBob: 0` turns it off), landing dip, strafe tilt, lean, wider at a sprint or a slide, narrower aimed, recoil that mostly comes back. |
| **Hands** | `FirstPersonViewmodelComponent`: a model drawn in the engine's viewmodel layer (`ModelComponent(layer: Model3DLayer.viewmodel)`) through its own lens, so it never sinks into a wall: sway, inertia, bob, a jolt on landing, tucked in near walls; its clips follow the player. |
| **Body** | `FirstPersonBodyComponent`: the player's own body with its head and arms hidden, walking with it; a second copy with `shadowOnly` casts the whole figure's shadow. |
| **Interaction** | `FirstPersonInteractorComponent`: look-at prompts; `Door3DComponent`, `ItemPickup3DComponent`, `Grabbable3DComponent` (carry, drop, throw), `Interactable3DComponent` (the game hears `Interacted3DEvent`). |
| **Combat** | `FirstPersonCombatComponent` and `FirstPersonWeapon`: fists (a jab, then a cross) and a hitscan pistol (aim down sights, spread, recoil, twelve rounds, reloads), switched by slot; `Health3DComponent` (regeneration, respawn), `HitReaction3DComponent` (flinch, ragdoll, get up), fall damage. |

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

The actions it reads, by default: `move`, `look`, `lookStick`, `jump`, `sprint`, `crouch`, `leanLeft`, `leanRight`, `interact`, `fire`, `aim`, `reload`, `nextItem`, `slot1`, `slot2`, `slot3`.

## Events

`FirstPersonJumped3DEvent`, `FirstPersonLanded3DEvent`, `FirstPersonFootstep3DEvent`, `FirstPersonSlid3DEvent`, `FirstPersonMantled3DEvent`, `FirstPersonLadder3DEvent`, `FirstPersonRespawned3DEvent`, `WeaponFired3DEvent`, `Struck3DEvent`, `WeaponHandled3DEvent`, `Damaged3DEvent`, `Died3DEvent`, `Interacted3DEvent`, `DoorMoved3DEvent`, `ItemTaken3DEvent`, `Grabbed3DEvent`.

## The editor

`package:just_first_person_kit/editor.dart` is the design-time half: `FirstPersonModule` gives the Level Designer a "First Person" kit for 3-D scenes, with crates, doors, ladders, switches, the pistol, ammunition, targets and sparring dummies, and scene-tree icons. Import it only from a debug entry point.

## Tests

```
flutter test        # on Jolt: moving, ledges, ladders, leaning, doors, pickups, carrying, fists, the pistol, falls, respawn
```
