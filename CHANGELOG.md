## 0.2.0-beta.1

- Two more sample weapons, `FirstPersonWeapon.rifle` (thirty rounds, automatic or a shot a press: `FirstPersonFireMode`, `fireMode`) and `FirstPersonWeapon.shotgun` (nine pellets, told as one hit an entity; six shells loaded one at a time, which firing stops). The weapons' clips are in the first-person template's `fp_arms.glb`.
- `FirstPersonAct`: everything the hands do once — drawing, holstering, each kind of reload, clearing a jam, a blow — says when it takes effect (`at`), when the hands are free (`free`) and what is heard on the way (`cues`, told by the new `WeaponCue3DEvent`). The rules run on these times, not on the clips, so they hold without a model. `FirstPersonWeapon.reloadTime` now comes from its acts, and `automatic` gave way to `modes`.
- Reloading with a round in the chamber is shorter than from empty. The first time out a gun is made ready (a round chambered), after that just drawn.
- Jams: `FirstPersonWeapon.jamChance` (0 by default), or a worn gun picked up (`ItemPickup3DComponent.jamChance`); reload clears one and the stuck round is lost.
- Blows with the gun, or the free hand with a pistol (`strike`); looking the gun over (`inspect`), at its rounds (`checkRounds`; `sinceCheck` for a HUD); fitting a suppressor (`attach`; `WeaponFired3DEvent.suppressed`) and folding a bipod down where there is something under the gun to rest it on (`steady`, `canSteady`), for less recoil.
- Grenades (`grenade`; `Grenade3DComponent`, `Exploded3DEvent`), hurting what no wall shields and pushing bodies away; with a fuse of 0 the same component is an explosive barrel. Syringes (`heal`) heal once they are in. Both are taken as pickups.
- The free hand reaches out to what is used: pressed, pushed or taken (`FirstPersonUse`), over whatever the other hand holds; the thing gives after `FirstPersonInteractorComponent.touchTime` (0.24 s; 0 for at once, as before).
- `FirstPersonViewmodelComponent`: a walk clip in step with the feet, a fidget after `fidgetAfter` seconds at rest, springs for jumping, crouching, stopping and strafing, parts of the gun held back on an empty magazine (`HeldItem3DModifier`), and the clips' own turns of the view (`cameraMotion`, off with the head bob).
- `FirstPersonWeapon.muzzle` and `FirstPersonViewmodelComponent.muzzleInto`: where the muzzle is seen in the world, with the hands' lens and the gun's recoil, for a flash.
- The view's kick, the landing's dip and the hands' sway are the same at any frame rate. Below about 17 frames a second a shot's kick used to swing further instead of settling, and automatic fire threw the view about.
- `FirstPersonWeapon.sprintInBothHands` (the shotgun): sprinting, it is held as when walking while the left hand uses a syringe, throws or reaches out, which used to go through it.
- Prefabs: rifle, shotgun, grenades, syringe, explosive barrel.
- The new actions, read only where a game's controls have them: `strike`, `grenade`, `heal`, `fireMode`, `attach`, `steady`, `checkRounds`, `inspect`, `slot4`.

## 0.1.0-beta.1

First release.

- `FirstPersonControllerComponent` and its system: camera-relative walking, sprinting on stamina, crouching (toggle or hold), sliding from a run (faster downhill), jumping with coyote time and a buffered press, climbing onto ledges and vaulting low walls (a jump against them, also caught in the air), ladders (`Ladder3DComponent`), leaning cut short by walls, footsteps by `Surface3DComponent`, fall limit and respawn.
- `FirstPersonCameraComponent`, `FirstPersonLookSystem` and `FirstPersonFeelStage`: mouse and stick look with sensitivity, aimed sensitivity, invert and smoothing; eye height by stance, smoothed over steps; head bob in step with the feet (0 turns it off); landing dip; strafe tilt; lean; a wider view sprinting or sliding, narrower aimed; recoil with recovery and a visual kick.
- `FirstPersonViewmodelComponent` and its system: hands drawn in the engine's viewmodel layer through their own lens, with sway, inertia, bob, landing jolt and a tuck near walls; clips chosen from what the player does; items on their own bones, hidden when put away (`HideBones3DModifier`).
- `FirstPersonBodyComponent`: the player's own body, head and arms hidden, walking and running with it; a shadow-only copy for the whole figure's shadow.
- `FirstPersonInteractorComponent` and its system: look-at prompts; `Door3DComponent` (opens away from the player, locks, closes by itself), `ItemPickup3DComponent`, `Grabbable3DComponent` (carry, drop, throw), `Interactable3DComponent`.
- `FirstPersonCombatComponent` and its system: `FirstPersonWeapon` data (fists: alternating jabs and crosses; a hitscan pistol: twelve rounds, reloads, aim down sights, spread, recoil), switching by slot or next, `Health3DComponent` with regeneration and respawn, `HitReaction3DComponent` (flinch, ragdoll, get up), fall damage.
- Through a shift of the world's floating origin, the player's spawn point and the ends of a climb or vault under way move with the world.
- `FirstPersonModule`: prefabs (crate, door, ladder, switch, pistol, ammo, target, sparring dummy) and scene-tree icons.
