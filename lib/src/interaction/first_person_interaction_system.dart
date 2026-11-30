import 'dart:math' as math;

import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine/just_game_engine_3d.dart';

import '../camera/first_person_view.dart';
import '../combat/first_person_combat_component.dart';
import '../combat/first_person_weapon.dart';
import 'interaction_components.dart';

/// What a first-person player looks at and does with it, before physics
/// (so a carried thing's pull is in the step): finds the [focus] within
/// reach along the view and what using it would do; `interact` opens and
/// shuts doors, takes pickups, picks things up and puts them down, and uses
/// the rest ([Interacted3DEvent]); `fire` throws what it carries. Swings
/// every [Door3DComponent] toward open or shut.
class FirstPersonInteractionSystem extends System {
  /// A system looking along [camera].
  FirstPersonInteractionSystem({required this.camera});

  /// The view the player looks through.
  final OutputCamera camera;

  @override
  int get priority => SystemPriorities.playerControl - 2;

  @override
  List<Type> get requiredComponents => const [TransformComponent, FirstPersonInteractorComponent, InputComponent];

  final Vector3 _eye = Vector3.zero(), _fwd = Vector3.zero(), _v = Vector3.zero();

  @override
  void update(double deltaTime) {
    if (deltaTime <= 0) return;
    _swingDoors(deltaTime);
    final queries = _queries();
    FirstPersonView.eyeInto(camera, _eye);
    FirstPersonView.forwardInto(camera, _fwd);
    for (final player in entities) {
      if (!player.isActive) continue;
      final r = player.getComponent<FirstPersonInteractorComponent>()!;
      final input = player.getComponent<InputComponent>()!;
      final held = r.holding;
      if (held != null) {
        if (!held.isAlive) {
          r.holding = null;
        } else {
          _carry(player, r, held, input, deltaTime);
          continue;
        }
      }
      // What it looks at.
      final hit = queries?.raycast(_eye, _fwd, maxDistance: r.reach, ignore: player, includeSensors: false);
      final target = hit == null ? null : _usable(hit.entity);
      r
        ..focus = target
        ..prompt = target == null ? '' : _promptOf(target, r);
      if (target == null || !input.wasPressed(r.interactAction)) continue;
      _use(player, r, target);
    }
  }

  /// The entity [e] or its parent that can be used, or null.
  Entity? _usable(Entity? e) {
    for (var at = e, depth = 0; at != null && depth < 3; depth++) {
      if (at.hasComponent<Door3DComponent>() ||
          at.hasComponent<ItemPickup3DComponent>() ||
          at.hasComponent<Grabbable3DComponent>() ||
          (at.getComponent<Interactable3DComponent>()?.enabled ?? false)) {
        return at;
      }
      final parent = at.getComponent<ParentComponent>()?.parentId;
      at = parent == null ? null : world.getEntity(parent);
    }
    return null;
  }

  String _promptOf(Entity e, FirstPersonInteractorComponent r) {
    final door = e.getComponent<Door3DComponent>();
    if (door != null) return door.locked ? 'Locked' : (door.open ? 'Close' : 'Open');
    final pickup = e.getComponent<ItemPickup3DComponent>();
    if (pickup != null) {
      if (pickup.prompt.isNotEmpty) return pickup.prompt;
      return pickup.item.isEmpty ? 'Take ammo' : 'Take ${FirstPersonWeapons.of(pickup.item).name}';
    }
    final grab = e.getComponent<Grabbable3DComponent>();
    if (grab != null) {
      final rigid = e.getComponent<RigidBody3DComponent>();
      return rigid != null && rigid.mass > r.maxHoldMass ? 'Too heavy' : grab.prompt;
    }
    return e.getComponent<Interactable3DComponent>()?.prompt ?? '';
  }

  void _use(Entity player, FirstPersonInteractorComponent r, Entity target) {
    final door = target.getComponent<Door3DComponent>();
    if (door != null) {
      if (door.locked) return;
      r.uses++;
      final t = target.getComponent<TransformComponent>()!;
      door.closedYaw ??= t.eulerY;
      if (!door.open) {
        // Away from the player: which side of the shut door it stands.
        final p = player.getComponent<TransformComponent>()!.position;
        final yaw = door.closedYaw!;
        final side = (p.x - t.position.x) * math.sin(yaw) + (p.z - t.position.z) * math.cos(yaw);
        door.side = side >= 0 ? 1 : -1;
      }
      door
        ..open = !door.open
        ..openFor = 0;
      world.events.fire(DoorMoved3DEvent(player, target, open: door.open));
      return;
    }
    final pickup = target.getComponent<ItemPickup3DComponent>();
    if (pickup != null) {
      r.uses++;
      final combat = player.getComponent<FirstPersonCombatComponent>();
      if (combat != null) {
        if (pickup.item.isNotEmpty && !combat.items.contains(pickup.item)) {
          combat.items = [...combat.items, pickup.item];
          final weapon = FirstPersonWeapons.of(pickup.item);
          if (weapon.magazine > 0) combat.loaded[weapon.id] = weapon.magazine;
          // Into the hands at once.
          if (combat.state == FirstPersonCombatState.ready) {
            combat
              ..next = combat.items.length - 1
              ..state = FirstPersonCombatState.holstering
              ..stateTime = 0.25;
          }
        }
        combat.reserve += pickup.ammo;
      }
      world.events.fire(ItemTaken3DEvent(player, pickup.item, pickup.ammo));
      world.destroyEntity(target);
      return;
    }
    final grab = target.getComponent<Grabbable3DComponent>();
    final rigid = target.getComponent<RigidBody3DComponent>();
    if (grab != null && rigid != null) {
      if (rigid.bodyType != Body3DType.dynamic || rigid.mass > r.maxHoldMass) return;
      r
        ..holding = target
        ..uses += 1;
      grab.held = true;
      rigid
        ..gravityScaleOverride = 0
        ..pendingWake = true;
      world.events.fire(Grabbed3DEvent(player, target, held: true));
      return;
    }
    final use = target.getComponent<Interactable3DComponent>();
    if (use != null && use.enabled) {
      r.uses++;
      if (use.once) use.enabled = false;
      world.events.fire(Interacted3DEvent(player, target));
    }
  }

  void _carry(Entity player, FirstPersonInteractorComponent r, Entity held, InputComponent input, double dt) {
    final rigid = held.getComponent<RigidBody3DComponent>();
    final t = held.getComponent<TransformComponent>();
    final grab = held.getComponent<Grabbable3DComponent>();
    r
      ..focus = held
      ..prompt = 'Drop';
    if (rigid == null || t == null) {
      r.holding = null;
      return;
    }
    // Thrown, or put down.
    if (input.wasPressed(r.throwAction)) {
      final speed = r.throwSpeed * math.min(1.0, 12 / math.max(rigid.mass, 1));
      _release(player, r, held, rigid, grab);
      rigid.setVelocity(_v..setFrom(_fwd)..scale(speed));
      r
        ..throws += 1
        ..usedFire = true;
      world.events.fire(Grabbed3DEvent(player, held, held: false, thrown: true));
      return;
    }
    if (input.wasPressed(r.interactAction)) {
      _release(player, r, held, rigid, grab);
      rigid.setVelocity(_v..setFrom(rigid.linearVelocity)..scale(0.4));
      world.events.fire(Grabbed3DEvent(player, held, held: false));
      return;
    }
    // Pulled to where it is carried; let go if it snags or is stood on.
    final target = _v
      ..setFrom(_fwd)
      ..scale(r.holdDistance)
      ..add(_eye);
    final dx = target.x - t.position.x, dy = target.y - t.position.y, dz = target.z - t.position.z;
    final gap = math.sqrt(dx * dx + dy * dy + dz * dz);
    final standing = player.getComponent<CharacterBody3DComponent>()?.groundEntity == held;
    if (gap > 2.4 || standing) {
      _release(player, r, held, rigid, grab);
      world.events.fire(Grabbed3DEvent(player, held, held: false));
      return;
    }
    const pull = 14.0, top = 16.0;
    var vx = dx * pull, vy = dy * pull, vz = dz * pull;
    final speed = math.sqrt(vx * vx + vy * vy + vz * vz);
    if (speed > top) {
      vx *= top / speed;
      vy *= top / speed;
      vz *= top / speed;
    }
    rigid
      ..setVelocity(Vector3(vx, vy, vz))
      ..pendingAngularVelocity = (Vector3.copy(rigid.angularVelocity)..scale(0.7))
      ..pendingWake = true;
  }

  void _release(
    Entity player,
    FirstPersonInteractorComponent r,
    Entity held,
    RigidBody3DComponent rigid,
    Grabbable3DComponent? grab,
  ) {
    r.holding = null;
    grab?.held = false;
    rigid
      ..gravityScaleOverride = null
      ..pendingWake = true;
  }

  void _swingDoors(double dt) {
    for (final e in world.query(const [Door3DComponent, TransformComponent])) {
      final door = e.getComponent<Door3DComponent>()!;
      final t = e.getComponent<TransformComponent>()!;
      final want = door.open ? door.openAngle * door.side : 0.0;
      if (door.open && door.closeAfter > 0) {
        door.openFor += dt;
        if (door.openFor >= door.closeAfter) {
          door.open = false;
          world.events.fire(DoorMoved3DEvent(null, e, open: false));
        }
      }
      if (door.angle == want) continue;
      door.closedYaw ??= t.eulerY;
      final step = door.speed * dt;
      door.angle += (want - door.angle).clamp(-step, step);
      t.eulerY = door.closedYaw! + door.angle;
    }
  }

  Physics3DQueries? _physicsQueries;

  Physics3DQueries? _queries() {
    final system = world.getSystem<Physics3DSystem>();
    if (system == null) return null;
    if (_physicsQueries?.system != system) _physicsQueries = Physics3DQueries(system);
    return _physicsQueries;
  }
}
