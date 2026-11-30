import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine/just_game_engine_3d.dart';

import '../combat/health_3d_component.dart';
import 'first_person_controller_component.dart';
import 'first_person_events.dart';
import 'ladder_3d_component.dart';

/// Moves [FirstPersonControllerComponent] characters from their input,
/// relative to where the camera looks; before physics, so the step uses
/// it. Engine axes: metres, +Y down, so up is −Y.
///
/// Each step, per character: the ground and the air, stamina, the stance
/// (standing, crouching, sliding: the body lowered through its runtime
/// `heightOverride`, standing again only where there is room), the speed
/// it wants and how fast it gets there, a jump (buffered, with coyote
/// time) — or, against a ledge, a climb onto it or a vault over it —
/// ladders, the lean (cut short by walls), and the strides its footsteps
/// and head bob keep to. Without 3-D physics in the world, nothing is in
/// the way: no ledges, no ladders, no walls to lean into.
class FirstPersonControllerSystem extends System {
  /// A system reading the camera's yaw from [cameraYaw].
  FirstPersonControllerSystem({required this.cameraYaw});

  /// Which way the camera looks about the up axis, radians.
  final double Function() cameraYaw;

  /// A glTF character faces its file's +Z, the engine's −Z: turned round by
  /// this, its body faces where the camera looks.
  static const double bodyTurn = math.pi;

  @override
  int get priority => SystemPriorities.playerControl;

  @override
  List<Type> get requiredComponents => const [
    TransformComponent,
    CharacterBody3DComponent,
    FirstPersonControllerComponent,
    InputComponent,
  ];

  static const double _gravity = 9.81;

  @override
  void update(double deltaTime) {
    if (deltaTime <= 0) return;
    final yaw = cameraYaw();
    final sinYaw = math.sin(yaw), cosYaw = math.cos(yaw);
    for (final entity in entities) {
      if (!entity.isActive) continue;
      final transform = entity.getComponent<TransformComponent>()!;
      final character = entity.getComponent<CharacterBody3DComponent>()!;
      final c = entity.getComponent<FirstPersonControllerComponent>()!;
      final input = entity.getComponent<InputComponent>()!;
      if (c.spawnPoint == null) {
        c
          ..spawnPoint = Vector3.copy(transform.position)
          ..spawnFacing = yaw;
      }

      // Face where the camera looks: the body turns with the view.
      c.facing = yaw;
      _turn.setAxisAngle(0, 1, 0, yaw + bodyTurn);
      transform.setRotation(_turn);

      // Fallen out of the world.
      if (transform.position.y > c.spawnPoint!.y + c.fallLimit) {
        respawn(entity);
        continue;
      }

      // The dead do nothing till they are put back.
      final dead = entity.getComponent<Health3DComponent>()?.isDead ?? false;
      var stick = dead ? Offset.zero : input.vector(c.moveAction);
      if (stick.distanceSquared > 1) stick = stick / stick.distance;
      c
        ..strafe = stick.dx
        ..forward = -stick.dy;

      if (input.wasPressed(c.jumpAction) && !dead) {
        c.sincePressed = 0;
      } else {
        c.sincePressed += deltaTime;
      }

      switch (c.move) {
        case FirstPersonMove.mantling:
        case FirstPersonMove.vaulting:
          _stepMantle(entity, transform, character, c, deltaTime);
          continue;
        case FirstPersonMove.climbing:
          _stepLadder(entity, transform, character, c, input, sinYaw, cosYaw, deltaTime);
          continue;
        case FirstPersonMove.free:
          break;
      }

      // Ground and air.
      final wasGrounded = c.isGrounded;
      c.isGrounded = character.isGrounded;
      if (c.isGrounded) {
        if (character.velocity.y >= -0.01) c.isJumping = false;
        if (!wasGrounded && c.fallSpeed > 0) {
          final surface = _surfaceUnder(entity, transform.position);
          c.surface = surface;
          world.events.fire(FirstPersonLanded3DEvent(entity, c.fallSpeed, surface));
        }
        c
          ..airTime = 0
          ..fallSpeed = 0;
      } else {
        c
          ..airTime += deltaTime
          ..fallSpeed = math.max(c.fallSpeed, character.velocity.y);
      }

      // Stamina: a sprint uses it, rest brings it back after a moment.
      if (c.staminaWait > 0) {
        c.staminaWait -= deltaTime;
      } else {
        c.stamina = math.min(1, c.stamina + c.staminaRegen * deltaTime);
      }
      if (c.exhausted && c.stamina > 0.33) c.exhausted = false;

      // What it wants: a crouch (held or toggled), a sprint.
      if (c.crouchToggle) {
        if (input.wasPressed(c.crouchAction)) c.crouchLatched = !c.crouchLatched;
      } else {
        c.crouchLatched = input.isDown(c.crouchAction);
      }
      final crouchWanted = c.crouchLatched;
      final sprintWanted =
          input.isDown(c.sprintAction) &&
          c.forward > 0.3 &&
          !c.exhausted &&
          c.stamina > 0 &&
          !crouchWanted;
      if (c.slideWait > 0) c.slideWait -= deltaTime;

      // Stance.
      switch (c.stance) {
        case FirstPersonStance.sliding:
          final speed = c.planarSpeed;
          if (speed < c.crouchSpeed + 0.4 || (!c.isGrounded && c.airTime > 0.3)) {
            _endSlide(entity, character, c, crouchWanted);
          }
        case FirstPersonStance.crouching:
          if (!crouchWanted) _standUp(entity, character, c);
        case FirstPersonStance.standing:
          if (crouchWanted && c.isGrounded) {
            final fast = c.planarSpeed >= c.slideMinSpeed || (c.isSprinting && c.planarSpeed > c.walkSpeed * 0.9);
            if (fast && c.slideWait <= 0 && c.forward > 0) {
              _startSlide(entity, character, c);
            } else {
              _lower(character, c, FirstPersonStance.crouching);
            }
          }
      }

      // Speed.
      final v = c.planarVelocity;
      if (c.stance == FirstPersonStance.sliding) {
        final speed = c.planarSpeed;
        if (speed > 1e-6) {
          final dx = v.x / speed, dz = v.z / speed;
          // Downhill speeds it up: the ground's normal leans downhill.
          final n = character.groundNormal;
          final downhill = c.isGrounded ? (dx * n.x + dz * n.z) : 0.0;
          var next = speed - c.slideFriction * deltaTime + _gravity * downhill * deltaTime;
          next = next.clamp(0.0, c.slideSpeed * 1.6);
          // A little steering.
          final steer = c.strafe * 0.9 * deltaTime;
          final ndx = dx * math.cos(steer) + dz * math.sin(steer);
          final ndz = -dx * math.sin(steer) + dz * math.cos(steer);
          v.setValues(ndx * next, 0, ndz * next);
        }
        c.isSprinting = false;
      } else {
        final speed = switch (c.stance) {
          FirstPersonStance.crouching => c.crouchSpeed,
          _ => sprintWanted ? c.sprintSpeed : c.walkSpeed,
        };
        final scale = speed * (c.forward < 0 ? c.backwardScale : 1.0);
        final wantX = (cosYaw * stick.dx + sinYaw * c.forward) * scale;
        final wantZ = (-sinYaw * stick.dx + cosYaw * c.forward) * scale;
        final moving = stick != Offset.zero;
        final rate = (c.isGrounded ? (moving ? c.acceleration : c.deceleration) : (moving ? c.airAcceleration : 0.0)) * deltaTime;
        final dx = wantX - v.x, dz = wantZ - v.z;
        final gap = math.sqrt(dx * dx + dz * dz);
        if (rate > 0) {
          if (gap <= rate) {
            v.setValues(wantX, 0, wantZ);
          } else {
            v.setValues(v.x + dx / gap * rate, 0, v.z + dz / gap * rate);
          }
        }
        c.isSprinting = sprintWanted && c.isGrounded && c.planarSpeed > c.walkSpeed * 0.8;
        if (c.isSprinting) {
          c.stamina = math.max(0, c.stamina - c.staminaDrain * deltaTime);
          c.staminaWait = c.staminaDelay;
          if (c.stamina <= 0) c.exhausted = true;
        }
      }
      character.moveVelocity.setValues(v.x, 0, v.z);

      // A jump — or, against a ledge, a climb or a vault.
      if (c.sincePressed <= c.jumpBuffer && !c.isJumping) {
        if (c.forward > 0.1 && _tryMantle(entity, transform, character, c, sinYaw, cosYaw)) {
          continue;
        }
        if (c.isGrounded || c.airTime <= c.coyoteTime) {
          if (c.stance == FirstPersonStance.sliding) {
            _endSlide(entity, character, c, false);
          }
          if (_standUp(entity, character, c)) _launch(entity, character, c);
        }
      } else if (!c.isGrounded &&
          c.forward > 0.5 &&
          input.isDown(c.jumpAction) &&
          character.velocity.y > -1.5 &&
          _tryMantle(entity, transform, character, c, sinYaw, cosYaw)) {
        // Caught a ledge in the air, jump held.
        continue;
      }

      // Ladders.
      if (c.forward.abs() > 0.3 || !c.isGrounded) {
        final ladder = _ladderAt(entity, transform.position, character);
        if (ladder != null) {
          final l = ladder.getComponent<Ladder3DComponent>()!;
          var turn = (yaw - l.facing + math.pi) % (2 * math.pi) - math.pi;
          if (turn < -math.pi) turn += 2 * math.pi;
          if (turn.abs() < 1.2 && (c.forward > 0.3 || !c.isGrounded)) {
            _attach(entity, character, c, ladder);
            continue;
          }
        }
      }

      // Leaning: never at a run, a slide or in the air; walls cut it short.
      final leanWant = (c.isSprinting || c.stance == FirstPersonStance.sliding || !c.isGrounded)
          ? 0.0
          : (input.isDown(c.leanRightAction) ? 1.0 : 0.0) - (input.isDown(c.leanLeftAction) ? 1.0 : 0.0);
      final room = leanWant == 0
          ? 1.0
          : _leanRoom(entity, transform.position, character, c, leanWant, sinYaw, cosYaw);
      final leanStep = 5.0 * deltaTime;
      c.lean += (leanWant * room - c.lean).clamp(-leanStep, leanStep);

      // Strides: footfalls, and the head bob in step with them.
      if (c.isGrounded && c.stance != FirstPersonStance.sliding) {
        final speed = c.planarSpeed;
        if (speed > 0.4) {
          final stride =
              c.stepLength *
              (c.isSprinting ? 1.25 : (c.stance == FirstPersonStance.crouching ? 0.7 : 1.0));
          final before = c.stepPhase;
          c.stepPhase += speed * deltaTime / stride;
          if (c.stepPhase.floor() != before.floor()) {
            _footstep(entity, transform.position, c);
          }
        }
      }
    }
  }

  // ── Jumps ────────────────────────────────────────────────────────────────

  void _launch(Entity entity, CharacterBody3DComponent character, FirstPersonControllerComponent c) {
    if (character.isGrounded) {
      character.jump(c.jumpSpeed);
    } else {
      character.velocity.y = -c.jumpSpeed;
    }
    c
      ..isJumping = true
      ..sincePressed = double.infinity
      ..airTime = double.infinity
      ..stamina = math.max(0, c.stamina - c.jumpStamina)
      ..staminaWait = c.staminaDelay;
    world.events.fire(FirstPersonJumped3DEvent(entity));
  }

  // ── Stance ───────────────────────────────────────────────────────────────

  void _lower(CharacterBody3DComponent character, FirstPersonControllerComponent c, FirstPersonStance stance) {
    if (c.crouchHeight < character.height) character.heightOverride = c.crouchHeight;
    c.stance = stance;
  }

  void _startSlide(Entity entity, CharacterBody3DComponent character, FirstPersonControllerComponent c) {
    _lower(character, c, FirstPersonStance.sliding);
    final v = c.planarVelocity;
    final speed = c.planarSpeed;
    if (speed > 1e-6) {
      final boost = math.max(c.slideSpeed, speed);
      v.scale(boost / speed);
    }
    c.slideWait = c.slideCooldown;
    world.events.fire(FirstPersonSlid3DEvent(entity));
  }

  void _endSlide(Entity entity, CharacterBody3DComponent character, FirstPersonControllerComponent c, bool crouch) {
    c.stance = FirstPersonStance.crouching;
    c.slideWait = c.slideCooldown;
    if (!crouch) _standUp(entity, character, c);
  }

  /// Stands [c] up from a crouch or a slide, if there is room above it;
  /// whether it stands.
  bool _standUp(Entity entity, CharacterBody3DComponent character, FirstPersonControllerComponent c) {
    if (c.stance == FirstPersonStance.standing) return true;
    if (character.heightOverride != null) {
      final rise = character.height - character.effectiveHeight;
      if (_blockedAbove(entity, character, rise)) return false;
      character.heightOverride = null;
    }
    c.stance = FirstPersonStance.standing;
    return true;
  }

  bool _blockedAbove(Entity entity, CharacterBody3DComponent character, double rise) {
    if (rise <= 0) return false;
    final queries = _queries();
    if (queries == null) return false;
    final feet = entity.getComponent<TransformComponent>()!.position;
    final radius = character.radius * 0.9;
    _a.setValues(feet.x, feet.y - (character.effectiveHeight - character.radius), feet.z);
    return queries.sphereCast(_a, radius, _up, maxDistance: rise + character.radius - radius, ignore: entity) != null;
  }

  // ── Ledges ───────────────────────────────────────────────────────────────

  /// Looks for a ledge or a low wall just ahead and, finding one with room
  /// on it (or beyond it), starts climbing onto it (or vaulting over it).
  bool _tryMantle(
    Entity entity,
    TransformComponent transform,
    CharacterBody3DComponent character,
    FirstPersonControllerComponent c,
    double sinYaw,
    double cosYaw,
  ) {
    final queries = _queries();
    if (queries == null) return false;
    final feet = transform.position;
    final r = character.radius;
    _fwd.setValues(sinYaw, 0, cosYaw);
    // Something in front, between the knees and the chest.
    Physics3DHit? wall;
    for (final h in const [0.55, 0.95, 1.35]) {
      _a.setValues(feet.x, feet.y - h, feet.z);
      final hit = queries.raycast(_a, _fwd, maxDistance: r + c.mantleReach, ignore: entity);
      if (hit != null && hit.normal.y.abs() < 0.5) {
        wall = hit;
        break;
      }
    }
    if (wall == null) return false;
    // Its top: straight down from above, a little way into it.
    final reachTop = c.mantleHeight + 0.15;
    _b
      ..setFrom(wall.point)
      ..addScaled(_fwd, 0.25);
    _a.setValues(_b.x, feet.y - reachTop, _b.z);
    final top = queries.raycast(_a, _down, maxDistance: reachTop - 0.3, ignore: entity);
    if (top == null || top.normal.y > -0.7 || top.distance < 0.02) return false;
    final height = feet.y - top.point.y;
    if (height < character.stepHeight + 0.05 || height > c.mantleHeight) return false;

    // Low and thin: is there a drop beyond it?
    if (height <= c.vaultHeight) {
      for (var d = 0.45; d <= 1.25; d += 0.2) {
        _b
          ..setFrom(wall.point)
          ..addScaled(_fwd, d);
        _a.setValues(_b.x, top.point.y - 0.05, _b.z);
        final beyond = queries.raycast(_a, _down, maxDistance: 0.45, ignore: entity);
        if (beyond == null) {
          // The far side: past the wall by a body's width, at the top's
          // height; gravity takes it down from there.
          final to = Vector3.copy(wall.point)
            ..addScaled(_fwd, d + r + 0.05)
            ..y = top.point.y - 0.06;
          if (!_roomFor(queries, entity, to, character.effectiveHeight, r)) break;
          _begin(entity, character, c, to, vault: true, height: height);
          return true;
        }
      }
    }
    // A ledge: room to stand on it (or crouch)?
    final to = Vector3.copy(top.point)
      ..addScaled(_fwd, r + 0.08)
      ..y = top.point.y - 0.02;
    if (_roomFor(queries, entity, to, character.height, r)) {
      _begin(entity, character, c, to, vault: false, height: height);
      return true;
    }
    if (c.crouchHeight < character.height && _roomFor(queries, entity, to, c.crouchHeight, r)) {
      _lower(character, c, FirstPersonStance.crouching);
      c.crouchLatched = true;
      _begin(entity, character, c, to, vault: false, height: height);
      return true;
    }
    return false;
  }

  /// Whether a body [height] tall and [r] round fits standing at [feet].
  bool _roomFor(Physics3DQueries queries, Entity entity, Vector3 feet, double height, double r) {
    final rr = r * 0.85;
    // Spheres from just above the feet to the top of the head.
    final low = rr + 0.05, high = height - rr;
    final count = math.max(2, ((high - low) / rr).ceil() + 1);
    for (var i = 0; i < count; i++) {
      final y = low + (high - low) * i / (count - 1);
      _c.setValues(feet.x, feet.y - y, feet.z);
      if (queries.overlapSphere(_c, rr, ignore: entity).isNotEmpty) return false;
    }
    return true;
  }

  void _begin(
    Entity entity,
    CharacterBody3DComponent character,
    FirstPersonControllerComponent c,
    Vector3 to, {
    required bool vault,
    required double height,
  }) {
    final from = entity.getComponent<TransformComponent>()!.position;
    c
      ..move = vault ? FirstPersonMove.vaulting : FirstPersonMove.mantling
      ..moveFrom.setFrom(from)
      ..moveTo.setFrom(to)
      ..moveTime = 0
      ..moveDuration = vault ? 0.42 : 0.38 + 0.22 * height
      ..isJumping = false
      ..isSprinting = false
      ..sincePressed = double.infinity;
    character
      ..gravityScaleOverride = 0
      ..moveVelocity.setZero()
      ..velocity.setZero();
    world.events.fire(FirstPersonMantled3DEvent(entity, vault: vault, height: height));
  }

  void _stepMantle(
    Entity entity,
    TransformComponent transform,
    CharacterBody3DComponent character,
    FirstPersonControllerComponent c,
    double dt,
  ) {
    c.moveTime += dt / c.moveDuration;
    final t = c.moveTime.clamp(0.0, 1.0);
    final from = c.moveFrom, to = c.moveTo;
    double ease(double x) => x * x * (3 - 2 * x);
    final double up, across;
    if (c.move == FirstPersonMove.vaulting) {
      up = ease((t / 0.45).clamp(0.0, 1.0));
      across = ease(t);
    } else {
      // Up first, then over the edge.
      up = ease((t / 0.6).clamp(0.0, 1.0));
      across = ease(((t - 0.4) / 0.6).clamp(0.0, 1.0));
    }
    transform.position.setValues(
      from.x + (to.x - from.x) * across,
      from.y + (to.y - from.y) * up,
      from.z + (to.z - from.z) * across,
    );
    character
      ..moveVelocity.setZero()
      ..velocity.setZero();
    if (c.moveTime >= 1) {
      final vault = c.move == FirstPersonMove.vaulting;
      character.gravityScaleOverride = null;
      c
        ..move = FirstPersonMove.free
        ..isGrounded = !vault
        ..airTime = 0
        ..fallSpeed = 0;
      // Keep going the way it went.
      final dx = to.x - from.x, dz = to.z - from.z;
      final len = math.sqrt(dx * dx + dz * dz);
      final keep = vault ? 3.2 : 1.2;
      if (len > 1e-6) c.planarVelocity.setValues(dx / len * keep, 0, dz / len * keep);
    }
  }

  // ── Ladders ──────────────────────────────────────────────────────────────

  Entity? _ladderAt(Entity entity, Vector3 feet, CharacterBody3DComponent character) {
    final queries = _queries();
    if (queries == null) return null;
    _c.setValues(feet.x, feet.y - character.effectiveHeight * 0.5, feet.z);
    for (final e in queries.overlapSphere(_c, character.radius, ignore: entity, includeSensors: true)) {
      if (e.hasComponent<Ladder3DComponent>()) return e;
    }
    return null;
  }

  void _attach(Entity entity, CharacterBody3DComponent character, FirstPersonControllerComponent c, Entity ladder) {
    _standUp(entity, character, c);
    c
      ..move = FirstPersonMove.climbing
      ..ladder = ladder
      ..isJumping = false
      ..isSprinting = false
      ..lean = 0
      ..planarVelocity.setZero();
    character
      ..gravityScaleOverride = 0
      ..velocity.setZero();
    world.events.fire(FirstPersonLadder3DEvent(entity, ladder, on: true));
  }

  void _detach(Entity entity, CharacterBody3DComponent character, FirstPersonControllerComponent c) {
    final ladder = c.ladder;
    character.gravityScaleOverride = null;
    c
      ..move = FirstPersonMove.free
      ..ladder = null;
    if (ladder != null) world.events.fire(FirstPersonLadder3DEvent(entity, ladder, on: false));
  }

  void _stepLadder(
    Entity entity,
    TransformComponent transform,
    CharacterBody3DComponent character,
    FirstPersonControllerComponent c,
    InputComponent input,
    double sinYaw,
    double cosYaw,
    double dt,
  ) {
    final ladder = c.ladder;
    final l = ladder?.getComponent<Ladder3DComponent>();
    if (ladder == null || !ladder.isAlive || l == null) {
      _detach(entity, character, c);
      return;
    }
    final lx = math.sin(l.facing), lz = math.cos(l.facing);
    // Jump lets go, pushed off backwards.
    if (c.sincePressed <= c.jumpBuffer) {
      _detach(entity, character, c);
      c.planarVelocity.setValues(-lx * 3.0, 0, -lz * 3.0);
      character
        ..moveVelocity.setFrom(c.planarVelocity)
        ..velocity.y = -3.5;
      c.sincePressed = double.infinity;
      return;
    }
    final climb = c.forward * c.ladderSpeed * l.speedScale;
    c.isGrounded = character.isGrounded;
    // Off at the bottom, stepping back.
    if (c.isGrounded && c.forward < -0.1) {
      _detach(entity, character, c);
      return;
    }
    // Past the top: step off onto what is there.
    if (_ladderAt(entity, transform.position, character) == null) {
      _detach(entity, character, c);
      if (climb > 0 && !_tryMantle(entity, transform, character, c, lx, lz)) {
        c.planarVelocity.setValues(lx * 2.0, 0, lz * 2.0);
        character
          ..moveVelocity.setFrom(c.planarVelocity)
          ..velocity.y = -2.5;
      }
      return;
    }
    // Sideways along the rungs, a little; held to the ladder.
    final rx = lz, rz = -lx;
    character
      ..velocity.y = -climb
      ..moveVelocity.setValues(rx * c.strafe * 0.8 + lx * 0.3, 0, rz * c.strafe * 0.8 + lz * 0.3);
    if (climb.abs() > 0.05) {
      final before = c.stepPhase;
      c.stepPhase += climb.abs() * dt / 0.45;
      if (c.stepPhase.floor() != before.floor()) {
        final surface = ladder.getComponent<Surface3DComponent>()?.surface ?? 'ladder';
        world.events.fire(FirstPersonFootstep3DEvent(entity, surface, 0.6));
      }
    }
  }

  // ── Leaning ──────────────────────────────────────────────────────────────

  /// How much of a lean to [side] (±1) the walls leave room for, 0–1.
  double _leanRoom(
    Entity entity,
    Vector3 feet,
    CharacterBody3DComponent character,
    FirstPersonControllerComponent c,
    double side,
    double sinYaw,
    double cosYaw,
  ) {
    final queries = _queries();
    if (queries == null) return 1;
    _a.setValues(feet.x, feet.y - (character.effectiveHeight - 0.15), feet.z);
    _b.setValues(cosYaw * side, 0, -sinYaw * side);
    const head = 0.16;
    final hit = queries.sphereCast(_a, head, _b, maxDistance: c.leanDistance, ignore: entity);
    if (hit == null) return 1;
    return (hit.distance / c.leanDistance).clamp(0.0, 1.0);
  }

  // ── Footsteps ────────────────────────────────────────────────────────────

  void _footstep(Entity entity, Vector3 feet, FirstPersonControllerComponent c) {
    final surface = _surfaceUnder(entity, feet);
    c.surface = surface;
    final loudness = c.isSprinting ? 1.0 : (c.stance == FirstPersonStance.crouching ? 0.35 : 0.7);
    world.events.fire(FirstPersonFootstep3DEvent(entity, surface, loudness));
  }

  String _surfaceUnder(Entity entity, Vector3 feet) {
    final queries = _queries();
    if (queries == null) return '';
    _a.setValues(feet.x, feet.y - 0.3, feet.z);
    final hit = queries.raycast(_a, _down, maxDistance: 0.8, ignore: entity);
    return hit?.entity?.getComponent<Surface3DComponent>()?.surface ?? '';
  }

  // ── Respawn ──────────────────────────────────────────────────────────────

  /// Puts [player] back where it started (or its spawn point), standing,
  /// at rest.
  void respawn(Entity player) {
    final c = player.getComponent<FirstPersonControllerComponent>();
    final character = player.getComponent<CharacterBody3DComponent>();
    final transform = player.getComponent<TransformComponent>();
    final spawn = c?.spawnPoint;
    if (c == null || character == null || transform == null || spawn == null) return;
    transform.position.setFrom(spawn);
    transform.settlePrevious();
    character
      ..heightOverride = null
      ..gravityScaleOverride = null
      ..moveVelocity.setZero()
      ..velocity.setZero();
    c
      ..stance = FirstPersonStance.standing
      ..move = FirstPersonMove.free
      ..ladder = null
      ..crouchLatched = false
      ..planarVelocity.setZero()
      ..lean = 0
      ..isJumping = false
      ..fallSpeed = 0
      ..airTime = 0
      ..stamina = 1
      ..exhausted = false
      ..respawns += 1;
    world.events.fire(FirstPersonRespawned3DEvent(player));
  }

  static final Vector3 _up = Vector3(0, -1, 0);
  static final Vector3 _down = Vector3(0, 1, 0);
  static final Quaternion _turn = Quaternion.identity();
  final Vector3 _a = Vector3.zero(), _b = Vector3.zero(), _c = Vector3.zero(), _fwd = Vector3.zero();
  Physics3DQueries? _physicsQueries;

  Physics3DQueries? _queries() {
    final system = world.getSystem<Physics3DSystem>();
    if (system == null) return null;
    if (_physicsQueries?.system != system) _physicsQueries = Physics3DQueries(system);
    return _physicsQueries;
  }
}
