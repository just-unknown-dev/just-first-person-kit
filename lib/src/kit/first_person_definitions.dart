import 'package:flutter/material.dart' show IconData, Icons;
import 'package:flutter/painting.dart';
import 'package:just_game_engine/just_game_engine.dart';

import '../camera/camera.dart';
import '../character/character.dart';
import '../combat/combat.dart';
import '../interaction/interaction.dart';
import '../viewmodel/viewmodel.dart';

/// One saved field and how the inspector shows it.
typedef _Field = (FieldDefinition, FieldHint);

/// How the kit's components are saved, loaded and shown: all 3-D, in the
/// group "First Person".
abstract final class FirstPersonDefinitions {
  static const String _group = 'First Person';
  static const Color _accent = Color(0xFFF5746F);

  /// Every one.
  static List<ComponentDefinition> get all => [
    controller,
    camera,
    viewmodel,
    body,
    combat,
    interactor,
    interactable,
    door,
    grabbable,
    pickup,
    grenade,
    ladder,
    surface,
    health,
    hitReaction,
  ];

  static ComponentDefinition<T> _def<T extends Component>({
    required String type,
    required String id,
    required T Function() create,
    required String name,
    required String description,
    required IconData icon,
    required List<_Field> Function(_Fields<T> b) fields,
  }) {
    final list = fields(_Fields<T>());
    return ComponentDefinition<T>(
      type: type,
      id: id,
      create: create,
      hints: ComponentHints(
        dimensions: Dimensions.threeD,
        name: name,
        group: _group,
        description: description,
        icon: icon,
        accentColor: _accent,
        fields: {for (final f in list) f.$1.name: f.$2},
      ),
      fields: [for (final f in list) f.$1],
    );
  }

  /// [FirstPersonControllerComponent].
  static ComponentDefinition<FirstPersonControllerComponent> get controller =>
      _def<FirstPersonControllerComponent>(
        type: 'FirstPersonControllerComponent',
        id: 'first_person_controller_3d_4f2b91c7',
        create: FirstPersonControllerComponent.new,
        name: 'First Person Controller',
        description:
            'Moves a character from its input, relative to where the camera looks: walk, sprint on stamina, crouch, slide, jump (coyote time, buffered), climb onto ledges, vault, climb ladders, lean.',
        icon: Icons.accessibility_new,
        fields: (b) => [
          b.number('walkSpeed', 'Walk', (c) => c.walkSpeed, (c, v) => c.walkSpeed = v, suffix: 'm/s'),
          b.number('sprintSpeed', 'Sprint', (c) => c.sprintSpeed, (c, v) => c.sprintSpeed = v, suffix: 'm/s'),
          b.number('crouchSpeed', 'Crouch', (c) => c.crouchSpeed, (c, v) => c.crouchSpeed = v, suffix: 'm/s'),
          b.number('backwardScale', 'Backwards', (c) => c.backwardScale, (c, v) => c.backwardScale = v,
              description: 'Walking backwards is this much of walking forwards.'),
          b.number('crouchHeight', 'Crouch height', (c) => c.crouchHeight, (c, v) => c.crouchHeight = v, suffix: 'm'),
          b.number('acceleration', 'Accel.', (c) => c.acceleration, (c, v) => c.acceleration = v,
              suffix: 'm/s²', step: 1, digits: 0),
          b.number('deceleration', 'Decel.', (c) => c.deceleration, (c, v) => c.deceleration = v,
              suffix: 'm/s²', step: 1, digits: 0),
          b.number('airAcceleration', 'Air accel.', (c) => c.airAcceleration, (c, v) => c.airAcceleration = v,
              suffix: 'm/s²', step: 1, digits: 0),
          b.number('jumpSpeed', 'Jump', (c) => c.jumpSpeed, (c, v) => c.jumpSpeed = v, suffix: 'm/s'),
          b.number('coyoteTime', 'Coyote', (c) => c.coyoteTime, (c, v) => c.coyoteTime = v, suffix: 's', step: 0.01),
          b.number('jumpBuffer', 'Buffer', (c) => c.jumpBuffer, (c, v) => c.jumpBuffer = v, suffix: 's', step: 0.01),
          b.number('slideSpeed', 'Slide', (c) => c.slideSpeed, (c, v) => c.slideSpeed = v, suffix: 'm/s'),
          b.number('slideMinSpeed', 'Slide from', (c) => c.slideMinSpeed, (c, v) => c.slideMinSpeed = v,
              suffix: 'm/s', description: 'Crouching this fast slides.'),
          b.number('slideFriction', 'Slide friction', (c) => c.slideFriction, (c, v) => c.slideFriction = v,
              suffix: 'm/s²'),
          b.number('slideCooldown', 'Slide again', (c) => c.slideCooldown, (c, v) => c.slideCooldown = v, suffix: 's'),
          b.number('mantleHeight', 'Climb up to', (c) => c.mantleHeight, (c, v) => c.mantleHeight = v, suffix: 'm',
              description: 'The highest ledge above its feet it climbs onto (jump against it).'),
          b.number('vaultHeight', 'Vault up to', (c) => c.vaultHeight, (c, v) => c.vaultHeight = v, suffix: 'm',
              description: 'A wall this low with room beyond is vaulted over.'),
          b.number('mantleReach', 'Ledge reach', (c) => c.mantleReach, (c, v) => c.mantleReach = v, suffix: 'm'),
          b.number('ladderSpeed', 'Ladder', (c) => c.ladderSpeed, (c, v) => c.ladderSpeed = v, suffix: 'm/s'),
          b.number('leanDistance', 'Lean', (c) => c.leanDistance, (c, v) => c.leanDistance = v, suffix: 'm'),
          b.number('staminaDrain', 'Stamina use', (c) => c.staminaDrain, (c, v) => c.staminaDrain = v, suffix: '/s'),
          b.number('staminaRegen', 'Stamina back', (c) => c.staminaRegen, (c, v) => c.staminaRegen = v, suffix: '/s'),
          b.number('staminaDelay', 'Stamina wait', (c) => c.staminaDelay, (c, v) => c.staminaDelay = v, suffix: 's'),
          b.number('jumpStamina', 'Jump stamina', (c) => c.jumpStamina, (c, v) => c.jumpStamina = v),
          b.number('stepLength', 'Stride', (c) => c.stepLength, (c, v) => c.stepLength = v, suffix: 'm',
              description: 'A stride at walking speed: the head bob and the footsteps keep to it.'),
          b.flag('crouchToggle', 'Toggle crouch', (c) => c.crouchToggle, (c, v) => c.crouchToggle = v),
          b.number('fallLimit', 'Fall limit', (c) => c.fallLimit, (c, v) => c.fallLimit = v, suffix: 'm',
              step: 1, digits: 0, description: 'How far below its spawn point it may fall before it is put back.'),
          b.action('moveAction', 'Move', (c) => c.moveAction, (c, v) => c.moveAction = v),
          b.action('jumpAction', 'Jump', (c) => c.jumpAction, (c, v) => c.jumpAction = v),
          b.action('sprintAction', 'Sprint', (c) => c.sprintAction, (c, v) => c.sprintAction = v),
          b.action('crouchAction', 'Crouch', (c) => c.crouchAction, (c, v) => c.crouchAction = v),
          b.action('leanLeftAction', 'Lean left', (c) => c.leanLeftAction, (c, v) => c.leanLeftAction = v),
          b.action('leanRightAction', 'Lean right', (c) => c.leanRightAction, (c, v) => c.leanRightAction = v),
        ],
      );

  /// [FirstPersonCameraComponent].
  static ComponentDefinition<FirstPersonCameraComponent> get camera => _def<FirstPersonCameraComponent>(
    type: 'FirstPersonCameraComponent',
    id: 'first_person_camera_3d_a83e5d10',
    create: FirstPersonCameraComponent.new,
    name: 'First Person Camera',
    description:
        "Turns a first-person camera (with First Person, the engine's eyes rig) from the look actions, and moves it with the player: eye height, head bob, landing dip, strafe tilt, lean, a wider view at a sprint.",
    icon: Icons.videocam_outlined,
    fields: (b) => [
      b.text('player', 'Player', (c) => c.player, (c, v) => c.player = v,
          description: 'The name of the player entity whose controller moves the eyes.'),
      b.number('sensitivity', 'Sensitivity', (c) => c.sensitivity, (c, v) => c.sensitivity = v),
      b.number('aimSensitivity', 'Aimed', (c) => c.aimSensitivity, (c, v) => c.aimSensitivity = v,
          description: 'The turn while aiming down sights, as a share.'),
      b.flag('invertY', 'Invert Y', (c) => c.invertY, (c, v) => c.invertY = v),
      b.number('smoothing', 'Smoothing', (c) => c.smoothing, (c, v) => c.smoothing = v, suffix: 's', step: 0.01),
      b.number('standingEye', 'Eyes', (c) => c.standingEye, (c, v) => c.standingEye = v, suffix: 'm'),
      b.number('crouchEye', 'Eyes crouched', (c) => c.crouchEye, (c, v) => c.crouchEye = v, suffix: 'm'),
      b.number('eyeSmoothing', 'Eye smoothing', (c) => c.eyeSmoothing, (c, v) => c.eyeSmoothing = v,
          suffix: 's', step: 0.01),
      b.number('headBob', 'Head bob', (c) => c.headBob, (c, v) => c.headBob = v,
          description: '0 turns it off; 1 is as made.'),
      b.number('bobHeight', 'Bob height', (c) => c.bobHeight, (c, v) => c.bobHeight = v, suffix: 'm', step: 0.005, digits: 3),
      b.number('bobSway', 'Bob sway', (c) => c.bobSway, (c, v) => c.bobSway = v, suffix: 'm', step: 0.005, digits: 3),
      b.number('strafeTilt', 'Strafe tilt', (c) => c.strafeTilt, (c, v) => c.strafeTilt = v, suffix: 'rad', step: 0.005, digits: 3),
      b.number('leanRoll', 'Lean roll', (c) => c.leanRoll, (c, v) => c.leanRoll = v, suffix: 'rad'),
      b.number('landingDip', 'Landing dip', (c) => c.landingDip, (c, v) => c.landingDip = v, suffix: 'm', step: 0.01),
      b.number('sprintFov', 'Sprint FOV', (c) => c.sprintFov, (c, v) => c.sprintFov = v, suffix: 'rad', step: 0.01),
      b.number('slideFov', 'Slide FOV', (c) => c.slideFov, (c, v) => c.slideFov = v, suffix: 'rad', step: 0.01),
    ],
  );

  /// [FirstPersonViewmodelComponent].
  static ComponentDefinition<FirstPersonViewmodelComponent> get viewmodel => _def<FirstPersonViewmodelComponent>(
    type: 'FirstPersonViewmodelComponent',
    id: 'first_person_viewmodel_3d_6d0c2e84',
    create: FirstPersonViewmodelComponent.new,
    name: 'First Person Hands',
    description:
        'First-person hands held at the camera through their own lens: sway, inertia, bob, tucked near walls; their clips follow what the player does. Give the model the Viewmodel layer.',
    icon: Icons.back_hand_outlined,
    fields: (b) => [
      b.text('player', 'Player', (c) => c.player, (c, v) => c.player = v),
      b.number('fieldOfView', 'Lens', (c) => c.fieldOfView, (c, v) => c.fieldOfView = v, suffix: 'rad', step: 0.01),
      b.number('aimFieldOfView', 'Lens aimed', (c) => c.aimFieldOfView, (c, v) => c.aimFieldOfView = v,
          suffix: 'rad', step: 0.01),
      b.number('sway', 'Sway', (c) => c.sway, (c, v) => c.sway = v),
      b.number('inertia', 'Inertia', (c) => c.inertia, (c, v) => c.inertia = v),
      b.number('bob', 'Bob', (c) => c.bob, (c, v) => c.bob = v),
      b.number('tuck', 'Tuck', (c) => c.tuck, (c, v) => c.tuck = v,
          description: 'How much the hands draw in near a wall.'),
      b.number('cameraMotion', 'Camera motion', (c) => c.cameraMotion, (c, v) => c.cameraMotion = v,
          description: "How much the view turns with the hands' clips (a reload, a shove): 0 not at all."),
      b.number('fidgetAfter', 'Fidgets after', (c) => c.fidgetAfter, (c, v) => c.fidgetAfter = v,
          suffix: 's', step: 1, digits: 0, description: 'Seconds at rest; 0 for never.'),
      b.text('carryClip', 'Carry clip', (c) => c.carryClip, (c, v) => c.carryClip = v),
      b.text('carryStartClip', 'Pick-up clip', (c) => c.carryStartClip, (c, v) => c.carryStartClip = v),
      b.text('throwClip', 'Throw clip', (c) => c.throwClip, (c, v) => c.throwClip = v),
      b.text('useClip', 'Use clip', (c) => c.useClip, (c, v) => c.useClip = v),
      b.text('mantleClip', 'Climb clip', (c) => c.mantleClip, (c, v) => c.mantleClip = v),
      b.text('ladderClip', 'Ladder clip', (c) => c.ladderClip, (c, v) => c.ladderClip = v),
    ],
  );

  /// [FirstPersonBodyComponent].
  static ComponentDefinition<FirstPersonBodyComponent> get body => _def<FirstPersonBodyComponent>(
    type: 'FirstPersonBodyComponent',
    id: 'first_person_body_3d_19b7f3a2',
    create: FirstPersonBodyComponent.new,
    name: 'First Person Body',
    description:
        "The player's own body seen looking down: its head and arms hidden, walking and running with the player.",
    icon: Icons.person_outline,
    fields: (b) => [
      b.text('player', 'Player', (c) => c.player, (c, v) => c.player = v),
      b.strings('hidden', 'Hidden bones', (c) => c.hidden, (c, v) => c.hidden = v),
      b.text('idleClip', 'Idle', (c) => c.idleClip, (c, v) => c.idleClip = v),
      b.text('walkClip', 'Walk', (c) => c.walkClip, (c, v) => c.walkClip = v),
      b.text('runClip', 'Run', (c) => c.runClip, (c, v) => c.runClip = v),
      b.text('fallClip', 'Fall', (c) => c.fallClip, (c, v) => c.fallClip = v),
      b.number('walkSpeed', 'Walk made at', (c) => c.walkSpeed, (c, v) => c.walkSpeed = v, suffix: 'm/s'),
      b.number('runSpeed', 'Run made at', (c) => c.runSpeed, (c, v) => c.runSpeed = v, suffix: 'm/s'),
      b.number('lookDownShift', 'Back looking down', (c) => c.lookDownShift, (c, v) => c.lookDownShift = v,
          suffix: 'm', step: 0.02, description: 'How far the body slides back as the player looks straight down.'),
    ],
  );

  /// [FirstPersonCombatComponent].
  static ComponentDefinition<FirstPersonCombatComponent> get combat => _def<FirstPersonCombatComponent>(
    type: 'FirstPersonCombatComponent',
    id: 'first_person_combat_3d_c44a8b6e',
    create: FirstPersonCombatComponent.new,
    name: 'First Person Arsenal',
    description:
        'What the player holds — fists, guns, grenades, syringes — and the rounds it carries: fire, aim, reload, strike, throw, heal, switch.',
    icon: Icons.sports_mma,
    fields: (b) => [
      b.strings('items', 'Items', (c) => c.items, (c, v) => c.items = v,
          description: "The weapons' ids, in slot order (fists, pistol, rifle, shotgun…)."),
      b.integer('reserve', 'Spare rounds', (c) => c.reserve, (c, v) => c.reserve = v),
      b.integer('grenades', 'Grenades', (c) => c.grenades, (c, v) => c.grenades = v),
      b.integer('syringes', 'Syringes', (c) => c.syringes, (c, v) => c.syringes = v),
      b.number('healAmount', 'Syringe heals', (c) => c.healAmount, (c, v) => c.healAmount = v, step: 5, digits: 0),
      b.text('grenadeModel', 'Grenade model', (c) => c.grenadeModel, (c, v) => c.grenadeModel = v,
          description: 'What a thrown grenade looks like (a .glb).'),
      b.number('grenadeSpeed', 'Thrown at', (c) => c.grenadeSpeed, (c, v) => c.grenadeSpeed = v, suffix: 'm/s'),
      b.number('grenadeFuse', 'Goes off after', (c) => c.grenadeFuse, (c, v) => c.grenadeFuse = v, suffix: 's'),
      b.number('grenadeDamage', 'Grenade harm', (c) => c.grenadeDamage, (c, v) => c.grenadeDamage = v, step: 5, digits: 0),
      b.number('grenadeRadius', 'Grenade reach', (c) => c.grenadeRadius, (c, v) => c.grenadeRadius = v, suffix: 'm'),
      b.action('fireAction', 'Fire', (c) => c.fireAction, (c, v) => c.fireAction = v),
      b.action('aimAction', 'Aim', (c) => c.aimAction, (c, v) => c.aimAction = v),
      b.action('reloadAction', 'Reload', (c) => c.reloadAction, (c, v) => c.reloadAction = v),
      b.action('nextAction', 'Next item', (c) => c.nextAction, (c, v) => c.nextAction = v),
      b.strings('slotActions', 'Slot actions', (c) => c.slotActions, (c, v) => c.slotActions = v),
      b.action('strikeAction', 'Strike', (c) => c.strikeAction, (c, v) => c.strikeAction = v),
      b.action('grenadeAction', 'Grenade', (c) => c.grenadeAction, (c, v) => c.grenadeAction = v),
      b.action('healAction', 'Heal', (c) => c.healAction, (c, v) => c.healAction = v),
      b.action('modeAction', 'Fire mode', (c) => c.modeAction, (c, v) => c.modeAction = v),
      b.action('attachAction', 'Suppressor', (c) => c.attachAction, (c, v) => c.attachAction = v),
      b.action('steadyAction', 'Bipod', (c) => c.steadyAction, (c, v) => c.steadyAction = v),
      b.action('checkAction', 'Check rounds', (c) => c.checkAction, (c, v) => c.checkAction = v),
      b.action('inspectAction', 'Inspect', (c) => c.inspectAction, (c, v) => c.inspectAction = v),
      b.flag('aimToggle', 'Toggle aim', (c) => c.aimToggle, (c, v) => c.aimToggle = v),
    ],
  );

  /// [FirstPersonInteractorComponent].
  static ComponentDefinition<FirstPersonInteractorComponent> get interactor =>
      _def<FirstPersonInteractorComponent>(
        type: 'FirstPersonInteractorComponent',
        id: 'first_person_interactor_3d_7e19d0b3',
        create: FirstPersonInteractorComponent.new,
        name: 'First Person Reach',
        description: 'What the player looks at and uses: doors, pickups, things to carry and throw, switches.',
        icon: Icons.touch_app_outlined,
        fields: (b) => [
          b.number('reach', 'Reach', (c) => c.reach, (c, v) => c.reach = v, suffix: 'm'),
          b.number('holdDistance', 'Carry at', (c) => c.holdDistance, (c, v) => c.holdDistance = v, suffix: 'm'),
          b.number('maxHoldMass', 'Lifts up to', (c) => c.maxHoldMass, (c, v) => c.maxHoldMass = v, suffix: 'kg', step: 1, digits: 0),
          b.number('throwSpeed', 'Throw', (c) => c.throwSpeed, (c, v) => c.throwSpeed = v, suffix: 'm/s'),
          b.number('touchTime', 'Touches after', (c) => c.touchTime, (c, v) => c.touchTime = v,
              suffix: 's', step: 0.02, description: 'Seconds from the press until the hand is there and the thing gives.'),
          b.action('interactAction', 'Use', (c) => c.interactAction, (c, v) => c.interactAction = v),
          b.action('throwAction', 'Throw', (c) => c.throwAction, (c, v) => c.throwAction = v),
        ],
      );

  /// [Interactable3DComponent].
  static ComponentDefinition<Interactable3DComponent> get interactable => _def<Interactable3DComponent>(
    type: 'Interactable3DComponent',
    id: 'interactable_3d_2c8f6a51',
    create: Interactable3DComponent.new,
    name: 'Interactable',
    description: 'Something a player uses (a switch, a terminal): looked at, its prompt shows; used, the game is told.',
    icon: Icons.radio_button_checked,
    fields: (b) => [
      b.text('prompt', 'Prompt', (c) => c.prompt, (c, v) => c.prompt = v),
      b.flag('enabled', 'Enabled', (c) => c.enabled, (c, v) => c.enabled = v),
      b.flag('once', 'Once', (c) => c.once, (c, v) => c.once = v),
    ],
  );

  /// [Door3DComponent].
  static ComponentDefinition<Door3DComponent> get door => _def<Door3DComponent>(
    type: 'Door3DComponent',
    id: 'door_3d_95e3c7a0',
    create: Door3DComponent.new,
    name: 'Door',
    description: 'A door turning about its origin (the hinge): used, it opens away from the player. Give it a kinematic body.',
    icon: Icons.door_front_door_outlined,
    fields: (b) => [
      b.number('openAngle', 'Opens', (c) => c.openAngle, (c, v) => c.openAngle = v, suffix: 'rad'),
      b.number('speed', 'Speed', (c) => c.speed, (c, v) => c.speed = v, suffix: 'rad/s'),
      b.flag('locked', 'Locked', (c) => c.locked, (c, v) => c.locked = v),
      b.number('closeAfter', 'Closes after', (c) => c.closeAfter, (c, v) => c.closeAfter = v, suffix: 's',
          description: '0 stays open.'),
    ],
  );

  /// [Grabbable3DComponent].
  static ComponentDefinition<Grabbable3DComponent> get grabbable => _def<Grabbable3DComponent>(
    type: 'Grabbable3DComponent',
    id: 'grabbable_3d_0b4d29e6',
    create: Grabbable3DComponent.new,
    name: 'Grabbable',
    description: 'A dynamic body a player picks up, carries and throws.',
    icon: Icons.pan_tool_outlined,
    fields: (b) => [b.text('prompt', 'Prompt', (c) => c.prompt, (c, v) => c.prompt = v)],
  );

  /// [ItemPickup3DComponent].
  static ComponentDefinition<ItemPickup3DComponent> get pickup => _def<ItemPickup3DComponent>(
    type: 'ItemPickup3DComponent',
    id: 'item_pickup_3d_e61a7c38',
    create: ItemPickup3DComponent.new,
    name: 'Item Pickup',
    description: 'A weapon, ammunition, grenades or syringes lying in the world: used, the player takes them.',
    icon: Icons.inventory_2_outlined,
    fields: (b) => [
      b.text('item', 'Item', (c) => c.item, (c, v) => c.item = v, description: "A weapon's id, or empty for ammunition."),
      b.integer('ammo', 'Rounds', (c) => c.ammo, (c, v) => c.ammo = v),
      b.integer('grenades', 'Grenades', (c) => c.grenades, (c, v) => c.grenades = v),
      b.integer('syringes', 'Syringes', (c) => c.syringes, (c, v) => c.syringes = v),
      b.number('jamChance', 'Jams', (c) => c.jamChance, (c, v) => c.jamChance = v, step: 0.01,
          description: 'How likely the gun is to jam at a shot, 0–1: a worn one.'),
      b.text('prompt', 'Prompt', (c) => c.prompt, (c, v) => c.prompt = v),
    ],
  );

  /// [Grenade3DComponent].
  static ComponentDefinition<Grenade3DComponent> get grenade => _def<Grenade3DComponent>(
    type: 'Grenade3DComponent',
    id: 'grenade_3d_71f5a0d9',
    create: Grenade3DComponent.new,
    name: 'Explosive',
    description: 'Goes off after its fuse, or (with Health) when shot to nothing: hurts and throws what is near.',
    icon: Icons.brightness_7_outlined,
    fields: (b) => [
      b.number('fuse', 'Fuse', (c) => c.fuse, (c, v) => c.fuse = v, suffix: 's',
          description: '0 never goes off by itself.'),
      b.number('damage', 'Harm', (c) => c.damage, (c, v) => c.damage = v, step: 5, digits: 0),
      b.number('radius', 'Reach', (c) => c.radius, (c, v) => c.radius = v, suffix: 'm'),
      b.number('impulse', 'Throws bodies', (c) => c.impulse, (c, v) => c.impulse = v, suffix: 'N·s', step: 5, digits: 0),
    ],
  );

  /// [Ladder3DComponent].
  static ComponentDefinition<Ladder3DComponent> get ladder => _def<Ladder3DComponent>(
    type: 'Ladder3DComponent',
    id: 'ladder_3d_58f02b9d',
    create: Ladder3DComponent.new,
    name: 'Ladder',
    description: 'A ladder: give it a sensor collider where it is climbed. Forward climbs, back descends, jump lets go.',
    icon: Icons.stairs_outlined,
    fields: (b) => [
      b.number('facing', 'Facing', (c) => c.facing, (c, v) => c.facing = v, suffix: 'rad', min: null,
          description: 'Which way a climber faces it, about the up axis (0: +Z).'),
      b.number('speedScale', 'Speed', (c) => c.speedScale, (c, v) => c.speedScale = v),
    ],
  );

  /// [Surface3DComponent].
  static ComponentDefinition<Surface3DComponent> get surface => _def<Surface3DComponent>(
    type: 'Surface3DComponent',
    id: 'surface_3d_3a9d61f4',
    create: Surface3DComponent.new,
    name: 'Surface',
    description: 'What a floor is made of, for footsteps and landings: metal, wood, grass, concrete…',
    icon: Icons.texture,
    fields: (b) => [b.text('surface', 'Surface', (c) => c.surface, (c, v) => c.surface = v)],
  );

  /// [Health3DComponent].
  static ComponentDefinition<Health3DComponent> get health => _def<Health3DComponent>(
    type: 'Health3DComponent',
    id: 'health_3d_8b16e2d5',
    create: Health3DComponent.new,
    name: 'Health',
    description: 'Health, hurt by blows, shots and falls; a player is put back healed after dying.',
    icon: Icons.favorite_outline,
    fields: (b) => [
      b.number('max', 'Health', (c) => c.max, (c, v) => c
        ..max = v
        ..current = v, step: 5, digits: 0),
      b.number('regenRate', 'Heals', (c) => c.regenRate, (c, v) => c.regenRate = v, suffix: '/s', step: 1, digits: 0),
      b.number('regenDelay', 'Heals after', (c) => c.regenDelay, (c, v) => c.regenDelay = v, suffix: 's'),
      b.number('respawnTime', 'Respawn', (c) => c.respawnTime, (c, v) => c.respawnTime = v, suffix: 's'),
    ],
  );

  /// [HitReaction3DComponent].
  static ComponentDefinition<HitReaction3DComponent> get hitReaction => _def<HitReaction3DComponent>(
    type: 'HitReaction3DComponent',
    id: 'hit_reaction_3d_d702c8b1',
    create: HitReaction3DComponent.new,
    name: 'Hit Reaction',
    description: 'Flinches when hit, goes down (limp, with a ragdoll) at no health, and gets up again.',
    icon: Icons.sports_kabaddi,
    fields: (b) => [
      b.text('idleClip', 'Idle', (c) => c.idleClip, (c, v) => c.idleClip = v),
      b.text('hitClip', 'Hit', (c) => c.hitClip, (c, v) => c.hitClip = v),
      b.text('downClip', 'Down', (c) => c.downClip, (c, v) => c.downClip = v),
      b.number('recoverTime', 'Gets up after', (c) => c.recoverTime, (c, v) => c.recoverTime = v, suffix: 's'),
    ],
  );
}

/// The fields of a `T`, each with how the inspector shows it.
final class _Fields<T extends Component> {
  _Field number(
    String name,
    String label,
    double Function(T c) read,
    void Function(T c, double v) write, {
    String suffix = '',
    double step = 0.1,
    int digits = 2,
    double? min = 0,
    String? description,
  }) => (
    FieldDefinition(
      name: name,
      kind: FieldTypes.decimal,
      read: (c) => read(c as T),
      write: (c, v) => write(c as T, (v as num).toDouble()),
      min: min,
    ),
    FieldHint(
      label: label,
      description: description,
      scrub: ScrubHint(step: step, fractionDigits: digits, suffix: suffix),
    ),
  );

  _Field integer(
    String name,
    String label,
    int Function(T c) read,
    void Function(T c, int v) write, {
    String? description,
  }) => (
    FieldDefinition(
      name: name,
      kind: FieldTypes.integer,
      read: (c) => read(c as T),
      write: (c, v) => write(c as T, (v as num).toInt()),
      min: 0,
    ),
    FieldHint(label: label, description: description),
  );

  _Field flag(
    String name,
    String label,
    bool Function(T c) read,
    void Function(T c, bool v) write, {
    String? description,
  }) => (
    FieldDefinition(
      name: name,
      kind: FieldTypes.boolean,
      read: (c) => read(c as T),
      write: (c, v) => write(c as T, v as bool),
    ),
    FieldHint(label: label, description: description),
  );

  _Field text(
    String name,
    String label,
    String Function(T c) read,
    void Function(T c, String v) write, {
    String? description,
  }) => (
    FieldDefinition(
      name: name,
      kind: FieldTypes.text,
      read: (c) => read(c as T),
      write: (c, v) => write(c as T, v as String? ?? ''),
    ),
    FieldHint(label: label, description: description),
  );

  /// An input action's name: the editor offers the project's actions.
  _Field action(String name, String label, String Function(T c) read, void Function(T c, String v) write) => (
    FieldDefinition(
      name: name,
      kind: InputDefinitions.actionType,
      read: (c) => read(c as T),
      write: (c, v) => write(c as T, v as String),
    ),
    FieldHint(label: label),
  );

  _Field strings(
    String name,
    String label,
    List<String> Function(T c) read,
    void Function(T c, List<String> v) write, {
    String? description,
  }) => (
    FieldDefinition(
      name: name,
      kind: FieldTypes.list,
      read: (c) => List<Object?>.of(read(c as T)),
      write: (c, v) => write(c as T, [
        for (final s in (v as List?) ?? const [])
          if (s is String) s,
      ]),
    ),
    FieldHint(label: label, description: description),
  );
}
