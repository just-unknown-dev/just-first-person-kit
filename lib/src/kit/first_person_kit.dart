import 'package:just_game_engine/just_game_engine.dart';

import '../camera/camera.dart';
import '../character/character.dart';
import '../combat/combat.dart';
import '../interaction/interaction.dart';
import '../viewmodel/viewmodel.dart';
import 'first_person_definitions.dart';

/// The first-person kit's front door.
///
/// ```dart
/// final engine = Engine(config: EngineConfig(
///   extensions: [FirstPersonKit.extension],
///   services: [Graphics3D(), Physics3D()],
/// ));
/// await engine.initialize();
/// FirstPersonKit.registerSystems(
///   engine.world,
///   input: engine.input,
///   camera: engine.camera.mainCamera,
///   setViewmodelFieldOfView: (fov) => engine.graphics3D?.sceneRenderer.viewmodelFieldOfView = fov,
/// );
/// ```
///
/// `Graphics3D` and `Physics3D` are in
/// `package:just_game_engine/just_game_engine_3d.dart`; the game's pubspec
/// builds Jolt (`hooks: user_defines: just_jolt: build: true`).
abstract final class FirstPersonKit {
  /// Give it to the engine: the kit's components (saved, loaded, shown in
  /// the editor), its camera's feel (a stage every camera brain runs) and
  /// its animator bindings.
  static const ContextExtension extension = _FirstPersonKitExtension();

  /// What [extension] does, for a context of your own.
  static void install(EngineContext context) {
    context.install(BuiltInComponents.extension);
    context.definitions.registerAll(FirstPersonDefinitions.all, ifAbsent: true);
    context.cameraRegistries.stages.register(const FirstPersonFeelStage(), override: true);
    registerAnimatorBindings(context.animatorBindings);
  }

  /// Animator parameters a first-person character's graph can read:
  /// `planarSpeed`, `grounded`, `crouching`, `sliding`, `sprinting`,
  /// `climbing` and `mantling`.
  static void registerAnimatorBindings(AnimatorBindings bindings) {
    FirstPersonControllerComponent? of(Entity e) => e.getComponent<FirstPersonControllerComponent>();
    bindings.register('planarSpeed', (e) => of(e)?.planarSpeed);
    bindings.register('grounded', (e) => of(e)?.isGrounded);
    bindings.register('crouching', (e) => of(e)?.stance == FirstPersonStance.crouching);
    bindings.register('sliding', (e) => of(e)?.stance == FirstPersonStance.sliding);
    bindings.register('sprinting', (e) => of(e)?.isSprinting);
    bindings.register('climbing', (e) => of(e)?.move == FirstPersonMove.climbing);
    bindings.register('mantling', (e) {
      final c = of(e);
      return c == null ? null : c.move == FirstPersonMove.mantling || c.move == FirstPersonMove.vaulting;
    });
  }

  /// The kit's systems: moving players relative to [camera], turning
  /// cameras with player [player]'s look actions (the shared ones when it
  /// has none), the hands (their lens given to [setViewmodelFieldOfView])
  /// and the body, reaching into the world, and combat.
  static List<System> systems({
    required InputService input,
    required OutputCamera camera,
    void Function(double fieldOfView)? setViewmodelFieldOfView,
    int player = 0,
  }) {
    final actions = input.actionsFor(player) ?? input.actions;
    return [
      FirstPersonControllerSystem(cameraYaw: () => camera.yaw),
      FirstPersonInteractionSystem(camera: camera),
      FirstPersonCombatSystem(camera: camera),
      FirstPersonBodySystem(),
      // Its look reader is made as it joins the world.
      FirstPersonLookSystem(actions: actions),
      FirstPersonViewmodelSystem(camera: camera, setFieldOfView: setViewmodelFieldOfView),
    ];
  }

  /// Adds [systems] to [world].
  static void registerSystems(
    World world, {
    required InputService input,
    required OutputCamera camera,
    void Function(double fieldOfView)? setViewmodelFieldOfView,
    int player = 0,
  }) {
    for (final system in systems(
      input: input,
      camera: camera,
      setViewmodelFieldOfView: setViewmodelFieldOfView,
      player: player,
    )) {
      world.addSystem(system);
    }
  }
}

final class _FirstPersonKitExtension implements RefreshableExtension {
  const _FirstPersonKitExtension();

  @override
  String get id => 'just_first_person_kit';

  @override
  void install(EngineContext context) => FirstPersonKit.install(context);

  @override
  void refresh(EngineContext context) {
    context.definitions.refresh(FirstPersonDefinitions.all);
    context.cameraRegistries.stages.register(const FirstPersonFeelStage(), override: true);
    FirstPersonKit.registerAnimatorBindings(context.animatorBindings);
  }
}
