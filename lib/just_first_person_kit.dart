/// First-person gameplay for just_game_engine in 3D.
///
/// - [FirstPersonControllerComponent]: walks, sprints on stamina, crouches,
///   slides, jumps (coyote time, buffered), climbs onto ledges, vaults,
///   climbs ladders ([Ladder3DComponent]) and leans; footsteps by
///   [Surface3DComponent].
/// - [FirstPersonCameraComponent]: mouse and stick look, eye height, head
///   bob, landing dip, strafe tilt, lean, FOV kick, recoil.
/// - [FirstPersonViewmodelComponent]: hands drawn over the world through
///   their own lens, with sway, inertia, bob and a tuck near walls;
///   [FirstPersonBodyComponent]: the player's own legs and shadow.
/// - [FirstPersonInteractorComponent]: looking at and using things —
///   [Door3DComponent], [ItemPickup3DComponent], [Grabbable3DComponent]
///   (carry and throw), [Interactable3DComponent].
/// - [FirstPersonCombatComponent]: fists and guns ([FirstPersonWeapon]),
///   aiming down sights, recoil, reloads; [Health3DComponent] and
///   [HitReaction3DComponent]; fall damage.
///
/// [FirstPersonKit] installs it all. This library never reaches the
/// editor: its design-time half is `package:just_first_person_kit/editor.dart`.
library;

export 'src/camera/camera.dart';
export 'src/character/character.dart';
export 'src/combat/combat.dart';
export 'src/interaction/interaction.dart';
export 'src/kit/kit.dart';
export 'src/viewmodel/viewmodel.dart';
