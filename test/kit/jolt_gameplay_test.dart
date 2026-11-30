// The kit on Jolt: a first-person player walking, sprinting, crouching,
// sliding, jumping, climbing onto a ledge, vaulting a low wall, climbing a
// ladder and leaning into a wall; opening a door, taking the pistol,
// carrying and throwing a crate; punching and shooting; falling too far;
// dying and being put back — with the real physics.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:just_first_person_kit/just_first_person_kit.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine/just_game_engine_3d.dart';

const _dt = 1 / 60;
final _backend = JoltPhysicsEngine();

void main() {
  final skip = _backend.unavailableReason;

  late World world;
  late Entity player;
  late InputComponent input;
  late OutputCamera camera;

  Vector3 at() => player.getComponent<TransformComponent>()!.position;
  FirstPersonControllerComponent control() => player.getComponent<FirstPersonControllerComponent>()!;
  CharacterBody3DComponent body() => player.getComponent<CharacterBody3DComponent>()!;

  /// The camera at the player's eyes, looking along [yaw] and [pitch].
  void look({double yaw = 0, double pitch = 0}) {
    final p = at();
    camera
      ..position = Offset(p.x, p.y - 1.62)
      ..z = p.z
      ..yaw = yaw
      ..pitch = pitch;
  }

  void run(int frames, {double yaw = 0, double pitch = 0}) {
    for (var i = 0; i < frames; i++) {
      look(yaw: yaw, pitch: pitch);
      world.update(_dt);
      input.pressed.clear();
    }
  }

  Entity box(String name, Vector3 centre, Vector3 size, [List<Component> more = const []]) =>
      world.createEntityWithComponents([
        TransformComponent(position: centre),
        Collider3DComponent(size: size),
        ...more,
      ], name: name);

  setUp(() {
    if (skip != null) return;
    final physics = _backend.createWorld(Physics3DWorldSettings());
    camera = OutputCamera();
    world = World()..initialize();
    world
      ..addSystem(FirstPersonControllerSystem(cameraYaw: () => camera.yaw))
      ..addSystem(FirstPersonInteractionSystem(camera: camera))
      ..addSystem(FirstPersonCombatSystem(camera: camera, seed: 1))
      ..addSystem(Physics3DSystem(physics));
    addTearDown(() {
      world.dispose();
      physics.dispose();
    });
    // A 60 m floor, its top at y = 0 (+Y is down).
    box('Floor', Vector3(0, 0.5, 0), Vector3(60, 1, 60), [Surface3DComponent(surface: 'concrete')]);
    input = InputComponent();
    player = world.createEntityWithComponents([
      TransformComponent(position: Vector3(0, 0, 0)),
      CharacterBody3DComponent(radius: 0.35),
      FirstPersonControllerComponent(),
      FirstPersonInteractorComponent(),
      FirstPersonCombatComponent(),
      Health3DComponent(regenRate: 0),
      input,
    ], name: 'Player');
    run(20);
  });

  group('moving', () {
    test('it walks where the camera looks', () {
      input.setVector('move', const Offset(0, -1));
      run(60, yaw: math.pi / 2);
      expect(at().x, greaterThan(3), reason: 'yaw π/2 looks along +X');
      expect(at().z.abs(), lessThan(0.2));
      expect(control().isGrounded, isTrue);
    }, skip: skip);

    test('a sprint is faster and uses stamina, which comes back', () {
      input
        ..setVector('move', const Offset(0, -1))
        ..setDown('sprint', true);
      run(90);
      expect(control().isSprinting, isTrue);
      expect(control().planarSpeed, closeTo(control().sprintSpeed, 0.2));
      final left = control().stamina;
      expect(left, lessThan(0.8));
      input
        ..setDown('sprint', false)
        ..setVector('move', Offset.zero);
      run(180);
      expect(control().stamina, greaterThan(left));
    }, skip: skip);

    test('a crouch lowers the body, and it stands only where there is room', () {
      input.setDown('crouch', true);
      run(5);
      expect(control().stance, FirstPersonStance.crouching);
      expect(body().effectiveHeight, control().crouchHeight);
      // A low roof over it: let go, it stays down.
      box('Roof', Vector3(0, -1.45, 0), Vector3(3, 0.2, 3));
      run(2);
      input.setDown('crouch', false);
      run(10);
      expect(control().stance, FirstPersonStance.crouching, reason: 'no room to stand');
    }, skip: skip);

    test('crouching at a run slides, faster than a crouch, then slows', () {
      input
        ..setVector('move', const Offset(0, -1))
        ..setDown('sprint', true);
      run(70);
      input.setDown('crouch', true);
      run(2);
      expect(control().stance, FirstPersonStance.sliding);
      expect(control().planarSpeed, greaterThan(control().sprintSpeed));
      run(120);
      expect(control().stance, FirstPersonStance.crouching, reason: 'it slowed to a crouch');
    }, skip: skip);

    test('a jump pressed just before landing is kept, and it jumps again', () {
      input.pressed.add('jump');
      run(1);
      expect(control().isJumping, isTrue);
      // Falling back: press a moment before the feet touch.
      var jumps = 0;
      world.events.on<FirstPersonJumped3DEvent>((_) => jumps++);
      for (var i = 0; i < 120; i++) {
        if (!control().isGrounded && body().velocity.y > 0 && at().y > -0.25 && jumps == 0) {
          input.pressed.add('jump');
        }
        run(1);
      }
      expect(jumps, 1, reason: 'the early press was buffered');
    }, skip: skip);
  });

  group('ledges and ladders', () {
    test('a jump against a ledge climbs onto it', () {
      // A ledge 1.4 m high, 2 m ahead.
      box('Ledge', Vector3(0, -0.7, 2.6), Vector3(3, 1.4, 2));
      input.setVector('move', const Offset(0, -1));
      run(25);
      var climbed = false;
      world.events.on<FirstPersonMantled3DEvent>((e) => climbed = !e.vault);
      input.pressed.add('jump');
      run(60);
      expect(climbed, isTrue);
      expect(at().y, closeTo(-1.4, 0.1), reason: 'standing on top');
      expect(control().move, FirstPersonMove.free);
    }, skip: skip);

    test('a low thin wall is vaulted, landing beyond it', () {
      box('Wall', Vector3(0, -0.45, 1.5), Vector3(3, 0.9, 0.25));
      input.setVector('move', const Offset(0, -1));
      run(12);
      var vaulted = false;
      world.events.on<FirstPersonMantled3DEvent>((e) => vaulted = e.vault);
      input.pressed.add('jump');
      run(90);
      expect(vaulted, isTrue);
      expect(at().z, greaterThan(1.9), reason: 'over the wall');
      expect(at().y, closeTo(0, 0.08), reason: 'back on the floor');
    }, skip: skip);

    test('a ladder is climbed with forward, and left at the top', () {
      // A 4 m tower with a ladder zone on its near face.
      box('Tower', Vector3(0, -2, 3), Vector3(3, 4, 2));
      box('Ladder', Vector3(0, -2.1, 1.75), Vector3(0.8, 4.2, 0.5), [
        RigidBody3DComponent(bodyType: Body3DType.static, isSensor: true),
        Ladder3DComponent(),
      ]);
      input.setVector('move', const Offset(0, -1));
      var climbing = false;
      world.events.on<FirstPersonLadder3DEvent>((e) => climbing |= e.on);
      run(130);
      input.setVector('move', Offset.zero);
      run(30);
      expect(climbing, isTrue);
      expect(at().y, lessThan(-3.9), reason: 'up on the tower');
      expect(control().move, FirstPersonMove.free);
    }, skip: skip);

    test('a lean is cut short by a wall beside it', () {
      input.setDown('leanRight', true);
      run(30);
      expect(control().lean, closeTo(1, 1e-6));
      input.setDown('leanRight', false);
      run(30);
      box('Wall', Vector3(0.45, -1, 0), Vector3(0.2, 2, 3));
      input.setDown('leanRight', true);
      run(30);
      expect(control().lean, inExclusiveRange(0.3, 0.7), reason: 'as far as the wall allows');
    }, skip: skip);
  });

  group('reaching into the world', () {
    test('a door opens away from the player and shuts again', () {
      // Hinge 1.5 m ahead, the door along +X.
      final door = world.createEntityWithComponents([
        TransformComponent(position: Vector3(-0.5, 0, 1.5)),
        Collider3DComponent(size: Vector3(1, 2.1, 0.08), offset: Vector3(0.5, -1.05, 0)),
        RigidBody3DComponent(bodyType: Body3DType.kinematic),
        Door3DComponent(),
      ], name: 'Door');
      run(2);
      expect(player.getComponent<FirstPersonInteractorComponent>()!.prompt, 'Open');
      input.pressed.add('interact');
      run(60);
      final d = door.getComponent<Door3DComponent>()!;
      expect(d.open, isTrue);
      expect(d.angle.abs(), closeTo(d.openAngle, 1e-6));
      expect(d.side, -1, reason: 'the player stands on its −Z side: it swings to +Z');
      // Looking at it, open: shut it again.
      input.pressed.add('interact');
      run(60, yaw: -0.27);
      expect(d.open, isFalse);
      expect(d.angle, 0);
    }, skip: skip);

    test('the pistol is taken into the hands, with its rounds', () {
      world.createEntityWithComponents([
        TransformComponent(position: Vector3(0, -1.2, 1.2)),
        Collider3DComponent(size: Vector3(0.3, 0.3, 0.3)),
        RigidBody3DComponent(bodyType: Body3DType.static),
        ItemPickup3DComponent(item: 'pistol', ammo: 24),
      ], name: 'Pistol');
      run(2, pitch: -0.3);
      input.pressed.add('interact');
      run(60, pitch: -0.3);
      final c = player.getComponent<FirstPersonCombatComponent>()!;
      expect(c.items, ['fists', 'pistol']);
      expect(c.weapon.id, 'pistol');
      expect(c.rounds, 12);
      expect(c.reserve, 36 + 24);
      expect(world.findEntityByName('Pistol'), isNull, reason: 'taken');
    }, skip: skip);

    test('a crate is carried, then thrown along the view', () {
      final crate = world.createEntityWithComponents([
        TransformComponent(position: Vector3(0, -0.3, 1.4)),
        Collider3DComponent(size: Vector3(0.6, 0.6, 0.6)),
        RigidBody3DComponent(mass: 8),
        Grabbable3DComponent(),
      ], name: 'Crate');
      run(30, pitch: -0.75);
      input.pressed.add('interact');
      run(1, pitch: -0.75);
      run(40);
      final r = player.getComponent<FirstPersonInteractorComponent>()!;
      expect(r.holding, crate);
      final p = crate.getComponent<TransformComponent>()!.position;
      expect(p.y, lessThan(-1.2), reason: 'held up at eye level');
      input.pressed.add('fire');
      run(1);
      expect(r.holding, isNull);
      expect(r.throws, 1);
      expect(player.getComponent<FirstPersonCombatComponent>()!.shots, 0, reason: 'the throw used the press');
      run(20);
      expect(crate.getComponent<RigidBody3DComponent>()!.linearVelocity.z, greaterThan(4));
    }, skip: skip);
  });

  group('combat', () {
    Entity dummy({double z = 1.0}) => world.createEntityWithComponents([
      TransformComponent(position: Vector3(0, -0.9, z)),
      Collider3DComponent(shape: Collider3DShape.capsule, radius: 0.3, height: 1.8),
      RigidBody3DComponent(bodyType: Body3DType.kinematic),
      Health3DComponent(max: 60),
      HitReaction3DComponent(recoverTime: 0.5),
    ], name: 'Dummy');

    test('fists strike in turn, left then right, and hurt what they hit', () {
      final d = dummy();
      final hits = <int>[];
      world.events.on<Struck3DEvent>((e) => hits.add(e.hit == null ? -1 : e.hand));
      run(40);
      input.pressed.add('fire');
      run(30);
      input.pressed.add('fire');
      run(30);
      expect(hits, [0, 1]);
      final h = d.getComponent<Health3DComponent>()!;
      expect(h.current, 60 - 2 * FirstPersonWeapon.fists.damage);
    }, skip: skip);

    test('the pistol fires its rounds, clicks empty, and reloads', () {
      final c = player.getComponent<FirstPersonCombatComponent>()!
        ..items = ['fists', 'pistol']
        ..current = 1
        ..reserve = 5;
      final d = dummy(z: 6);
      run(40);
      expect(c.state, FirstPersonCombatState.ready);
      var fired = 0, hurt = 0.0;
      world.events.on<WeaponFired3DEvent>((_) => fired++);
      world.events.on<Damaged3DEvent>((e) => hurt += e.target == d ? e.amount : 0);
      for (var i = 0; i < 13; i++) {
        input.pressed.add('fire');
        run(12);
      }
      expect(fired, 12);
      expect(c.dryFires, 1);
      expect(c.state, FirstPersonCombatState.reloading, reason: 'an empty click reloads');
      run((FirstPersonWeapon.pistol.reloadTime / _dt).ceil() + 2);
      expect(c.rounds, 5);
      expect(c.reserve, 0);
      expect(hurt, greaterThan(0), reason: 'the shots hit it');
    }, skip: skip);

    test('a beaten dummy goes down and gets up again', () {
      final d = dummy(z: 6);
      final h = d.getComponent<Health3DComponent>()!;
      world.getSystem<FirstPersonCombatSystem>()!.damage(d, 100, source: player);
      expect(h.isDead, isTrue);
      run(45);
      expect(h.current, h.max, reason: 'up again, healed');
    }, skip: skip);

    test('the world shifting mid-climb: it lands on the ledge, and its spawn moved with it', () {
      box('Ledge', Vector3(0, -0.7, 2.6), Vector3(3, 1.4, 2));
      input.setVector('move', const Offset(0, -1));
      run(25);
      input.pressed.add('jump');
      for (var i = 0; i < 30 && control().move == FirstPersonMove.free; i++) {
        run(1);
      }
      expect(control().move, isNot(FirstPersonMove.free), reason: 'climbing');
      run(3);
      world.floatingOrigin.shift(Vector3(1024, 0, -512));
      run(60);
      expect(control().move, FirstPersonMove.free);
      expect(at().y, closeTo(-1.4, 0.1), reason: 'standing on top');
      expect(at().x, closeTo(-1024, 0.5));
      expect(at().z, inInclusiveRange(1.6 + 512, 3.6 + 512), reason: 'on the ledge, moved with the world');
      input.setVector('move', Offset.zero);
      final h = player.getComponent<Health3DComponent>()!;
      world.getSystem<FirstPersonCombatSystem>()!.damage(player, 500);
      run((h.respawnTime / _dt).ceil() + 5);
      expect(at().x, closeTo(-1024, 0.05), reason: 'back at its spawn, moved with the world');
      expect(at().z, closeTo(512, 0.05));
    }, skip: skip);

    test('a long fall hurts; dying puts the player back at its spawn', () {
      final h = player.getComponent<Health3DComponent>()!;
      // Up 12 m, dropped.
      player.getComponent<TransformComponent>()!.position.setValues(0, -12, 0);
      run(120);
      expect(h.current, lessThan(h.max));
      world.getSystem<FirstPersonCombatSystem>()!.damage(player, 500);
      expect(h.isDead, isTrue);
      input.setVector('move', const Offset(0, -1));
      run(30);
      expect(at().z.abs(), lessThan(0.05), reason: 'the dead do not walk');
      var respawned = false;
      world.events.on<FirstPersonRespawned3DEvent>((_) => respawned = true);
      run((h.respawnTime / _dt).ceil() + 5);
      expect(respawned, isTrue);
      expect(h.current, h.max);
    }, skip: skip);
  });
}
