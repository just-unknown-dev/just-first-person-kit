import 'dart:math' as math;

import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine/just_game_engine_3d.dart';

import '../camera/first_person_camera_component.dart';
import '../camera/first_person_view.dart';
import '../character/first_person_controller_component.dart';
import '../character/first_person_events.dart';
import '../combat/first_person_combat_component.dart';
import '../combat/first_person_weapon.dart';
import '../interaction/interaction_components.dart';
import 'hide_bones_3d_modifier.dart';
import 'viewmodel_components.dart';

/// Puts [FirstPersonViewmodelComponent] hands at the camera each rendered
/// frame, once the camera brain has placed it ([SystemPriorities.camera] −
/// 1), and plays their clips.
///
/// The hands sit at the eyes, turned as the view is (roll and all) and
/// half a turn more (their model faces its file's +Z), then lag: a spring
/// behind the view's turns (sway), one behind the body's moves and its
/// landings (inertia); they bob in step with the feet, and draw in near a
/// wall. Aimed down sights, most of that stops. Their lens
/// ([FirstPersonViewmodelComponent.fieldOfView], narrower aimed) is given
/// to [setFieldOfView] — the engine's `Graphics3DSceneRenderer` — every
/// frame.
class FirstPersonViewmodelSystem extends System implements PerFrame {
  /// A system following [camera].
  FirstPersonViewmodelSystem({required this.camera, this.setFieldOfView});

  /// The view the hands are held in.
  final OutputCamera camera;

  /// Gives the hands' field of view (radians) to the renderer.
  final void Function(double fieldOfView)? setFieldOfView;

  EventSubscription? _landings;
  final Map<String, double> _landed = {};

  @override
  int get priority => SystemPriorities.camera - 1;

  @override
  List<Type> get requiredComponents => const [
    TransformComponent,
    ModelComponent,
    AnimationPlayerComponent,
    FirstPersonViewmodelComponent,
  ];

  @override
  void onAddedToWorld() {
    super.onAddedToWorld();
    _landings ??= world.events.on<FirstPersonLanded3DEvent>((e) {
      final name = e.player.name;
      if (name != null) _landed[name] = (_landed[name] ?? 0) + e.fallSpeed;
    });
  }

  @override
  void onRemovedFromWorld() {
    _landings?.cancel();
    _landings = null;
    super.onRemovedFromWorld();
  }

  @override
  void update(double deltaTime) {}

  final Quaternion _view = Quaternion.identity(), _q = Quaternion.identity(), _turn = Quaternion.identity();
  final Vector3 _eye = Vector3.zero(), _right = Vector3.zero(), _down = Vector3.zero(), _fwd = Vector3.zero();
  final Vector3 _local = Vector3.zero();

  @override
  void frame(double deltaTime, double alpha) {
    final dt = deltaTime.clamp(0.0, 0.1);
    camera.orientationInto(_view);
    FirstPersonView.eyeInto(camera, _eye);
    _right.setValues(1, 0, 0);
    _view.rotate(_right);
    _down.setValues(0, 1, 0);
    _view.rotate(_down);
    _fwd.setValues(0, 0, 1);
    _view.rotate(_fwd);
    for (final e in entities) {
      final vm = e.getComponent<FirstPersonViewmodelComponent>()!;
      final t = e.getComponent<TransformComponent>()!;
      final model = e.getComponent<ModelComponent>()!;
      final player = world.findEntityByName(vm.player);
      final controller = player?.getComponent<FirstPersonControllerComponent>();
      final combat = player?.getComponent<FirstPersonCombatComponent>();
      final interactor = player?.getComponent<FirstPersonInteractorComponent>();
      final character = player?.getComponent<CharacterBody3DComponent>();
      final aim = combat?.aim ?? 0;
      if (dt > 0) {
        _sway(vm, aim, dt);
        _inertia(vm, character, controller, aim, dt);
        _tuck(vm, player, dt);
      }
      // Bob, in step with the feet.
      final moving =
          controller != null &&
          controller.isGrounded &&
          !controller.isBusy &&
          controller.stance != FirstPersonStance.sliding &&
          controller.planarSpeed > 0.3;
      final weightWant = moving ? (controller.planarSpeed / controller.walkSpeed).clamp(0.0, 1.6) : 0.0;
      vm.bobWeight += (weightWant - vm.bobWeight) * CameraStage.damp(0.15, dt);
      final s = controller?.stepPhase ?? 0;
      final bob = vm.bob * vm.bobWeight * (1 - 0.85 * aim);
      final bx = 0.011 * bob * math.sin(math.pi * s);
      final by = 0.007 * bob * (0.5 + 0.5 * math.cos(2 * math.pi * s));

      // Where: at the eyes, offset in the view's own axes.
      _local.setValues(
        bx + vm.lag.x,
        by + vm.lag.y + vm.tucked * 0.045,
        vm.lag.z - vm.tucked * 0.11,
      );
      t.position
        ..setFrom(_eye)
        ..addScaled(_right, _local.x)
        ..addScaled(_down, _local.y)
        ..addScaled(_fwd, _local.z);
      // Turned as the view, lagging, then half a turn (their file's +Z).
      _q.setFrom(_view);
      _turn.setEuler(vm.swayPitch - vm.tucked * 0.35, vm.swayYaw, vm.swayYaw * 0.6);
      _q.multiply(_turn);
      _turn.setAxisAngle(0, 1, 0, math.pi);
      _q.multiply(_turn);
      t.setRotation(_q);
      t.settlePrevious();

      final dead = player == null;
      model.visible = !dead;
      setFieldOfView?.call(vm.fieldOfView + (vm.aimFieldOfView - vm.fieldOfView) * aim);
      if (combat != null && controller != null) {
        _animate(e, vm, controller, combat, interactor, dt);
      }
    }
  }

  void _sway(FirstPersonViewmodelComponent vm, double aim, double dt) {
    final yaw = camera.yaw, pitch = camera.pitch;
    final lastYaw = vm.lastYaw, lastPitch = vm.lastPitch;
    vm
      ..lastYaw = yaw
      ..lastPitch = pitch;
    if (lastYaw == null || lastPitch == null) return;
    var dyaw = yaw - lastYaw;
    dyaw = (dyaw + math.pi) % (2 * math.pi) - math.pi;
    final dpitch = pitch - lastPitch;
    final k = vm.sway * (1 - 0.8 * aim);
    // A turn throws the hands the other way; a spring brings them back.
    vm
      ..swayYawSpeed -= dyaw.clamp(-0.25, 0.25) * 9 * k
      ..swayPitchSpeed -= dpitch.clamp(-0.25, 0.25) * 9 * k;
    const stiffness = 150.0, damping = 17.0;
    vm
      ..swayYawSpeed += (-stiffness * vm.swayYaw - damping * vm.swayYawSpeed) * dt
      ..swayPitchSpeed += (-stiffness * vm.swayPitch - damping * vm.swayPitchSpeed) * dt
      ..swayYaw = (vm.swayYaw + vm.swayYawSpeed * dt).clamp(-0.12, 0.12)
      ..swayPitch = (vm.swayPitch + vm.swayPitchSpeed * dt).clamp(-0.1, 0.1);
  }

  void _inertia(
    FirstPersonViewmodelComponent vm,
    CharacterBody3DComponent? character,
    FirstPersonControllerComponent? controller,
    double aim,
    double dt,
  ) {
    final k = vm.inertia * (1 - 0.85 * aim);
    final v = character?.velocity;
    var wantX = 0.0, wantY = 0.0, wantZ = 0.0;
    if (v != null) {
      // Moving one way, the hands trail the other.
      wantX = -(v.x * _right.x + v.z * _right.z) * 0.0045 * k;
      wantZ = -(v.x * _fwd.x + v.z * _fwd.z) * 0.003 * k;
      wantY = -v.y * 0.0035 * k;
    }
    if (controller != null && controller.isSprinting) wantY += 0.012 * k;
    final landed = _landed.remove(vm.player) ?? 0;
    if (landed > 2) vm.lagSpeed.y += math.min(landed * 0.05, 0.6) * k;
    const stiffness = 90.0, damping = 14.0;
    final l = vm.lag, s = vm.lagSpeed;
    s
      ..x += (stiffness * (wantX.clamp(-0.04, 0.04) - l.x) - damping * s.x) * dt
      ..y += (stiffness * (wantY.clamp(-0.05, 0.05) - l.y) - damping * s.y) * dt
      ..z += (stiffness * (wantZ.clamp(-0.03, 0.03) - l.z) - damping * s.z) * dt;
    l.addScaled(s, dt);
  }

  void _tuck(FirstPersonViewmodelComponent vm, Entity? player, double dt) {
    var want = 0.0;
    final system = world.getSystem<Physics3DSystem>();
    if (system != null && vm.tuck > 0) {
      final hit = (_queries ??= Physics3DQueries(system)).raycast(_eye, _fwd, maxDistance: 0.75, ignore: player);
      if (hit != null) want = ((0.75 - hit.distance) / 0.45).clamp(0.0, 1.0) * vm.tuck;
    }
    vm.tucked += (want - vm.tucked) * CameraStage.damp(0.12, dt);
  }

  Physics3DQueries? _queries;

  void _animate(
    Entity e,
    FirstPersonViewmodelComponent vm,
    FirstPersonControllerComponent controller,
    FirstPersonCombatComponent combat,
    FirstPersonInteractorComponent? interactor,
    double dt,
  ) {
    final player = e.getComponent<AnimationPlayerComponent>()!;
    final weapon = combat.weapon;
    final carrying = interactor?.holding != null;
    // What the hands hold shows; the rest is put away.
    final show = carrying || controller.isBusy ? '' : weapon.bone;
    vm.hide.hidden
      ..clear()
      ..addAll({for (final w in FirstPersonWeapons.all.values) if (w.bone.isNotEmpty && w.bone != show) w.bone});
    final stack = player.modifiers ??= PoseModifierStack3D();
    if (!stack.modifiers.contains(vm.hide)) stack.modifiers.add(vm.hide);

    // A one-shot plays to its end unless something more pressing starts.
    if (vm.oneShot.isNotEmpty) {
      vm.oneShotTime += dt;
      if (player.duration > 0 && vm.oneShotTime >= player.duration - 0.02) vm.oneShot = '';
    }
    void once(String clip, {double speed = 1, double fade = 0.08}) {
      if (clip.isEmpty) return;
      player
        ..play(clip, restart: true, fade: fade)
        ..playingLoop = false
        ..playingSpeed = speed;
      vm
        ..clip = clip
        ..oneShot = clip
        ..oneShotTime = 0;
    }

    void loop(String clip, {double speed = 1, double fade = 0.18}) {
      if (clip.isEmpty) return;
      if (vm.clip != clip || vm.oneShot.isNotEmpty) {
        player
          ..play(clip, fade: fade)
          ..playingLoop = true;
        vm
          ..clip = clip
          ..oneShot = '';
      }
      player.playingSpeed = speed;
    }

    // Events first: a shot, a blow, a use, a throw.
    final uses = interactor?.uses ?? 0, throws = interactor?.throws ?? 0;
    if (combat.shots != vm.shotsSeen) {
      vm.shotsSeen = combat.shots;
      if (weapon.kind == FirstPersonWeaponKind.melee && weapon.fire.isNotEmpty) {
        once(weapon.fire[combat.hand % weapon.fire.length], speed: 1.1, fade: 0.05);
      } else {
        final aimed = combat.aim > 0.5 && weapon.aimFire.isNotEmpty;
        once(aimed ? weapon.aimFire : (weapon.fire.isEmpty ? '' : weapon.fire.first), fade: 0.03);
      }
      return;
    }
    if (throws != vm.throwsSeen) {
      vm.throwsSeen = throws;
      once(vm.throwClip);
      return;
    }
    if (uses != vm.usesSeen) {
      vm.usesSeen = uses;
      if (!carrying) {
        once(vm.useClip);
        return;
      }
    }
    if (carrying && !vm.wasCarrying) {
      vm.wasCarrying = true;
      once(vm.carryStartClip);
      return;
    }
    vm.wasCarrying = carrying;

    // States that take the hands over.
    switch (controller.move) {
      case FirstPersonMove.mantling:
      case FirstPersonMove.vaulting:
        if (vm.clip != vm.mantleClip) once(vm.mantleClip, speed: 0.8 / math.max(controller.moveDuration, 0.2));
        return;
      case FirstPersonMove.climbing:
        final climbing = controller.forward.abs() > 0.1;
        loop(vm.ladderClip, speed: climbing ? controller.forward.sign * controller.ladderSpeed / 2.6 : 0);
        return;
      case FirstPersonMove.free:
        break;
    }
    switch (combat.state) {
      case FirstPersonCombatState.holstering:
        if (vm.clip != weapon.holster) once(weapon.holster);
        return;
      case FirstPersonCombatState.drawing:
        if (vm.clip != weapon.draw) once(weapon.draw);
        return;
      case FirstPersonCombatState.reloading:
        if (vm.clip != weapon.reload) {
          once(weapon.reload, speed: 1.6 / math.max(weapon.reloadTime, 0.1));
        }
        return;
      case FirstPersonCombatState.ready:
        break;
    }
    if (vm.oneShot.isNotEmpty) return;
    if (carrying) {
      loop(vm.carryClip);
    } else if (combat.aim > 0.5 && weapon.canAim) {
      loop(weapon.aim, fade: 0.12);
    } else if (controller.isSprinting && weapon.sprint.isNotEmpty) {
      loop(weapon.sprint, speed: controller.planarSpeed / math.max(controller.sprintSpeed, 0.1));
    } else {
      loop(weapon.idle);
    }
  }
}

/// Plays a [FirstPersonBodyComponent] body's clips from its player's
/// controller — standing, walking, running (blended by speed and played at
/// the speed that keeps the feet planted), falling — and hides its bones.
/// Each fixed update, before the animation system moves the clips on.
class FirstPersonBodySystem extends System {
  @override
  int get priority => SystemPriorities.animation + 1;

  @override
  List<Type> get requiredComponents => const [AnimationPlayerComponent, FirstPersonBodyComponent];

  @override
  void update(double deltaTime) {
    for (final e in entities) {
      final body = e.getComponent<FirstPersonBodyComponent>()!;
      final player = e.getComponent<AnimationPlayerComponent>()!;
      final hide = body.hide ??= HideBones3DModifier(body.hidden);
      if (hide.hidden.length != body.hidden.length || !hide.hidden.containsAll(body.hidden)) {
        hide.hidden
          ..clear()
          ..addAll(body.hidden);
      }
      final stack = player.modifiers ??= PoseModifierStack3D();
      if (!stack.modifiers.contains(hide)) stack.modifiers.add(hide);
      final owner = world.findEntityByName(body.player);
      final c = owner?.getComponent<FirstPersonControllerComponent>();
      if (c == null) continue;
      // Looking down, the body slides back: the eyes see past the chest.
      final link = e.getComponent<ParentComponent>();
      if (link != null && body.lookDownShift != 0) {
        final rest = body.restZ ??= link.localPosition.z;
        final pitch = _pitchOf(body.player);
        link.localPosition.z = rest + body.lookDownShift * (-pitch / 1.3).clamp(0.0, 1.0);
      }
      final speed = c.planarSpeed;
      if (!c.isGrounded && c.airTime > 0.15 && !c.isBusy) {
        _play(body, player, body.fallClip, 1);
      } else if (speed < 0.25 || c.isBusy) {
        _play(body, player, body.idleClip, 1);
      } else {
        // Walking or running, whichever is nearer the speed; backwards
        // plays it backwards.
        final run = speed > (body.walkSpeed + body.runSpeed) * 0.5 && c.isSprinting;
        final clip = run ? body.runClip : body.walkClip;
        final made = run ? body.runSpeed : body.walkSpeed;
        final back = c.forward < -0.1 ? -1.0 : 1.0;
        _play(body, player, clip, (speed / made).clamp(0.3, 2.5) * back);
      }
    }
  }

  /// The pitch of [player]'s first-person camera, or 0.
  double _pitchOf(String player) {
    for (final cam in world.query(const [FirstPersonCameraComponent, FirstPersonComponent])) {
      if (cam.getComponent<FirstPersonCameraComponent>()!.player == player) {
        return cam.getComponent<FirstPersonComponent>()!.pitch;
      }
    }
    return 0;
  }

  void _play(FirstPersonBodyComponent body, AnimationPlayerComponent player, String clip, double speed) {
    if (body.clip != clip) {
      player
        ..play(clip, fade: 0.2)
        ..playingLoop = true;
      body.clip = clip;
    }
    player.playingSpeed = speed;
  }
}
