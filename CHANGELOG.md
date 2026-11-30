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
