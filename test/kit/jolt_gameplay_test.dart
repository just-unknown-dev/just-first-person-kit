// The kit on Jolt: a first-person player walking, sprinting, crouching,
// sliding, jumping, climbing onto a ledge, vaulting a low wall, climbing a
// ladder and leaning into a wall; opening a door, taking the pistol,
// carrying and throwing a crate; punching and shooting, every way a gun is
// loaded, cleared, fitted and struck with, grenades and syringes; falling
// too far;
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
        ItemPickup3DComponent(item: 'pistol', ammo: 24, grenades: 2, syringes: 1, jamChance: 0.1),
      ], name: 'Pistol');
      run(2, pitch: -0.3);
      final c = player.getComponent<FirstPersonCombatComponent>()!;
      final r = player.getComponent<FirstPersonInteractorComponent>()!;
      input.pressed.add('interact');
      run(1, pitch: -0.3);
      expect(r.uses, 1, reason: 'the hand reaches at once');
      expect(r.useKind, FirstPersonUse.take);
      expect(c.items, ['fists'], reason: 'and is not there yet');
      run(60, pitch: -0.3);
      expect(c.grenades, 2);
      expect(c.syringes, 1);
      expect(c.wear['pistol'], 0.1);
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
      expect(c.act, FirstPersonWeapon.pistol.reloadEmpty);
      run((FirstPersonWeapon.pistol.reloadEmpty!.free / _dt).ceil() + 2);
      expect(c.rounds, 5);
      expect(c.reserve, 0);
      expect(hurt, greaterThan(0), reason: 'the shots hit it');
    }, skip: skip);

    /// The player holding [id], drawn and ready.
    FirstPersonCombatComponent hold(String id, {int reserve = 60}) {
      final c = player.getComponent<FirstPersonCombatComponent>()!
        ..items = ['fists', id]
        ..current = 1
        ..reserve = reserve;
      run(40);
      expect(c.state, FirstPersonCombatState.ready);
      return c;
    }

    void press(String action, {int then = 1, double pitch = 0}) {
      input.pressed.add(action);
      run(then, pitch: pitch);
    }

    int framesOf(double seconds) => (seconds / _dt).ceil() + 2;

    /// What the arsenal tells the game, as it happens.
    List<String> told() {
      final what = <String>[];
      world.events.on<WeaponHandled3DEvent>((e) => what.add(e.what));
      return what;
    }

    test('the first time out a gun is made ready, after that just drawn', () {
      final c = player.getComponent<FirstPersonCombatComponent>()!..items = ['fists', 'rifle'];
      final cues = <String>[];
      world.events.on<WeaponCue3DEvent>((e) => cues.add(e.cue));
      press('slot2', then: framesOf(FirstPersonWeapon.fists.holster!.free));
      expect(c.act, FirstPersonWeapon.rifle.ready);
      run(framesOf(FirstPersonWeapon.rifle.ready!.free));
      expect(c.state, FirstPersonCombatState.ready);
      expect(cues, ['draw', 'boltBack', 'boltHome'], reason: 'heard as the hands do it');
      press('slot1', then: 60);
      press('slot2', then: framesOf(FirstPersonWeapon.fists.holster!.free));
      expect(c.act, FirstPersonWeapon.rifle.draw);
    }, skip: skip);

    test('the rifle fires while held, at its rate, or once a press', () {
      final c = hold('rifle');
      var fired = 0;
      world.events.on<WeaponFired3DEvent>((_) => fired++);
      input.setDown('fire', true);
      run(60);
      input.setDown('fire', false);
      expect(fired, inInclusiveRange(10, 11), reason: 'ten and a half a second');
      expect(c.rounds, 30 - fired);
      expect(c.mode, FirstPersonFireMode.automatic);
      press('fireMode', then: framesOf(FirstPersonWeapon.rifle.modeSwitch!.free));
      expect(c.mode, FirstPersonFireMode.single);
      fired = 0;
      input
        ..setDown('fire', true)
        ..pressed.add('fire');
      run(60);
      expect(fired, 1);
    }, skip: skip);

    test('a round left in the chamber, the reload is shorter; the rounds are in before it ends', () {
      final c = hold('rifle');
      c.loaded['rifle'] = 4;
      press('reload');
      expect(c.act, FirstPersonWeapon.rifle.reload);
      run(framesOf(FirstPersonWeapon.rifle.reload!.at));
      expect(c.rounds, 30);
      expect(c.reserve, 60 - 26);
      expect(c.state, FirstPersonCombatState.reloading, reason: 'the hand is not back yet');
      run(framesOf(FirstPersonWeapon.rifle.reload!.free - FirstPersonWeapon.rifle.reload!.at));
      expect(c.state, FirstPersonCombatState.ready);
    }, skip: skip);

    test('climbing breaks a reload off: no rounds until it is done again', () {
      final c = hold('rifle');
      c.loaded['rifle'] = 4;
      box('Ledge', Vector3(0, -0.7, 2.0), Vector3(3, 1.4, 2));
      input.setVector('move', const Offset(0, -1));
      run(20);
      press('reload', then: 5);
      press('jump', then: 5);
      expect(control().move, FirstPersonMove.mantling);
      expect(c.doing, FirstPersonDoing.nothing);
      run(120);
      expect(c.rounds, 4);
    }, skip: skip);

    test('the shotgun: nine pellets a shot, told once; shells one at a time, until it fires', () {
      final c = hold('shotgun', reserve: 20);
      final d = dummy(z: 3);
      d.getComponent<Health3DComponent>()!.max = 500;
      d.getComponent<Health3DComponent>()!.current = 500;
      final harm = <double>[];
      world.events.on<Damaged3DEvent>((e) => harm.add(e.amount));
      WeaponFired3DEvent? shot;
      world.events.on<WeaponFired3DEvent>((e) => shot = e);
      press('fire', then: 30);
      expect(harm, hasLength(1), reason: 'one blow, however many pellets');
      expect(harm.single, greaterThan(FirstPersonWeapon.shotgun.damage * 4));
      expect(shot!.hits.length, greaterThan(4));
      expect(c.rounds, 5);
      c.loaded['shotgun'] = 1;
      press('reload', then: framesOf(FirstPersonWeapon.shotgun.loadStart!.free + FirstPersonWeapon.shotgun.loadShell!.length * 1.8));
      expect(c.rounds, 3, reason: 'two shells in');
      expect(c.reserve, 18);
      press('fire', then: framesOf(FirstPersonWeapon.shotgun.loadShell!.length + FirstPersonWeapon.shotgun.loadEnd!.free));
      expect(c.state, FirstPersonCombatState.ready, reason: 'the press stopped the loading');
      expect(c.rounds, lessThan(5));
      // From empty: one straight into the chamber, then the rest.
      c.loaded['shotgun'] = 0;
      press('reload');
      expect(c.act, FirstPersonWeapon.shotgun.reloadEmpty);
      run(60 * 8);
      expect(c.rounds, 6);
      expect(c.state, FirstPersonCombatState.ready);
    }, skip: skip);

    test('a worn gun jams, clicks, and is cleared with reload: the stuck round is lost', () {
      final c = hold('rifle');
      c.wear['rifle'] = 1;
      final what = told();
      press('fire', then: 10);
      input.setDown('fire', false);
      expect(c.isJammed, isTrue);
      final left = c.rounds;
      press('fire', then: 5);
      expect(what, contains('jammed'));
      expect(c.rounds, left);
      c.jams['rifle'] = 1; // a stubborn one
      press('reload');
      expect(c.act, FirstPersonWeapon.rifle.clear[1]);
      run(framesOf(FirstPersonWeapon.rifle.clear[1].free));
      expect(c.isJammed, isFalse);
      expect(c.rounds, left - 1);
      expect(what, contains('cleared'));
    }, skip: skip);

    test('a blow with the gun, each its own way in turn; with a pistol, the free hand', () {
      final c = hold('rifle');
      final d = dummy();
      d.getComponent<Health3DComponent>()!.current = 1000;
      final struck = <Struck3DEvent>[];
      world.events.on<Struck3DEvent>(struck.add);
      for (var i = 0; i < 3; i++) {
        press('strike');
        expect(c.act, FirstPersonWeapon.rifle.strikes[i]);
        run(framesOf(FirstPersonWeapon.rifle.strikes[i].free));
      }
      expect(struck, hasLength(3));
      expect(struck.every((e) => e.hit != null), isTrue);
      expect(d.getComponent<Health3DComponent>()!.current, 1000 - 3 * FirstPersonWeapon.rifle.strikeDamage);
      expect(FirstPersonWeapon.pistol.strikes.single.left, isTrue);
    }, skip: skip);

    test('a grenade flies, goes off, and hurts what no wall shields', () {
      final c = player.getComponent<FirstPersonCombatComponent>()!
        ..grenades = 1
        ..grenadeFuse = 1.2;
      final near = dummy(z: 9);
      box('Wall', Vector3(3, -1.5, 9), Vector3(0.3, 3, 4));
      final behind = world.createEntityWithComponents([
        TransformComponent(position: Vector3(4.2, -0.9, 9)),
        Collider3DComponent(shape: Collider3DShape.capsule, radius: 0.3, height: 1.8),
        RigidBody3DComponent(bodyType: Body3DType.kinematic),
        Health3DComponent(max: 60),
      ], name: 'Behind');
      final crate = world.createEntityWithComponents([
        TransformComponent(position: Vector3(-1.5, -0.3, 9)),
        Collider3DComponent(size: Vector3(0.6, 0.6, 0.6)),
        RigidBody3DComponent(mass: 8),
      ], name: 'Crate');
      run(20);
      Exploded3DEvent? bang;
      world.events.on<Exploded3DEvent>((e) => bang = e);
      press('grenade', then: framesOf(FirstPersonWeapons.throwGrenade.at));
      expect(c.grenades, 0);
      final grenade = world.findEntityByName('Grenade')!;
      expect(grenade.getComponent<RigidBody3DComponent>()!.linearVelocity.z, greaterThan(8));
      run(framesOf(1.2));
      expect(bang, isNotNull);
      expect(bang!.source, player);
      expect(near.getComponent<Health3DComponent>()!.current, lessThan(60));
      expect(behind.getComponent<Health3DComponent>()!.current, 60, reason: 'the wall took it');
      expect(crate.getComponent<RigidBody3DComponent>()!.linearVelocity.length, greaterThan(1));
      press('grenade', then: 5);
      expect(c.doing, FirstPersonDoing.nothing, reason: 'none left');
    }, skip: skip);

    test('a barrel goes off when shot to nothing, and never by itself', () {
      hold('pistol');
      world.createEntityWithComponents([
        TransformComponent(position: Vector3(0, -1.5, 8)),
        Collider3DComponent(size: Vector3(0.8, 0.8, 0.8)),
        RigidBody3DComponent(bodyType: Body3DType.static),
        Health3DComponent(max: 30),
        Grenade3DComponent(fuse: 0),
      ], name: 'Barrel');
      var bangs = 0;
      world.events.on<Exploded3DEvent>((_) => bangs++);
      run(200);
      expect(bangs, 0);
      press('fire', then: 5);
      expect(bangs, 1);
      expect(world.findEntityByName('Barrel'), isNull);
    }, skip: skip);

    test('a syringe heals, once it is in, and only the hurt', () {
      final c = player.getComponent<FirstPersonCombatComponent>()!..syringes = 2;
      final h = player.getComponent<Health3DComponent>()!;
      press('heal', then: 5);
      expect(c.doing, FirstPersonDoing.nothing, reason: 'whole');
      h.current = 30;
      press('heal', then: 30);
      expect(h.current, 30);
      run(framesOf(FirstPersonWeapons.useSyringe.at));
      expect(h.current, 30 + c.healAmount);
      expect(c.syringes, 1);
    }, skip: skip);

    test('a suppressor goes on and off, and its shots say so', () {
      final c = hold('rifle');
      final quiet = <bool>[];
      world.events.on<WeaponFired3DEvent>((e) => quiet.add(e.suppressed));
      press('attach', then: framesOf(FirstPersonWeapon.rifle.suppress!.free));
      expect(c.isSuppressed, isTrue);
      input.setDown('fire', true);
      run(1);
      input.setDown('fire', false);
      run(20);
      press('attach', then: framesOf(FirstPersonWeapon.rifle.unsuppress!.free));
      expect(c.isSuppressed, isFalse);
      expect(quiet, [true]);
    }, skip: skip);

    test('the bipod wants something under it, and folds when the player walks off', () {
      final c = hold('rifle');
      press('steady', then: 5);
      expect(c.canSteady, isFalse);
      expect(c.doing, FirstPersonDoing.nothing, reason: 'nothing to rest it on');
      box('Bench', Vector3(0, -0.6, 0.7), Vector3(2, 1.2, 0.5));
      run(5);
      expect(c.canSteady, isTrue);
      press('steady', then: framesOf(FirstPersonWeapon.rifle.bipodDown!.free));
      expect(c.steadied, isTrue);
      input.setVector('move', const Offset(0, 1));
      run(framesOf(FirstPersonWeapon.rifle.bipodUp!.free) + 10);
      expect(c.steadied, isFalse);
    }, skip: skip);

    test('looking at the gun gives way to using it', () {
      final c = hold('rifle');
      press('inspect', then: 20);
      expect(c.doing, FirstPersonDoing.inspect);
      input.setDown('aim', true);
      run(3);
      expect(c.doing, FirstPersonDoing.nothing);
      expect(c.aim, greaterThan(0));
      input.setDown('aim', false);
      press('checkRounds', then: framesOf(FirstPersonWeapon.rifle.check!.at));
      expect(c.sinceCheck, lessThan(0.2));
      input.setDown('fire', true);
      run(3);
      input.setDown('fire', false);
      expect(c.shots, greaterThan(0));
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
