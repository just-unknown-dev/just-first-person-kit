import 'dart:math' as math;

import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine/just_game_engine_3d.dart';

import '../camera/first_person_camera_component.dart';
import '../camera/first_person_view.dart';
import '../character/first_person_controller_component.dart';
import '../character/first_person_controller_system.dart';
import '../character/first_person_events.dart' show FirstPersonLanded3DEvent;
import '../interaction/interaction_components.dart';
import 'first_person_combat_component.dart';
import 'first_person_weapon.dart';
import 'health_3d_component.dart';

/// A first-person player fired [weapon] from [origin] along [direction];
/// [hit] is what the shot struck, or null.
final class WeaponFired3DEvent extends GameEvent {
  /// A shot.
  WeaponFired3DEvent(this.player, this.weapon, this.origin, this.direction, this.hit);

  /// Who.
  final Entity player;

  /// With what.
  final FirstPersonWeapon weapon;

  /// From where (the eyes).
  final Vector3 origin;

  /// Which way.
  final Vector3 direction;

  /// What it struck, or null.
  final Physics3DHit? hit;
}

/// A first-person player's blow landed ([hit]) or went wide (null).
final class Struck3DEvent extends GameEvent {
  /// A blow.
  Struck3DEvent(this.player, this.weapon, this.hit, {required this.hand});

  /// Who.
  final Entity player;

  /// With what.
  final FirstPersonWeapon weapon;

  /// What it struck, or null.
  final Physics3DHit? hit;

  /// Which hand: 0 left, 1 right.
  final int hand;
}

/// A first-person player's held item changed: reloaded, emptied, switched.
final class WeaponHandled3DEvent extends GameEvent {
  /// [player] did [what] with [weapon].
  WeaponHandled3DEvent(this.player, this.weapon, this.what);

  /// Who.
  final Entity player;

  /// With what.
  final FirstPersonWeapon weapon;

  /// 'reload' (started), 'reloaded', 'dry' (an empty click), 'holster',
  /// 'draw'.
  final String what;
}

/// Fists and guns, health and harm: each step, every
/// [FirstPersonCombatComponent] player switches, reloads, aims (setting
/// its camera's aim) and fires — a blow swept a short way ahead, a shot
/// cast along the view with spread and recoil — and [damage] hurts what is
/// hit, pushing bodies. Every [Health3DComponent] heals, dies (a player is
/// put back healed after its respawn time) and, with
/// [HitReaction3DComponent], flinches, goes down and gets up. A hard
/// landing hurts ([safeFallSpeed]).
class FirstPersonCombatSystem extends System {
  /// A system shooting along [camera].
  FirstPersonCombatSystem({required this.camera, this.safeFallSpeed = 11, this.fallDamage = 9, int? seed})
    : _random = math.Random(seed);

  /// The view shots are fired along.
  final OutputCamera camera;

  /// The fastest landing that does no harm, m/s (about a 6 m drop).
  final double safeFallSpeed;

  /// Health a landing takes for every m/s past [safeFallSpeed].
  final double fallDamage;

  final math.Random _random;
  EventSubscription? _landings;
  final List<FirstPersonLanded3DEvent> _landed = [];

  @override
  int get priority => SystemPriorities.gameplay;

  @override
  List<Type> get requiredComponents => const [FirstPersonCombatComponent, InputComponent];

  @override
  void onAddedToWorld() {
    super.onAddedToWorld();
    _landings ??= world.events.on<FirstPersonLanded3DEvent>(_landed.add);
  }

  @override
  void onRemovedFromWorld() {
    _landings?.cancel();
    _landings = null;
    super.onRemovedFromWorld();
  }

  final Vector3 _eye = Vector3.zero(), _fwd = Vector3.zero(), _dir = Vector3.zero(), _right = Vector3.zero();

  @override
  void update(double deltaTime) {
    if (deltaTime <= 0) return;
    for (final e in _landed) {
      if (e.fallSpeed > safeFallSpeed && e.player.isAlive) {
        damage(e.player, (e.fallSpeed - safeFallSpeed) * fallDamage, weapon: 'fall');
      }
    }
    _landed.clear();
    _health(deltaTime);
    FirstPersonView.eyeInto(camera, _eye);
    FirstPersonView.forwardInto(camera, _fwd);
    FirstPersonView.rightInto(camera, _right);
    for (final player in entities) {
      if (!player.isActive) continue;
      _arm(player, deltaTime);
    }
  }

  void _arm(Entity player, double dt) {
    final c = player.getComponent<FirstPersonCombatComponent>()!;
    final input = player.getComponent<InputComponent>()!;
    final controller = player.getComponent<FirstPersonControllerComponent>();
    final interactor = player.getComponent<FirstPersonInteractorComponent>();
    final health = player.getComponent<Health3DComponent>();
    final view = _cameraOf(player);
    if (c.items.isEmpty) c.items = ['fists'];
    c.current = c.current.clamp(0, c.items.length - 1);
    var weapon = c.weapon;
    if (weapon.magazine > 0) c.loaded.putIfAbsent(weapon.id, () => weapon.magazine);
    final dead = health?.isDead ?? false;
    final carrying = interactor?.holding != null;
    final usedFire = interactor?.usedFire ?? false;
    interactor?.usedFire = false;

    // Switching, reloading.
    c.stateTime -= dt;
    switch (c.state) {
      case FirstPersonCombatState.holstering:
        if (c.stateTime <= 0) {
          c
            ..current = c.next.clamp(0, c.items.length - 1)
            ..state = FirstPersonCombatState.drawing
            ..stateTime = 0.35;
          weapon = c.weapon;
          world.events.fire(WeaponHandled3DEvent(player, weapon, 'draw'));
        }
      case FirstPersonCombatState.drawing:
        if (c.stateTime <= 0) c.state = FirstPersonCombatState.ready;
      case FirstPersonCombatState.reloading:
        if (c.stateTime <= 0) {
          final take = math.min(weapon.magazine - c.rounds, c.reserve);
          c
            ..loaded[weapon.id] = c.rounds + take
            ..reserve -= take
            ..state = FirstPersonCombatState.ready;
          world.events.fire(WeaponHandled3DEvent(player, weapon, 'reloaded'));
        }
      case FirstPersonCombatState.ready:
        if (dead) break;
        var pick = -1;
        for (var i = 0; i < c.slotActions.length && i < c.items.length; i++) {
          if (input.wasPressed(c.slotActions[i])) pick = i;
        }
        if (input.wasPressed(c.nextAction) && c.items.length > 1) pick = (c.current + 1) % c.items.length;
        if (pick >= 0 && pick != c.current) {
          c
            ..next = pick
            ..state = FirstPersonCombatState.holstering
            ..stateTime = 0.25
            ..pendingHit = -1;
          world.events.fire(WeaponHandled3DEvent(player, weapon, 'holster'));
        } else if (input.wasPressed(c.reloadAction)) {
          _reload(player, c, weapon);
        }
    }

    // Aiming down sights.
    if (c.aimToggle) {
      if (input.wasPressed(c.aimAction)) c.aimLatched = !c.aimLatched;
    } else {
      c.aimLatched = input.isDown(c.aimAction);
    }
    final canAim =
        weapon.canAim &&
        !dead &&
        !carrying &&
        c.state != FirstPersonCombatState.holstering &&
        c.state != FirstPersonCombatState.reloading &&
        !(controller?.isBusy ?? false) &&
        controller?.stance != FirstPersonStance.sliding;
    final aimWant = canAim && c.aimLatched ? 1.0 : 0.0;
    final aimStep = dt / math.max(weapon.aimTime, 0.01);
    c.aim += (aimWant - c.aim).clamp(-aimStep, aimStep);
    if (controller != null && c.aim > 0.5) controller.isSprinting = false;
    if (view != null) {
      view
        ..aim = c.aim
        ..aimFov = weapon.canAim ? weapon.aimFov : 1;
    }

    // A blow on its way lands.
    if (c.pendingHit >= 0) {
      c.pendingHit -= dt;
      if (c.pendingHit < 0) _strike(player, c, weapon);
    }

    // Firing.
    c.cooldown -= dt;
    final trigger = weapon.automatic ? input.isDown(c.fireAction) : input.wasPressed(c.fireAction);
    if (!trigger || usedFire || dead || carrying || c.cooldown > 0) return;
    if (c.state != FirstPersonCombatState.ready) return;
    if (controller != null && controller.isBusy) return;
    switch (weapon.kind) {
      case FirstPersonWeaponKind.melee:
        c
          ..hand = 1 - c.hand
          ..shots += 1
          ..cooldown = weapon.interval
          ..pendingHit = weapon.hitDelay;
        view?.kick(visual: weapon.kick, yaw: (c.hand == 0 ? -1 : 1) * weapon.kick * 0.5);
        if (controller != null) controller.isSprinting = false;
      case FirstPersonWeaponKind.hitscan:
        if (c.rounds <= 0) {
          c
            ..dryFires += 1
            ..cooldown = 0.3;
          world.events.fire(WeaponHandled3DEvent(player, weapon, 'dry'));
          _reload(player, c, weapon);
          return;
        }
        c
          ..loaded[weapon.id] = c.rounds - 1
          ..shots += 1
          ..cooldown = weapon.interval;
        _shoot(player, c, weapon, controller);
        view?.kick(
          pitch: weapon.recoilPitch * (1 - 0.35 * c.aim),
          yaw: (_random.nextDouble() * 2 - 1) * weapon.recoilYaw,
          visual: weapon.kick * (1 - 0.5 * c.aim),
        );
    }
  }

  void _reload(Entity player, FirstPersonCombatComponent c, FirstPersonWeapon weapon) {
    if (weapon.magazine <= 0 || c.rounds >= weapon.magazine || c.reserve <= 0) return;
    if (c.state != FirstPersonCombatState.ready) return;
    c
      ..state = FirstPersonCombatState.reloading
      ..stateTime = weapon.reloadTime
      ..aimLatched = c.aimToggle ? false : c.aimLatched;
    world.events.fire(WeaponHandled3DEvent(player, weapon, 'reload'));
  }

  void _shoot(Entity player, FirstPersonCombatComponent c, FirstPersonWeapon weapon, FirstPersonControllerComponent? controller) {
    // Stray from the aim: less aimed, more on the move or in the air.
    var spread = weapon.spread + (weapon.aimSpread - weapon.spread) * c.aim;
    if (controller != null) {
      spread *= 1 + math.min(controller.planarSpeed / 6, 1) * 0.8 + (controller.isGrounded ? 0 : 1.2);
    }
    final a = _random.nextDouble() * 2 * math.pi, r = math.sqrt(_random.nextDouble()) * spread;
    final down = _fwd.cross(_right); // +Y is down: forward × right
    _dir
      ..setFrom(_fwd)
      ..addScaled(_right, math.cos(a) * r)
      ..addScaled(down, math.sin(a) * r)
      ..normalize();
    final hit = _queries()?.raycast(_eye, _dir, maxDistance: weapon.range, ignore: player, includeSensors: false);
    if (hit != null && hit.entity != null) {
      damage(
        hit.entity!,
        weapon.damage,
        source: player,
        point: hit.point,
        direction: _dir,
        weapon: weapon.id,
        impulse: weapon.impulse,
      );
    }
    world.events.fire(WeaponFired3DEvent(player, weapon, Vector3.copy(_eye), Vector3.copy(_dir), hit));
  }

  void _strike(Entity player, FirstPersonCombatComponent c, FirstPersonWeapon weapon) {
    final queries = _queries();
    final hit = queries?.sphereCast(_eye, weapon.radius, _fwd, maxDistance: weapon.range, ignore: player);
    if (hit != null && hit.entity != null) {
      damage(
        hit.entity!,
        weapon.damage,
        source: player,
        point: hit.point,
        direction: _fwd,
        weapon: weapon.id,
        impulse: weapon.impulse,
      );
      _cameraOf(player)?.kick(visual: weapon.kick * 1.5);
    }
    world.events.fire(Struck3DEvent(player, weapon, hit, hand: c.hand));
  }

  // ── Harm ─────────────────────────────────────────────────────────────────

  /// Hurts [target] (or the nearest above it with health) by [amount], and
  /// pushes its body along [direction] by [impulse]: a blow, a shot, a
  /// fall. Tells the game ([Damaged3DEvent], [Died3DEvent]).
  void damage(
    Entity target,
    double amount, {
    Entity? source,
    Vector3? point,
    Vector3? direction,
    String weapon = '',
    double impulse = 0,
  }) {
    final rigid = target.getComponent<RigidBody3DComponent>();
    if (rigid != null && impulse > 0 && direction != null && rigid.bodyType == Body3DType.dynamic) {
      rigid
        ..addImpulse(Vector3.copy(direction)..scale(impulse))
        ..pendingWake = true;
    }
    final owner = _withHealth(target);
    if (owner == null) return;
    final health = owner.getComponent<Health3DComponent>()!;
    if (health.isDead || amount <= 0) return;
    health
      ..current = math.max(0, health.current - amount)
      ..sinceHurt = 0
      ..hurt = math.min(1, health.hurt + amount / math.max(health.max, 1) * 2.5);
    world.events.fire(Damaged3DEvent(owner, amount, source: source, point: point, direction: direction, weapon: weapon));
    final reaction = owner.getComponent<HitReaction3DComponent>();
    if (health.isDead) {
      health.deadFor = 0;
      world.events.fire(Died3DEvent(owner, source: source));
      if (reaction != null) _goDown(owner, reaction, direction, impulse);
    } else if (reaction != null) {
      owner.getComponent<AnimationPlayerComponent>()?.play(reaction.hitClip, restart: true, fade: 0.06);
      reaction.reacting = 0.55;
    }
    // A player feels it.
    final view = _cameraOf(owner);
    if (view != null) view.flinch += (_random.nextBool() ? 1 : -1) * math.min(0.06, amount / 400);
  }

  Entity? _withHealth(Entity e) {
    Entity? at = e;
    for (var depth = 0; at != null && depth < 4; depth++) {
      if (at.hasComponent<Health3DComponent>()) return at;
      final parent = at.getComponent<ParentComponent>()?.parentId;
      at = parent == null ? null : world.getEntity(parent);
    }
    return null;
  }

  void _goDown(Entity e, HitReaction3DComponent reaction, Vector3? direction, double impulse) {
    reaction
      ..down = reaction.recoverTime
      ..reacting = 0;
    final ragdoll = e.getComponent<Ragdoll3DComponent>();
    if (ragdoll != null) {
      // Its own capsule would hold the limp body up: let it through.
      final rigid = e.getComponent<RigidBody3DComponent>();
      if (rigid != null && !rigid.isSensor) {
        rigid.isSensor = true;
        reaction.madeSensor = true;
      }
      ragdoll.goLimp(impulse: direction == null ? null : (Vector3.copy(direction)..scale(impulse * 30)));
    } else {
      e.getComponent<AnimationPlayerComponent>()?.play(reaction.downClip, fade: 0.15);
    }
  }

  void _health(double dt) {
    for (final e in world.query(const [Health3DComponent])) {
      final h = e.getComponent<Health3DComponent>()!;
      h
        ..sinceHurt += dt
        ..hurt = math.max(0, h.hurt - dt * 0.8);
      final reaction = e.getComponent<HitReaction3DComponent>();
      if (h.isDead) {
        h.deadFor += dt;
        if (reaction != null) {
          reaction.down -= dt;
          if (reaction.down <= 0) {
            h.current = h.max;
            e.getComponent<Ragdoll3DComponent>()?.recover();
            if (reaction.madeSensor) {
              e.getComponent<RigidBody3DComponent>()?.isSensor = false;
              reaction.madeSensor = false;
            }
            e.getComponent<AnimationPlayerComponent>()?.play(reaction.idleClip, fade: 0.3);
          }
        } else if (e.hasComponent<FirstPersonControllerComponent>() && h.deadFor >= h.respawnTime) {
          h
            ..current = h.max
            ..hurt = 0;
          world.getSystem<FirstPersonControllerSystem>()?.respawn(e);
        }
        continue;
      }
      if (h.regenRate > 0 && h.sinceHurt >= h.regenDelay && h.current < h.max) {
        h.current = math.min(h.max, h.current + h.regenRate * dt);
      }
      if (reaction != null && reaction.reacting > 0) {
        reaction.reacting -= dt;
        if (reaction.reacting <= 0) {
          e.getComponent<AnimationPlayerComponent>()?.play(reaction.idleClip, fade: 0.2);
        }
      }
    }
  }

  /// The camera whose player is [player], if any.
  FirstPersonCameraComponent? _cameraOf(Entity player) {
    final name = player.name;
    if (name == null) return null;
    for (final e in world.query(const [FirstPersonCameraComponent])) {
      final c = e.getComponent<FirstPersonCameraComponent>()!;
      if (c.player == name) return c;
    }
    return null;
  }

  Physics3DQueries? _physicsQueries;

  Physics3DQueries? _queries() {
    final system = world.getSystem<Physics3DSystem>();
    if (system == null) return null;
    if (_physicsQueries?.system != system) _physicsQueries = Physics3DQueries(system);
    return _physicsQueries;
  }
}
