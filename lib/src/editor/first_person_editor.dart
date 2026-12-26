import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:just_editor_core/just_editor_core.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine/just_game_engine_3d.dart';

import '../camera/camera.dart';
import '../character/character.dart';
import '../combat/combat.dart';
import '../interaction/interaction.dart';
import '../viewmodel/viewmodel.dart';

/// The models the kit's prefabs show; the first-person template's by
/// default.
final class FirstPersonModels {
  /// Models at these paths.
  const FirstPersonModels({
    this.crate = 'assets/models/crate.glb',
    this.door = 'assets/models/door.glb',
    this.ladder = 'assets/models/ladder.glb',
    this.button = 'assets/models/button.glb',
    this.pistol = 'assets/models/pistol.glb',
    this.rifle = 'assets/models/rifle.glb',
    this.shotgun = 'assets/models/shotgun.glb',
    this.grenade = 'assets/models/grenade.glb',
    this.syringe = 'assets/models/syringe.glb',
    this.barrel = 'assets/models/barrel.glb',
    this.ammo = 'assets/models/ammo.glb',
    this.dummy = 'assets/models/player.glb',
    this.target = 'assets/models/target.glb',
  });

  /// A 0.6 m crate about its origin.
  final String crate;

  /// A door 1 m wide and 2.1 m tall, its hinge at the origin, the door
  /// along +X, standing on the origin.
  final String door;

  /// A ladder 3 m tall standing on its origin, its rungs facing −Z.
  final String ladder;

  /// A switch on a plate about its origin.
  final String button;

  /// The guns, upright, their origin in the grip.
  final String pistol, rifle, shotgun;

  /// A hand grenade and a syringe, upright about their origin.
  final String grenade, syringe;

  /// A barrel 0.9 m tall, 0.6 m across, about its origin.
  final String barrel;

  /// A box of rounds about its origin.
  final String ammo;

  /// A sparring dummy: the engine's default character.
  final String dummy;

  /// A round target on a post, standing on its origin.
  final String target;
}

/// The kit's prefabs. Each places its entity on the surface under the
/// pointer, standing on it (up is −Y).
abstract final class FirstPersonPrefabs {
  static const String _category = 'First Person';
  static const Color _color = Color(0xFFF5746F);

  /// Every prefab, showing [models].
  static List<PrefabDefinition> all(FirstPersonModels models) => [
    _prefab('fp_crate', 'Crate', Icons.inventory_2_outlined, 'A wooden crate to pick up, carry and throw.', (at) => [
      TransformComponent(position: at.position + at.normal * 0.3),
      ModelComponent(model: models.crate),
      Collider3DComponent(size: Vector3(0.6, 0.6, 0.6)),
      RigidBody3DComponent(mass: 8),
      Grabbable3DComponent(),
      Surface3DComponent(surface: 'wood'),
    ]),
    _prefab('fp_door', 'Door', Icons.door_front_door_outlined, 'A door on a hinge, opened away from the player.', (at) => [
      TransformComponent(position: Vector3.copy(at.position)),
      ModelComponent(model: models.door),
      Collider3DComponent(size: Vector3(1, 2.1, 0.08), offset: Vector3(0.5, -1.05, 0)),
      RigidBody3DComponent(bodyType: Body3DType.kinematic),
      Door3DComponent(),
      Surface3DComponent(surface: 'wood'),
    ]),
    _prefab('fp_ladder', 'Ladder', Icons.stairs_outlined, 'A 3 m ladder, climbed facing +Z.', (at) => [
      TransformComponent(position: Vector3.copy(at.position)),
      ModelComponent(model: models.ladder),
      Collider3DComponent(size: Vector3(0.8, 3.2, 0.6), offset: Vector3(0, -1.6, -0.25)),
      RigidBody3DComponent(bodyType: Body3DType.static, isSensor: true),
      Ladder3DComponent(),
      Surface3DComponent(surface: 'metal'),
    ]),
    _prefab('fp_switch', 'Switch', Icons.radio_button_checked, 'Something to press: the game hears it.', (at) => [
      TransformComponent(position: at.position + at.normal * 0.05),
      ModelComponent(model: models.button),
      Collider3DComponent(size: Vector3(0.3, 0.3, 0.1)),
      Interactable3DComponent(prompt: 'Press'),
    ]),
    _prefab('fp_pistol', 'Pistol Pickup', Icons.gps_fixed, 'The sample pistol and 24 rounds, to take.', (at) => [
      TransformComponent(position: at.position + at.normal * 0.06),
      ModelComponent(model: models.pistol),
      Collider3DComponent(size: Vector3(0.12, 0.16, 0.26)),
      RigidBody3DComponent(bodyType: Body3DType.static),
      ItemPickup3DComponent(item: 'pistol', ammo: 24),
    ]),
    _prefab('fp_rifle', 'Rifle Pickup', Icons.gps_fixed, 'The sample rifle and 60 rounds, to take.', (at) => [
      TransformComponent(position: at.position + at.normal * 0.04)..setEuler(0, 0, math.pi / 2),
      ModelComponent(model: models.rifle),
      Collider3DComponent(size: Vector3(0.2, 0.34, 0.86)),
      RigidBody3DComponent(bodyType: Body3DType.static),
      ItemPickup3DComponent(item: 'rifle', ammo: 60),
    ]),
    _prefab('fp_shotgun', 'Shotgun Pickup', Icons.gps_fixed, 'The sample shotgun and 12 shells, to take.', (at) => [
      TransformComponent(position: at.position + at.normal * 0.05)..setEuler(0, 0, math.pi / 2),
      ModelComponent(model: models.shotgun),
      Collider3DComponent(size: Vector3(0.2, 0.24, 0.88)),
      RigidBody3DComponent(bodyType: Body3DType.static),
      ItemPickup3DComponent(item: 'shotgun', ammo: 12),
    ]),
    _prefab('fp_grenade', 'Grenades', Icons.brightness_high, 'Two hand grenades, to take.', (at) => [
      TransformComponent(position: at.position + at.normal * 0.045),
      ModelComponent(model: models.grenade),
      Collider3DComponent(size: Vector3(0.2, 0.2, 0.2)),
      RigidBody3DComponent(bodyType: Body3DType.static),
      ItemPickup3DComponent(item: '', grenades: 2),
    ]),
    _prefab('fp_syringe', 'Syringe', Icons.vaccines_outlined, 'A syringe that heals, to take.', (at) => [
      TransformComponent(position: at.position + at.normal * 0.02)..setEuler(math.pi / 2, 0, 0),
      ModelComponent(model: models.syringe),
      Collider3DComponent(size: Vector3(0.2, 0.2, 0.2)),
      RigidBody3DComponent(bodyType: Body3DType.static),
      ItemPickup3DComponent(item: '', syringes: 1),
    ]),
    _prefab('fp_barrel', 'Explosive Barrel', Icons.local_fire_department_outlined, 'Blows up when it is shot to pieces.', (at) => [
      TransformComponent(position: at.position + at.normal * 0.45),
      ModelComponent(model: models.barrel),
      Collider3DComponent(shape: Collider3DShape.cylinder, radius: 0.3, height: 0.9),
      RigidBody3DComponent(mass: 40),
      Health3DComponent(max: 50),
      Grenade3DComponent(fuse: 0),
      Surface3DComponent(surface: 'metal'),
    ]),
    _prefab('fp_ammo', 'Ammo', Icons.all_inbox, '24 rounds, to take.', (at) => [
      TransformComponent(position: at.position + at.normal * 0.1),
      ModelComponent(model: models.ammo),
      Collider3DComponent(size: Vector3(0.3, 0.2, 0.2)),
      RigidBody3DComponent(bodyType: Body3DType.static),
      ItemPickup3DComponent(item: '', ammo: 24),
    ]),
    _prefab('fp_target', 'Target', Icons.track_changes, 'A round target on a post that shots push round.', (at) => [
      TransformComponent(position: Vector3.copy(at.position)),
      ModelComponent(model: models.target),
      Collider3DComponent(shape: Collider3DShape.matchShape),
      RigidBody3DComponent(bodyType: Body3DType.static),
      Health3DComponent(max: 100),
    ]),
    _prefab('fp_dummy', 'Sparring Dummy', Icons.sports_kabaddi, 'A figure that flinches when hit, goes down and gets up.', (at) => [
      TransformComponent(position: Vector3.copy(at.position)),
      ModelComponent(model: models.dummy),
      AnimationPlayerComponent(clip: 'combat_idle'),
      Collider3DComponent(shape: Collider3DShape.capsule, radius: 0.3, height: 1.8, offset: Vector3(0, -0.9, 0)),
      RigidBody3DComponent(bodyType: Body3DType.kinematic),
      Health3DComponent(max: 90),
      HitReaction3DComponent(),
      Ragdoll3DComponent(),
    ]),
  ];

  static PrefabDefinition _prefab(
    String id,
    String name,
    IconData icon,
    String description,
    List<Component> Function(SurfacePoint at) buildAt,
  ) => PrefabDefinition(
    id: id,
    name: name,
    category: _category,
    icon: icon,
    color: _color,
    description: description,
    placement: PrefabPlacement.point,
    dimensions: Dimensions.threeD,
    namePrefix: name.replaceAll(' ', ''),
    buildAt: buildAt,
    build: (position, size) => buildAt(SurfacePoint(Vector3(position.dx, 0, position.dy), Vector3(0, -1, 0))),
  );
}

/// The first-person kit in the editor: a Level Designer kit for 3-D scenes
/// ("First Person" in its switch) whose pieces — crates, doors, ladders,
/// switches, guns and other pickups, barrels, targets, sparring dummies — are
/// placed on the surface under the pointer, and an icon for each of its
/// parts in the scene tree.
///
/// Design-time only; see `package:just_first_person_kit/editor.dart`.
class FirstPersonModule extends EditorModule {
  /// The module, its prefabs showing [models].
  FirstPersonModule({this.models = const FirstPersonModels()});

  /// The models the prefabs show.
  final FirstPersonModels models;

  @override
  String get id => 'just_first_person_kit';

  @override
  String get name => 'First Person';

  @override
  IconData? get icon => Icons.accessibility_new;

  @override
  Set<SceneMode> get designerModes => const {SceneMode.threeD};

  @override
  List<PrefabDefinition> get prefabs => FirstPersonPrefabs.all(models);

  @override
  List<EntityIcon> get entityIcons => [
    EntityIcon(
      id: 'first_person',
      order: 40,
      of: (e) {
        if (e.hasComponent<FirstPersonControllerComponent>()) return Icons.accessibility_new;
        if (e.hasComponent<FirstPersonCameraComponent>()) return Icons.videocam_outlined;
        if (e.hasComponent<FirstPersonViewmodelComponent>()) return Icons.back_hand_outlined;
        if (e.hasComponent<FirstPersonBodyComponent>()) return Icons.person_outline;
        if (e.hasComponent<Door3DComponent>()) return Icons.door_front_door_outlined;
        if (e.hasComponent<Ladder3DComponent>()) return Icons.stairs_outlined;
        if (e.hasComponent<Grenade3DComponent>()) return Icons.local_fire_department_outlined;
        if (e.hasComponent<ItemPickup3DComponent>()) return Icons.inventory_2_outlined;
        if (e.hasComponent<Grabbable3DComponent>()) return Icons.pan_tool_outlined;
        if (e.hasComponent<Interactable3DComponent>()) return Icons.radio_button_checked;
        if (e.hasComponent<HitReaction3DComponent>()) return Icons.sports_kabaddi;
        return null;
      },
    ),
  ];
}
