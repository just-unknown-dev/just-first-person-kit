// The kit's parts without physics: every component saved and loaded, the
// camera's feel laid over a shot, recoil and its recovery, the hands' clips
// and the bones they hide.
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:just_first_person_kit/just_first_person_kit.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine/just_game_engine_3d.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('definitions', () {
    late EngineContext context;
    setUp(() => context = EngineContext(extensions: [FirstPersonKit.extension]));
    tearDown(() => context.dispose());

    T roundTrip<T extends Component>(T component) {
      final json = jsonDecode(jsonEncode(context.definitions.encode(component)));
      final back = context.definitions.decode(json as Map<String, dynamic>);
      expect(back, isA<T>());
      return back! as T;
    }

    test('every component survives a save and a load', () {
      final controller = roundTrip(FirstPersonControllerComponent(walkSpeed: 3.3, crouchToggle: true, leanLeftAction: 'q'));
      expect(controller.walkSpeed, 3.3);
      expect(controller.crouchToggle, isTrue);
      expect(controller.leanLeftAction, 'q');
      expect(roundTrip(FirstPersonCameraComponent(headBob: 0, invertY: true)).headBob, 0);
      expect(roundTrip(FirstPersonViewmodelComponent(fieldOfView: 0.9)).fieldOfView, 0.9);
      expect(roundTrip(FirstPersonBodyComponent(hidden: ['Head'])).hidden, ['Head']);
      final combat = roundTrip(
        FirstPersonCombatComponent(items: ['fists', 'pistol'], reserve: 7, grenades: 3, grenadeModel: 'g.glb', strikeAction: 'bash'),
      );
      expect((combat.grenades, combat.grenadeModel, combat.strikeAction), (3, 'g.glb', 'bash'));
      expect(combat.items, ['fists', 'pistol']);
      expect(combat.reserve, 7);
      expect(roundTrip(FirstPersonInteractorComponent(reach: 3)).reach, 3);
      expect(roundTrip(Interactable3DComponent(prompt: 'Press', once: true)).once, isTrue);
      expect(roundTrip(Door3DComponent(locked: true)).locked, isTrue);
      expect(roundTrip(Grabbable3DComponent(prompt: 'Lift')).prompt, 'Lift');
      final pickup = roundTrip(ItemPickup3DComponent(item: '', ammo: 9, grenades: 2, syringes: 3, jamChance: 0.05));
      expect((pickup.ammo, pickup.grenades, pickup.syringes, pickup.jamChance), (9, 2, 3, 0.05));
      expect(roundTrip(Grenade3DComponent(fuse: 0, radius: 7)).radius, 7);
      expect(roundTrip(Ladder3DComponent(facing: -1.5)).facing, -1.5);
      expect(roundTrip(Surface3DComponent(surface: 'metal')).surface, 'metal');
      final health = roundTrip(Health3DComponent(max: 80, regenRate: 5));
      expect(health.max, 80);
      expect(health.current, 80);
      expect(roundTrip(HitReaction3DComponent(hitClip: 'flinch')).hitClip, 'flinch');
    });

    test('the feel stage is in every brain', () {
      expect(context.cameraRegistries.stages.stageFor(FirstPersonCameraComponent()), isA<FirstPersonFeelStage>());
    });
  });

  group('the camera', () {
    test('the feel moves the eyes in the view\'s own axes, rolls and widens', () {
      final c = FirstPersonCameraComponent()
        ..offset.setValues(0.4, 0.1, 0)
        ..roll = 0.1
        ..fovAdd = 0.2;
      final state = const CameraState(
        position: Offset(1, -2),
        z: 3,
        yaw: math.pi / 2,
        lens: CameraLens.perspective(fieldOfView: 1.2),
      );
      final world = World()..initialize();
      final context = CameraStageContext(
        brain: CameraBrain(OutputCamera()),
        world: world,
        entity: world.createEntity(),
        vcam: VirtualCameraComponent(),
        memory: CameraRigMemory(),
        viewportSize: const Size(800, 450),
        snap: true,
      );
      final out = const FirstPersonFeelStage().apply(context, c, state, 1 / 60);
      // Yaw π/2 looks along +X: its right is −Z, its down +Y.
      expect(out.position.dx, closeTo(1, 1e-9));
      expect(out.position.dy, closeTo(-1.9, 1e-9));
      expect(out.z, closeTo(3 - 0.4, 1e-9));
      expect(out.rotation, closeTo(0.1, 1e-9));
      expect(out.lens.fieldOfView, closeTo(1.4, 1e-9));
    });

    test('recoil turns the view up quickly and most of it comes back', () {
      final eyes = FirstPersonComponent();
      final c = FirstPersonCameraComponent()..kick(pitch: 0.05);
      for (var i = 0; i < 6; i++) {
        FirstPersonLookSystem.applyRecoil(eyes, c, 1 / 60);
      }
      final top = eyes.pitch;
      expect(top, greaterThan(0.04));
      for (var i = 0; i < 120; i++) {
        FirstPersonLookSystem.applyRecoil(eyes, c, 1 / 60);
      }
      expect(eyes.pitch, lessThan(top * 0.5), reason: 'won back');
      expect(eyes.pitch, greaterThan(0), reason: 'not all of it');
    });

    test('the jolt of a shot is the same at any frame rate, and settles on slow frames', () {
      double after(double seconds, double dt) {
        final eyes = FirstPersonComponent();
        final c = FirstPersonCameraComponent()..kick(visual: 0.01);
        for (var t = 0.0; t < seconds - 1e-9; t += dt) {
          FirstPersonLookSystem.applyRecoil(eyes, c, dt);
        }
        return c.kickAngle;
      }

      expect(after(0.1, 0.1), closeTo(after(0.1, 0.01), 1e-9));
      expect(after(0.1, 0.01), greaterThan(0.005));

      // Ten shots a second at ten frames a second: jolted, never thrown.
      final eyes = FirstPersonComponent();
      final c = FirstPersonCameraComponent();
      var most = 0.0;
      for (var i = 0; i < 40; i++) {
        c.kick(visual: 0.01);
        FirstPersonLookSystem.applyRecoil(eyes, c, 0.1);
        most = math.max(most, c.kickAngle.abs());
      }
      expect(most, lessThan(0.02));
    });

    test('the bob drops the eyes as each foot lands and is off at 0', () {
      final eyes = FirstPersonComponent();
      final player = World().createEntity();
      final controller = FirstPersonControllerComponent()
        ..isGrounded = true
        ..planarVelocity.setValues(0, 0, 4.2)
        ..stepPhase = 3;
      final c = FirstPersonCameraComponent();
      for (var i = 0; i < 60; i++) {
        FirstPersonLookSystem.feel(c, eyes, controller, player, 1 / 60, 0);
      }
      expect(c.offset.y, greaterThan(0.03), reason: 'a footfall: the eyes are low');
      c.headBob = 0;
      FirstPersonLookSystem.feel(c, eyes, controller, player, 1 / 60, 0);
      expect(c.offset.y, closeTo(0, 1e-9));
    });
  });

  group('the arsenal', () {
    test('every act takes effect and frees the hands within its clip, its cues in order', () {
      for (final w in FirstPersonWeapons.all.values) {
        final acts = [
          w.draw, w.ready, w.holster, w.reload, w.reloadEmpty, w.loadStart, w.loadShell, w.loadEnd, w.check, w.inspect,
          w.modeSwitch, w.suppress, w.unsuppress, w.bipodDown, w.bipodUp, ...w.clear, ...w.strikes, //
        ].nonNulls;
        for (final a in [...acts, FirstPersonWeapons.throwGrenade, FirstPersonWeapons.useSyringe]) {
          expect(a.at, lessThanOrEqualTo(a.free), reason: a.clip);
          expect(a.free, lessThanOrEqualTo(a.seconds), reason: a.clip);
          var last = 0.0;
          for (final (t, _) in a.cues) {
            expect(t, inInclusiveRange(last, a.length), reason: a.clip);
            last = t;
          }
        }
      }
      final twice = FirstPersonWeapon.pistol.reload!.taking(0.95);
      expect(twice.speed, closeTo(2, 1e-9));
      expect(twice.at, closeTo(FirstPersonWeapon.pistol.reload!.at / 2, 1e-9));
    });

    test('the kit knows its fists and its guns', () {
      expect(FirstPersonWeapons.of('pistol').magazine, 12);
      expect(FirstPersonWeapons.of('rifle').magazine, 30);
      expect(FirstPersonWeapons.of('shotgun').loadsShells, isTrue);
      expect(FirstPersonWeapons.of('nothing'), FirstPersonWeapon.fists);
      expect(FirstPersonWeapon.fists.canAim, isFalse);
      expect(FirstPersonWeapon.pistol.canAim, isTrue);
    });
  });

  test('hiding bones shrinks them, and only while asked', () {
    final hide = HideBones3DModifier(['Head']);
    expect(hide.isActive, isTrue);
    hide.hidden.clear();
    expect(hide.isActive, isFalse);
  });

  test('a player hidden from the world loses its hands', () {
    expect(Model3DLayer.values, contains(Model3DLayer.viewmodel));
    expect(ModelComponent(layer: Model3DLayer.viewmodel, castShadows: false).layer, Model3DLayer.viewmodel);
  });
}
