// The hands, without a GPU: which clip plays for what the player does, the
// left hand's own layer, parts held back on an empty magazine, what shows,
// and the view turned with a clip.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:just_first_person_kit/just_first_person_kit.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine/just_game_engine_3d.dart';

const _dt = 1 / 60;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late World world;
  late InputComponent input;
  late FirstPersonControllerComponent control;
  late FirstPersonCombatComponent combat;
  late FirstPersonInteractorComponent reach;
  late FirstPersonViewmodelComponent hands;
  late AnimationPlayerComponent anim;

  void run(int frames) {
    for (var i = 0; i < frames; i++) {
      world
        ..update(_dt)
        ..frame(_dt, 1);
      input.pressed.clear();
      // A second of clip, for a player with no model to ask.
      anim.duration = 1;
      if (anim.isPlaying) anim.time = (anim.time + anim.playingSpeed * _dt) % 1;
    }
  }

  setUp(() {
    final camera = OutputCamera();
    world = World()..initialize();
    addTearDown(world.dispose);
    world
      ..addSystem(FirstPersonCombatSystem(camera: camera, seed: 1))
      ..addSystem(FirstPersonViewmodelSystem(camera: camera));
    input = InputComponent();
    control = FirstPersonControllerComponent()..isGrounded = true;
    combat = FirstPersonCombatComponent(items: ['rifle', 'fists'])..readied.add('rifle');
    reach = FirstPersonInteractorComponent();
    world.createEntityWithComponents([
      TransformComponent(),
      control,
      combat,
      reach,
      Health3DComponent(),
      input,
    ], name: 'Player');
    hands = FirstPersonViewmodelComponent();
    anim = AnimationPlayerComponent(clip: 'fists_idle');
    world.createEntityWithComponents([
      TransformComponent(),
      ModelComponent(model: 'hands.glb', layer: Model3DLayer.viewmodel),
      anim,
      hands,
    ], name: 'Hands');
    run(1);
    expect(anim.playingClip, 'rifle_draw');
    run(80);
    expect(anim.playingClip, 'rifle_idle');
  });

  test('walking is in step with the feet; standing, it rests, and fidgets in time', () {
    control.planarVelocity.setValues(0, 0, 4);
    for (var i = 0; i < 90; i++) {
      control.stepPhase += 4 * _dt / 1.7;
      run(1);
    }
    expect(anim.playingClip, 'rifle_walk');
    // Two steps a loop, a foot landing at a quarter and three quarters.
    var off = anim.time - (control.stepPhase / 2 + 0.25) % 1;
    off -= off.roundToDouble();
    expect(off.abs(), lessThan(0.06));
    control.planarVelocity.setZero();
    run(10);
    expect(anim.playingClip, 'rifle_idle');
    hands.fidgetAfter = 1;
    run(65);
    expect(anim.playingClip, 'rifle_fidget');
    input.setDown('aim', true);
    run(20);
    expect(anim.playingClip, 'rifle_aim', reason: 'it gives way to aiming');
  });

  test('a door is pushed with the left hand, over the gun', () {
    reach
      ..useKind = FirstPersonUse.push
      ..uses += 1;
    run(1);
    expect(anim.playingClip, 'rifle_idle', reason: 'the right hand keeps the gun');
    final layer = anim.layers.single;
    expect(layer.player.playingClip, 'left_push');
    expect(layer.bones, contains('Shoulder.L'));
    expect(layer.presenceTarget, 1);
    expect(layer.player.playingSpeed, closeTo(FirstPersonWeapons.push.at / reach.touchTime, 1e-9), reason: 'it touches as the door gives');
    run(60);
    expect(anim.layers, isEmpty, reason: 'back on the gun');
  });

  test('sprinting, a gun carried across the body makes way for the left hand', () {
    void sprintAndHeal() {
      control
        ..planarVelocity.setValues(0, 0, 6.8)
        ..isSprinting = true;
      combat.syringes = 1;
      run(30);
      expect(anim.playingClip, combat.weapon.sprint);
      world.query([Health3DComponent]).first.getComponent<Health3DComponent>()!.current = 40;
      input.pressed.add('heal');
      run(2);
      expect(anim.layers.single.player.playingClip, 'left_heal');
    }

    sprintAndHeal();
    expect(anim.playingClip, 'rifle_sprint', reason: 'the rifle is run with in one hand: out of the way');
    run(170);

    combat
      ..items.add('shotgun')
      ..readied.add('shotgun')
      ..current = 2;
    run(5);
    expect(combat.weapon.id, 'shotgun');
    sprintAndHeal();
    expect(anim.playingClip, 'shotgun_walk');
    run(120);
    expect(anim.playingClip, 'shotgun_walk', reason: 'until the left hand is back');
    run(40);
    expect(anim.playingClip, 'shotgun_sprint');
  });

  test('its clip follows each act, and one broken off goes at once', () {
    combat.loaded['rifle'] = 0;
    run(1);
    expect(hands.item.back['Rifle_Bolt'], FirstPersonWeapon.rifle.lockBack, reason: 'locked back on an empty magazine');
    input.pressed.add('reload');
    run(2);
    expect(anim.playingClip, 'rifle_reload_empty');
    expect(hands.item.back, isEmpty, reason: 'its own clip moves it now');
    control.move = FirstPersonMove.mantling;
    run(2);
    expect(anim.playingClip, 'mantle');
    expect(hands.hide.hidden, contains('Rifle'), reason: 'both hands on the ledge');
    control.move = FirstPersonMove.free;
    run(60);
    expect(anim.playingClip, 'rifle_idle');
    expect(combat.rounds, 0);
    expect(hands.hide.hidden, isNot(contains('Rifle')));
    expect(hands.hide.hidden, containsAll(['Pistol', 'Shotgun', 'Rifle_Suppressor']));
  });

  test('the suppressor shows from the moment it is brought up', () {
    input.pressed.add('attach');
    run(2);
    expect(anim.playingClip, 'rifle_suppress_on');
    expect(hands.hide.hidden, isNot(contains('Rifle_Suppressor')));
    run(170);
    expect(combat.isSuppressed, isTrue);
    expect(hands.hide.hidden, isNot(contains('Rifle_Suppressor')));
  });

  test('parts held back and turned, and the view a clip turns', () {
    Quaternion about(double x, double y, double z, double angle) => Quaternion.axisAngle(Vector3(x, y, z), angle);
    final rest = about(1, 0, 0, -math.pi / 2);
    NodeData node(String name, {Vector3? at, Quaternion? turn}) => NodeData(
      name: name,
      local: Matrix4.identity(),
      children: const [],
      translation: at ?? Vector3.zero(),
      rotation: turn ?? Quaternion.identity(),
      scale: Vector3(1, 1, 1),
    );
    final model = ModelData(
      name: 'hands',
      nodes: [node('Slide', at: Vector3(0, 0.1, 0.05)), node('Legs'), node('View', turn: rest)],
      roots: const [0, 1, 2],
      meshes: const [],
      materials: const [],
      textures: const [],
      images: const [],
      lights: const [],
      bounds: Aabb3(),
    );
    final pose = Pose.rest(model);
    // The model faces +Z with +Y up, so its right is −X: looking up turns
    // about −X, right about −Y, and leaning right about +Z.
    final now = about(-1, 0, 0, 0.02)..multiply(rest);
    pose.rotations.setAll(8, [now.x, now.y, now.z, now.w]);
    final step = HeldItem3DModifier()
      ..bone = 'Slide'
      ..tip = (0, 0.1, 0)
      ..back['Slide'] = 0.03
      ..turned['Legs'] = -1.5
      ..back['Nothing'] = 1;
    final context = PoseModifier3DContext(model)..begin(pose, null, 1);
    step.apply(context);
    expect(pose.translations[1], closeTo(0.07, 1e-6));
    expect(pose.rotations[4], closeTo(math.sin(-0.75), 1e-6));
    // Held back 3 cm, its tip 10 cm along it.
    expect(step.tipKnown, isTrue);
    expect(step.tipAt.y, closeTo(0.17, 1e-6));
    expect(step.tipAt.z, closeTo(0.05, 1e-6));
    expect(step.viewPitch, closeTo(0.02, 1e-4));
    expect(step.viewYaw, closeTo(0, 1e-6));
    expect(step.viewRoll, closeTo(0, 1e-6));
  });
}
