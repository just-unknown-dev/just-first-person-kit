import 'dart:math' as math;

import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine/just_game_engine_3d.dart';

import '../camera/first_person_camera_component.dart';
import '../camera/first_person_view.dart';
import '../camera/spring.dart';
import '../character/first_person_controller_component.dart';
import '../character/first_person_events.dart';
import '../combat/first_person_act.dart';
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
/// wall. They take jumps, landings, crouches and stops with a lean of their
/// own. Aimed down sights, most of that stops. What their clips have the
/// view do goes to the player's camera. Their lens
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
        if (controller != null) _lean(vm, controller, aim, dt);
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
      // A clip that walks has most of it already.
      final walks = combat != null && vm.clip.isNotEmpty && vm.clip == combat.weapon.walk;
      final bob = vm.bob * vm.bobWeight * (1 - 0.85 * aim) * (walks ? 0.35 : 1);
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
      _turn.setEuler(vm.swayPitch - vm.tucked * 0.35 + vm.tilt.x, vm.swayYaw + vm.tilt.y, vm.swayYaw * 0.6 + vm.tilt.z);
      _q.multiply(_turn);
      _turn.setAxisAngle(0, 1, 0, math.pi);
      _q.multiply(_turn);
      t.setRotation(_q);
      t.settlePrevious();
      vm.item
        ..eye.setFrom(_eye)
        ..right.setFrom(_right)
        ..down.setFrom(_down)
        ..ahead.setFrom(_fwd);

      final dead = player == null;
      model.visible = !dead;
      vm.lens = vm.fieldOfView + (vm.aimFieldOfView - vm.fieldOfView) * aim;
      setFieldOfView?.call(vm.lens);
      if (combat != null && controller != null) {
        _animate(e, vm, controller, combat, interactor, dt);
      }
      _turnView(vm);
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
    final (y, ySpeed) = Spring.step(vm.swayYaw, vm.swayYawSpeed, dt, stiffness: 150, damping: 17);
    final (p, pSpeed) = Spring.step(vm.swayPitch, vm.swayPitchSpeed, dt, stiffness: 150, damping: 17);
    vm
      ..swayYaw = y.clamp(-0.12, 0.12)
      ..swayYawSpeed = ySpeed
      ..swayPitch = p.clamp(-0.1, 0.1)
      ..swayPitchSpeed = pSpeed;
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
    // Held in one hand, it sinks a little.
    if (vm.leftFor > 0) wantY += 0.016 * k;
    final landed = _landed.remove(vm.player) ?? 0;
    if (landed > 2) vm.lagSpeed.y += math.min(landed * 0.05, 0.6) * k;
    _spring(
      vm.lag,
      vm.lagSpeed,
      dt,
      stiffness: 90,
      damping: 14,
      x: wantX.clamp(-0.04, 0.04),
      y: wantY.clamp(-0.05, 0.05),
      z: wantZ.clamp(-0.03, 0.03),
    );
  }

  /// [at], moving at [speed], sprung to ([x], [y], [z]).
  static void _spring(
    Vector3 at,
    Vector3 speed,
    double dt, {
    required double stiffness,
    required double damping,
    required double x,
    required double y,
    required double z,
  }) {
    final (ax, sx) = Spring.step(at.x, speed.x, dt, to: x, stiffness: stiffness, damping: damping);
    final (ay, sy) = Spring.step(at.y, speed.y, dt, to: y, stiffness: stiffness, damping: damping);
    final (az, sz) = Spring.step(at.z, speed.z, dt, to: z, stiffness: stiffness, damping: damping);
    at.setValues(ax, ay, az);
    speed.setValues(sx, sy, sz);
  }

  /// The hands' lean: kicked by a jump, a landing, a crouch, a stand and a
  /// stop, held into a strafe and while one hand holds the gun alone.
  void _lean(FirstPersonViewmodelComponent vm, FirstPersonControllerComponent c, double aim, double dt) {
    final k = vm.inertia * (1 - 0.8 * aim);
    final s = vm.tiltSpeed;
    final low = c.stance != FirstPersonStance.standing;
    if (c.isJumping && !vm.wasJumping) {
      s
        ..x += 1.1 * k
        ..z -= 0.5 * k;
      vm.lagSpeed.y += 0.22 * k;
    }
    if (low != vm.wasLow) {
      s
        ..x += (low ? -0.8 : 0.7) * k
        ..z += (low ? -1.1 : 0.8) * k;
      vm.lagSpeed.y += (low ? -0.18 : 0.2) * k;
    }
    if (c.isGrounded && vm.lastSpeed > 3 && c.planarSpeed < 1) {
      // A dead stop: they swing on.
      s.x += 0.55 * k;
      vm.lagSpeed.z += 0.22 * k;
      vm.lastSpeed = 0;
    } else {
      vm.lastSpeed += (c.planarSpeed - vm.lastSpeed) * CameraStage.damp(0.1, dt);
    }
    vm
      ..wasJumping = c.isJumping
      ..wasLow = low;
    final rollWant = (c.isGrounded ? c.strafe * 0.035 : 0.0) + (c.lean * 0.05) + (vm.leftFor > 0 ? 0.05 : 0.0);
    final pitchWant = c.isGrounded || c.isBusy ? 0.0 : -0.03;
    _spring(vm.tilt, s, dt, stiffness: 95, damping: 13, x: pitchWant * k, y: 0, z: rollWant * k);
  }

  /// Gives the camera the turns the hands' clips have in them.
  void _turnView(FirstPersonViewmodelComponent vm) {
    for (final e in world.query(const [FirstPersonCameraComponent])) {
      final c = e.getComponent<FirstPersonCameraComponent>()!;
      if (c.player != vm.player) continue;
      final k = vm.cameraMotion * c.headBob.clamp(0.0, 1.0);
      c
        ..clipPitch = vm.item.viewPitch * k
        ..clipYaw = vm.item.viewYaw * k
        ..clipRoll = vm.item.viewRoll * k;
    }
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
    _parts(vm, player, combat, away: carrying || controller.isBusy);

    // A one-shot plays to its end unless something more pressing starts.
    if (vm.oneShot.isNotEmpty) {
      vm.oneShotTime += dt * player.playingSpeed.abs();
      if (player.duration > 0 && vm.oneShotTime >= player.duration - 0.02) vm.oneShot = '';
    }
    void once(
      String clip, {
      double speed = 1,
      double fade = 0.08,
      bool aim = false,
      bool run = false,
      bool walk = false,
    }) {
      if (clip.isEmpty) return;
      player
        ..play(clip, restart: true, fade: fade)
        ..playingLoop = false
        ..playingSpeed = speed;
      vm
        ..clip = clip
        ..act = null
        ..oneShot = clip
        ..oneShotTime = 0
        ..yieldsToAim = aim
        ..yieldsToRun = run
        ..yieldsToWalk = walk
        ..restedFor = 0;
    }

    void loop(String clip, {double speed = 1, double fade = 0.18, double startAt = 0}) {
      if (clip.isEmpty) return;
      if (vm.clip != clip || vm.oneShot.isNotEmpty) {
        player
          ..play(clip, fade: fade)
          ..playingLoop = true
          ..startAt = startAt;
        vm
          ..clip = clip
          ..act = null
          ..oneShot = '';
      }
      player.playingSpeed = speed;
    }

    _leftHand(vm, player, dt);

    // Events first: a shot, a blow, a use, a throw.
    final uses = interactor?.uses ?? 0, throws = interactor?.throws ?? 0;
    if (combat.shots != vm.shotsSeen) {
      vm.shotsSeen = combat.shots;
      if (weapon.kind == FirstPersonWeaponKind.melee && weapon.fire.isNotEmpty) {
        once(weapon.fire[combat.hand % weapon.fire.length], speed: 1.1, fade: 0.05);
      } else {
        final aimed = combat.aim > 0.5 && weapon.aimFire.isNotEmpty;
        // Back to the eye, or down from it, without waiting for the end.
        once(aimed ? weapon.aimFire : (weapon.fire.isEmpty ? '' : weapon.fire.first), fade: 0.03, aim: !aimed, run: true);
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
      final kind = interactor?.useKind ?? FirstPersonUse.press;
      final grabbing = kind == FirstPersonUse.take && carrying;
      if (!grabbing && combat.doing == FirstPersonDoing.nothing) {
        if (weapon.bone.isEmpty && kind == FirstPersonUse.press) {
          once(vm.useClip, run: true);
          return;
        }
        final act = switch (kind) {
          FirstPersonUse.press => FirstPersonWeapons.press,
          FirstPersonUse.push => FirstPersonWeapons.push,
          FirstPersonUse.take => FirstPersonWeapons.grab,
        };
        // As fast as its touch comes when the thing gives.
        final touch = interactor?.touchTime ?? 0;
        _startLeft(vm, player, act.clip, act.length, touch > 0 ? (act.at / touch).clamp(0.5, 2.5) : 1.5);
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
    // What the arsenal is at: each act has its clip.
    final act = combat.act;
    if (combat.acts != vm.actsSeen) {
      vm.actsSeen = combat.acts;
      if (act != null) {
        if (act.left) {
          _startLeft(vm, player, act.clip, act.length, act.speed);
        } else {
          final out = combat.doing == FirstPersonDoing.draw;
          once(act.clip, speed: act.speed, fade: out ? 0 : (combat.doing == FirstPersonDoing.loadShell ? 0.04 : 0.1));
          vm.act = act;
          return;
        }
      }
    }
    if (vm.act != null && !identical(vm.act, act)) {
      // Done, or broken off: broken off, its clip goes at once.
      final brokenOff = vm.oneShotTime < (vm.act!.free * vm.act!.speed) - 0.05;
      vm
        ..act = null
        ..yieldsToAim = true
        ..yieldsToRun = true;
      if (brokenOff) vm.oneShot = '';
    }

    final aiming = combat.aim > 0.5 && weapon.canAim;
    // Run with across the body, a gun is in the way of a left hand that is
    // at something else.
    final running =
        controller.isSprinting && weapon.sprint.isNotEmpty && !(weapon.sprintInBothHands && vm.leftFor > 0);
    final walking =
        weapon.walk.isNotEmpty &&
        controller.isGrounded &&
        controller.stance != FirstPersonStance.sliding &&
        controller.planarSpeed > (vm.clip == weapon.walk ? 0.35 : 0.7);
    if (vm.oneShot.isNotEmpty) {
      final gives =
          (vm.yieldsToAim && combat.aim > 0.1 && combat.aimLatched) ||
          (vm.yieldsToRun && running) ||
          (vm.yieldsToWalk && walking);
      if (!gives) return;
    }
    if (carrying) {
      loop(vm.carryClip);
    } else if (aiming || (vm.oneShot.isNotEmpty && vm.yieldsToAim && combat.aimLatched && weapon.canAim)) {
      loop(weapon.aim, fade: 0.12);
    } else if (running) {
      loop(weapon.sprint, speed: controller.planarSpeed / math.max(controller.sprintSpeed, 0.1));
    } else if (walking) {
      _walk(vm, player, controller, weapon, loop, dt);
    } else {
      loop(weapon.idle, fade: 0.25);
      vm.restedFor += dt;
      final still = combat.aim <= 0 && vm.leftFor <= 0 && !combat.steadied;
      if (!still) vm.restedFor = 0;
      if (vm.fidgetAfter > 0 && vm.restedFor > vm.fidgetAfter && weapon.fidget.isNotEmpty) {
        once(weapon.fidget, fade: 0.2, aim: true, run: true, walk: true);
      }
      return;
    }
    vm.restedFor = 0;
  }

  /// Walking, in step with the feet: a loop is two steps, the hands lowest
  /// as each foot lands (a quarter and three quarters through).
  void _walk(
    FirstPersonViewmodelComponent vm,
    AnimationPlayerComponent player,
    FirstPersonControllerComponent controller,
    FirstPersonWeapon weapon,
    void Function(String clip, {double speed, double fade, double startAt}) loop,
    double dt,
  ) {
    final want = (controller.stepPhase / 2 + 0.25) % 1;
    if (vm.clip != weapon.walk || player.duration <= 0) {
      vm.stepSeen = controller.stepPhase;
      loop(weapon.walk, fade: 0.25, startAt: want);
      return;
    }
    if (dt <= 0) return;
    final rate = (controller.stepPhase - vm.stepSeen) / dt;
    vm
      ..stepSeen = controller.stepPhase
      ..stepRate += (rate.clamp(0.0, 8.0) - vm.stepRate) * CameraStage.damp(0.08, dt);
    var off = want - player.time / player.duration;
    off -= off.roundToDouble();
    loop(weapon.walk, speed: math.max(0, player.duration * (vm.stepRate / 2 + off * 4)));
  }

  /// Which items and parts show, and which are held back or turned.
  void _parts(
    FirstPersonViewmodelComponent vm,
    AnimationPlayerComponent player,
    FirstPersonCombatComponent combat, {
    required bool away,
  }) {
    final weapon = combat.weapon;
    final show = away ? '' : weapon.bone;
    final hidden = vm.hide.hidden..clear();
    for (final w in FirstPersonWeapons.all.values) {
      if (w.bone.isNotEmpty && w.bone != show) hidden.add(w.bone);
    }
    if (weapon.suppressorBone.isNotEmpty && !combat.isSuppressed && combat.doing != FirstPersonDoing.attach) {
      hidden.add(weapon.suppressorBone);
    }
    final item = vm.item;
    item.back.clear();
    item.turned.clear();
    final (mx, my, mz) = weapon.muzzle;
    item
      ..bone = weapon.bone
      ..tip = (mx, my + (combat.isSuppressed ? weapon.suppressorLength : 0), mz);
    // Its clips move these themselves while it is loaded or cleared.
    final handled = combat.doing == FirstPersonDoing.reload || combat.doing == FirstPersonDoing.clear;
    if (weapon.lockBone.isNotEmpty && !handled) {
      if (combat.isJammed) {
        item.back[weapon.lockBone] = 0.008;
      } else if (combat.isEmpty) {
        item.back[weapon.lockBone] = weapon.lockBack;
      }
    }
    if (weapon.bipodBone.isNotEmpty && combat.steadied && vm.clip != weapon.bipodDown?.clip && vm.clip != weapon.bipodUp?.clip) {
      item.turned[weapon.bipodBone] = FirstPersonWeapon.bipodAngle;
    }
    final stack = player.modifiers ??= PoseModifierStack3D();
    if (!stack.modifiers.contains(item)) stack.modifiers.insert(0, item);
    if (!stack.modifiers.contains(vm.hide)) stack.modifiers.add(vm.hide);
  }

  /// Starts [clip] on the left hand alone, over what the rest plays.
  void _startLeft(FirstPersonViewmodelComponent vm, AnimationPlayerComponent player, String clip, double length, double speed) {
    final layer = vm.left;
    layer
      ..presenceSeconds = 0.09
      ..presenceTarget = 1;
    layer.player
      ..play(clip, restart: true, fade: layer.presence > 0 ? 0.08 : 0)
      ..playingLoop = false
      ..playingSpeed = speed;
    vm
      ..leftFor = length / speed
      ..restedFor = 0;
    if (!player.layers.contains(layer)) player.layers.add(layer);
  }

  void _leftHand(FirstPersonViewmodelComponent vm, AnimationPlayerComponent player, double dt) {
    final layer = vm.left;
    if (vm.leftFor > 0) {
      vm.leftFor = math.max(0, vm.leftFor - dt);
      // Back on the gun as the clip ends.
      if (vm.leftFor < 0.16) {
        layer
          ..presenceSeconds = 0.18
          ..presenceTarget = 0;
      }
    } else if (layer.presence <= 0 && player.layers.contains(layer)) {
      player.layers.remove(layer);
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
