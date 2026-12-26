import 'dart:math' as math;

import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine/just_game_engine_3d.dart';

import '../camera/first_person_camera_component.dart';
import '../camera/first_person_view.dart';
import '../character/first_person_controller_component.dart';
import '../character/first_person_controller_system.dart';
import '../character/first_person_events.dart' show FirstPersonLanded3DEvent;
import '../interaction/interaction_components.dart';
import 'first_person_act.dart';
import 'first_person_combat_component.dart';
import 'first_person_weapon.dart';
import 'grenade_3d_component.dart';
import 'health_3d_component.dart';

/// A first-person player fired [weapon] from [origin] along [direction];
/// [hit] is what the shot struck, or null, and [hits] what each of its
/// pellets did.
final class WeaponFired3DEvent extends GameEvent {
  /// A shot.
  WeaponFired3DEvent(
    this.player,
    this.weapon,
    this.origin,
    this.direction,
    this.hit, {
    List<Physics3DHit>? hits,
    this.suppressed = false,
  }) : hits = hits ?? [?hit];

  /// Who.
  final Entity player;

  /// With what.
  final FirstPersonWeapon weapon;

  /// From where (the eyes).
  final Vector3 origin;

  /// Which way.
  final Vector3 direction;

  /// What it struck first, or null.
  final Physics3DHit? hit;

  /// Everything its pellets struck (just [hit], for a single one).
  final List<Physics3DHit> hits;

  /// Whether it went through a suppressor: quieter, and hardly a flash.
  final bool suppressed;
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

/// A first-person player did something with its held item: reloaded it,
/// emptied it, switched to it…
final class WeaponHandled3DEvent extends GameEvent {
  /// [player] did [what] with [weapon].
  WeaponHandled3DEvent(this.player, this.weapon, this.what);

  /// Who.
  final Entity player;

  /// With what.
  final FirstPersonWeapon weapon;

  /// 'reload' (started), 'reloaded' (rounds in, each shell), 'dry' (an
  /// empty click), 'holster', 'draw', 'jam' (a shot jammed it), 'jammed'
  /// (a click on a jam), 'clear' (started), 'cleared', 'mode', 'check',
  /// 'checked', 'inspect', 'strike', 'attached', 'detached', 'steadied',
  /// 'unsteadied', 'grenade', 'heal'.
  final String what;
}

/// Something to be heard in what a first-person player's hands do, as they
/// do it: a magazine out, a slide home ([FirstPersonAct.cues]).
final class WeaponCue3DEvent extends GameEvent {
  /// [cue] with [weapon] in [player]'s hands.
  WeaponCue3DEvent(this.player, this.weapon, this.cue);

  /// Who.
  final Entity player;

  /// The weapon held.
  final FirstPersonWeapon weapon;

  /// What: 'draw', 'cloth', 'magOut', 'magIn', 'shellIn', 'slideBack',
  /// 'slideHome', 'boltBack', 'boltHome', 'selector', 'tap', 'screw',
  /// 'pin', 'throw', 'inject' — the kit's own; a game's weapons may say
  /// more.
  final String cue;
}

/// [player] threw [grenade].
final class GrenadeThrown3DEvent extends GameEvent {
  /// A throw.
  GrenadeThrown3DEvent(this.player, this.grenade);

  /// Who.
  final Entity player;

  /// The grenade in the air (a `Grenade3DComponent`).
  final Entity grenade;
}

/// Fists and guns, health and harm: each step, every
/// [FirstPersonCombatComponent] player goes on with what its hands do — a
/// [FirstPersonAct]: switching, reloading, clearing a jam, a blow, a
/// grenade… — aims (setting its camera's aim) and fires: a blow swept a
/// short way ahead, a shot (or its pellets) cast along the view with spread
/// and recoil. [damage] hurts what is hit, pushing bodies; grenades go off
/// ([explode]). Every [Health3DComponent] heals, dies (a player is put back
/// healed after its respawn time) and, with [HitReaction3DComponent],
/// flinches, goes down and gets up. A hard landing hurts ([safeFallSpeed]).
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
    _burn(deltaTime);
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
    final dead = health?.isDead ?? false;
    final carrying = interactor?.holding != null;
    final climbing = controller?.isBusy ?? false;
    final usedFire = interactor?.usedFire ?? false;
    interactor?.usedFire = false;
    c.sinceCheck += dt;
    if (!c.started) {
      c.started = true;
      _takeOut(player, c);
    }
    _fill(c);

    // Hands needed elsewhere let go of what they were at.
    if (dead || carrying || climbing) {
      if (c.act != null && !_switching(c.doing)) _stop(c);
      c.steadied = false;
    }
    _goOn(player, c, dt, sprinting: controller?.isSprinting ?? false);

    // Something under its bipod?
    final weapon = c.weapon;
    c.canSteady =
        weapon.bipodDown != null && !dead && !carrying && !climbing && _still(controller) && _restUnder(player);
    if (c.steadied && !c.canSteady && c.doing == FirstPersonDoing.nothing) {
      _begin(player, c, FirstPersonDoing.bipod, weapon.bipodUp);
    }

    final free = !dead && !carrying && !climbing;
    if (free && _open(c.doing)) _choose(player, c, input);
    // Firing stops the loading, once the shell in hand is in.
    if (free && weapon.loadsShells && c.state == FirstPersonCombatState.reloading && input.wasPressed(c.fireAction)) {
      c.stopLoading = true;
    }

    // Aiming down sights.
    if (c.aimToggle) {
      if (input.wasPressed(c.aimAction)) c.aimLatched = !c.aimLatched;
    } else {
      c.aimLatched = input.isDown(c.aimAction);
    }
    final held = c.weapon;
    final canAim =
        held.canAim &&
        free &&
        (c.doing == FirstPersonDoing.nothing || c.doing == FirstPersonDoing.draw || _idle(c.doing)) &&
        controller?.stance != FirstPersonStance.sliding;
    if (canAim && c.aimLatched && _idle(c.doing)) _stop(c);
    final aimWant = canAim && c.aimLatched ? 1.0 : 0.0;
    final aimStep = dt / math.max(held.aimTime, 0.01);
    c.aim += (aimWant - c.aim).clamp(-aimStep, aimStep);
    if (controller != null && c.aim > 0.5) controller.isSprinting = false;
    if (view != null) {
      view
        ..aim = c.aim
        ..aimFov = held.canAim ? held.aimFov : 1;
    }

    // A blow on its way lands.
    if (c.pendingHit >= 0) {
      c.pendingHit -= dt;
      if (c.pendingHit < 0) _strike(player, c, held, held.damage, held.range);
    }

    // Firing.
    c.cooldown = math.max(c.cooldown - dt, -dt);
    final pressed = input.wasPressed(c.fireAction);
    final trigger = pressed || (c.mode == FirstPersonFireMode.automatic && input.isDown(c.fireAction));
    if (!trigger || usedFire || !free || c.cooldown > 0) return;
    if (_idle(c.doing)) _stop(c);
    if (c.doing != FirstPersonDoing.nothing) return;
    switch (held.kind) {
      case FirstPersonWeaponKind.melee:
        c
          ..hand = 1 - c.hand
          ..shots += 1
          ..cooldown = held.interval
          ..pendingHit = held.hitDelay;
        view?.kick(visual: held.kick, yaw: (c.hand == 0 ? -1 : 1) * held.kick * 0.5);
        if (controller != null) controller.isSprinting = false;
      case FirstPersonWeaponKind.hitscan:
        _pull(player, c, held, controller, view, pressed: pressed);
    }
  }

  /// The trigger pulled on a gun that is ready.
  void _pull(
    Entity player,
    FirstPersonCombatComponent c,
    FirstPersonWeapon weapon,
    FirstPersonControllerComponent? controller,
    FirstPersonCameraComponent? view, {
    required bool pressed,
  }) {
    if (c.isJammed || c.rounds <= 0) {
      // Held down on nothing, it is silent; held as the last round goes, it
      // reloads.
      if (!pressed && (c.isJammed || c.reserve <= 0)) return;
      c.cooldown = 0.3;
      if (c.isJammed) {
        // It clicks until it is cleared (`reload`).
        if (pressed) world.events.fire(WeaponHandled3DEvent(player, weapon, 'jammed'));
        return;
      }
      c.dryFires += 1;
      world.events.fire(WeaponHandled3DEvent(player, weapon, 'dry'));
      _reload(player, c, weapon);
      return;
    }
    // What is owed from the last step is kept, so a fast gun keeps its rate
    // whatever the step.
    c
      ..cooldown += weapon.interval
      ..loaded[weapon.id] = c.rounds - 1
      ..shots += 1;
    if (controller != null) controller.isSprinting = false;
    _shoot(player, c, weapon, controller);
    final steady = _recoilOf(c, weapon);
    view?.kick(
      pitch: weapon.recoilPitch * (1 - 0.35 * c.aim) * steady,
      yaw: (_random.nextDouble() * 2 - 1) * weapon.recoilYaw * steady,
      visual: weapon.kick * (1 - 0.5 * c.aim) * steady,
    );
    final chance = weapon.jamChance + (c.wear[weapon.id] ?? 0);
    if (chance > 0 && weapon.clear.isNotEmpty && c.rounds > 0 && _random.nextDouble() < chance) {
      // Most are light; the rest take the harder way.
      c.jams[weapon.id] = _random.nextDouble() < 0.65 ? 0 : _random.nextInt(weapon.clear.length);
      world.events.fire(WeaponHandled3DEvent(player, weapon, 'jam'));
    }
  }

  /// How much of its recoil [weapon] has as it is held: less on its bipod,
  /// a little less with its suppressor on.
  static double _recoilOf(FirstPersonCombatComponent c, FirstPersonWeapon weapon) =>
      (c.steadied ? weapon.bipodRecoil : 1) * (c.isSuppressed ? 0.88 : 1);

  // ── What the hands do ────────────────────────────────────────────────────

  static bool _switching(FirstPersonDoing d) => d == FirstPersonDoing.holster || d == FirstPersonDoing.draw;

  /// Whether [d] gives way to anything: looking, not doing.
  static bool _idle(FirstPersonDoing d) => d == FirstPersonDoing.inspect || d == FirstPersonDoing.check;

  /// Whether something new may start during [d].
  static bool _open(FirstPersonDoing d) => d == FirstPersonDoing.nothing || _idle(d);

  static void _fill(FirstPersonCombatComponent c) {
    final w = c.weapon;
    if (w.magazine > 0) c.loaded.putIfAbsent(w.id, () => w.magazine);
  }

  /// What the buttons ask of hands that are free.
  void _choose(Entity player, FirstPersonCombatComponent c, InputComponent input) {
    final weapon = c.weapon;
    var pick = -1;
    for (var i = 0; i < c.slotActions.length && i < c.items.length; i++) {
      if (input.wasPressed(c.slotActions[i])) pick = i;
    }
    if (input.wasPressed(c.nextAction) && c.items.length > 1) pick = (c.current + 1) % c.items.length;
    if (pick >= 0 && pick != c.current) {
      switchTo(player, pick);
    } else if (input.wasPressed(c.reloadAction)) {
      if (c.isJammed) {
        _begin(player, c, FirstPersonDoing.clear, weapon.clear[c.jams[weapon.id]!.clamp(0, weapon.clear.length - 1)], 'clear');
      } else {
        _reload(player, c, weapon);
      }
    } else if (input.wasPressed(c.strikeAction)) {
      if (weapon.strikes.isEmpty) return;
      _begin(player, c, FirstPersonDoing.strike, weapon.strikes[c.strikes % weapon.strikes.length], 'strike');
      c.strikes += 1;
      player.getComponent<FirstPersonControllerComponent>()?.isSprinting = false;
    } else if (input.wasPressed(c.grenadeAction)) {
      if (c.grenades > 0) _begin(player, c, FirstPersonDoing.grenade, FirstPersonWeapons.throwGrenade, 'grenade');
    } else if (input.wasPressed(c.healAction)) {
      final health = player.getComponent<Health3DComponent>();
      if (c.syringes > 0 && health != null && health.current < health.max) {
        _begin(player, c, FirstPersonDoing.heal, FirstPersonWeapons.useSyringe, 'heal');
      }
    } else if (input.wasPressed(c.modeAction)) {
      if (weapon.modes.length > 1) _begin(player, c, FirstPersonDoing.mode, weapon.modeSwitch);
    } else if (input.wasPressed(c.attachAction)) {
      if (weapon.suppress == null) return;
      _begin(player, c, FirstPersonDoing.attach, c.isSuppressed ? weapon.unsuppress : weapon.suppress);
    } else if (input.wasPressed(c.steadyAction)) {
      if (!c.steadied && !c.canSteady) return;
      _begin(player, c, FirstPersonDoing.bipod, c.steadied ? weapon.bipodUp : weapon.bipodDown);
    } else if (input.wasPressed(c.checkAction)) {
      if (weapon.check != null && !_idle(c.doing)) _begin(player, c, FirstPersonDoing.check, weapon.check, 'check');
    } else if (input.wasPressed(c.inspectAction)) {
      if (weapon.inspect != null && !_idle(c.doing)) {
        _begin(player, c, FirstPersonDoing.inspect, weapon.inspect, 'inspect');
      }
    }
  }

  /// Puts what [player] holds away and takes out the item in [slot], unless
  /// its hands are busy.
  void switchTo(Entity player, int slot) {
    final c = player.getComponent<FirstPersonCombatComponent>();
    if (c == null || slot == c.current || slot < 0 || slot >= c.items.length || !_open(c.doing)) return;
    c
      ..next = slot
      ..pendingHit = -1;
    _begin(player, c, FirstPersonDoing.holster, c.weapon.holster, 'holster');
  }

  void _takeOut(Entity player, FirstPersonCombatComponent c) {
    final w = c.weapon;
    _fill(c);
    final first = c.readied.add(w.id) && w.ready != null;
    _begin(player, c, FirstPersonDoing.draw, first ? w.ready : w.draw, 'draw');
  }

  /// Starts [doing], shown by [act] — with none, it is done at once.
  void _begin(Entity player, FirstPersonCombatComponent c, FirstPersonDoing doing, FirstPersonAct? act, [String? what]) {
    c
      ..doing = doing
      ..act = act
      ..actTime = 0
      ..actDone = false
      ..cues = 0
      ..acts += 1;
    if (what != null) world.events.fire(WeaponHandled3DEvent(player, c.weapon, what));
    if (act == null) {
      _apply(player, c, doing);
      _finish(player, c, doing);
    }
  }

  static void _stop(FirstPersonCombatComponent c) => c
    ..doing = FirstPersonDoing.nothing
    ..act = null
    ..stopLoading = false;

  void _goOn(Entity player, FirstPersonCombatComponent c, double dt, {required bool sprinting}) {
    final act = c.act;
    if (act == null) return;
    // A run is no time to look a gun over.
    if (sprinting && _idle(c.doing)) return _stop(c);
    c.actTime += dt;
    while (c.cues < act.cues.length && c.actTime * act.speed >= act.cues[c.cues].$1) {
      world.events.fire(WeaponCue3DEvent(player, c.weapon, act.cues[c.cues].$2));
      c.cues += 1;
    }
    if (!c.actDone && c.actTime >= act.at) {
      c.actDone = true;
      _apply(player, c, c.doing);
    }
    if (identical(c.act, act) && c.actTime >= act.free) _finish(player, c, c.doing);
  }

  /// [doing] takes effect.
  void _apply(Entity player, FirstPersonCombatComponent c, FirstPersonDoing doing) {
    final weapon = c.weapon;
    void say(String what) => world.events.fire(WeaponHandled3DEvent(player, weapon, what));
    void load(int rounds) {
      final take = math.min(rounds, c.reserve);
      c
        ..loaded[weapon.id] = c.rounds + take
        ..reserve -= take;
      say('reloaded');
    }

    switch (doing) {
      case FirstPersonDoing.reload:
        load(weapon.loadsShells ? 1 : weapon.magazine - c.rounds);
      case FirstPersonDoing.loadShell:
        load(1);
      case FirstPersonDoing.check:
        c.sinceCheck = 0;
        say('checked');
      case FirstPersonDoing.mode:
        c.modes[weapon.id] = ((c.modes[weapon.id] ?? 0) + 1) % math.max(weapon.modes.length, 1);
        say('mode');
      case FirstPersonDoing.clear:
        // The round that stuck is thrown out.
        c
          ..jams.remove(weapon.id)
          ..loaded[weapon.id] = math.max(0, c.rounds - 1);
        say('cleared');
      case FirstPersonDoing.strike:
        if (c.act?.left ?? false) c.hand = 0;
        _strike(player, c, weapon, weapon.strikeDamage, weapon.strikeRange, radius: 0.22, impulse: 28);
      case FirstPersonDoing.attach:
        if (!c.suppressed.remove(weapon.id)) c.suppressed.add(weapon.id);
        say(c.isSuppressed ? 'attached' : 'detached');
      case FirstPersonDoing.bipod:
        c.steadied = !c.steadied;
        say(c.steadied ? 'steadied' : 'unsteadied');
      case FirstPersonDoing.grenade:
        c.grenades -= 1;
        _throwGrenade(player, c);
      case FirstPersonDoing.heal:
        c.syringes -= 1;
        final health = player.getComponent<Health3DComponent>();
        if (health != null) health.current = math.min(health.max, health.current + c.healAmount);
        say('healed');
      case FirstPersonDoing.nothing ||
          FirstPersonDoing.draw ||
          FirstPersonDoing.holster ||
          FirstPersonDoing.loadStart ||
          FirstPersonDoing.loadEnd ||
          FirstPersonDoing.inspect:
        break;
    }
  }

  /// The hands are free of [doing]: what comes next.
  void _finish(Entity player, FirstPersonCombatComponent c, FirstPersonDoing doing) {
    final weapon = c.weapon;
    _stopKeeping(c);
    switch (doing) {
      case FirstPersonDoing.holster:
        c
          ..current = c.next.clamp(0, c.items.length - 1)
          ..steadied = false;
        _takeOut(player, c);
      case FirstPersonDoing.reload || FirstPersonDoing.loadStart || FirstPersonDoing.loadShell
          when weapon.loadsShells:
        final more = c.rounds < weapon.magazine && c.reserve > 0 && !c.stopLoading;
        c.stopLoading = false;
        if (more) {
          _begin(player, c, FirstPersonDoing.loadShell, weapon.loadShell);
        } else {
          _begin(player, c, FirstPersonDoing.loadEnd, weapon.loadEnd);
        }
      default:
        break;
    }
  }

  static void _stopKeeping(FirstPersonCombatComponent c) => c
    ..doing = FirstPersonDoing.nothing
    ..act = null;

  void _reload(Entity player, FirstPersonCombatComponent c, FirstPersonWeapon weapon) {
    if (weapon.magazine <= 0 || c.rounds >= weapon.magazine || c.reserve <= 0) return;
    if (!_open(c.doing)) return;
    if (c.aimToggle) c.aimLatched = false;
    final empty = c.rounds <= 0;
    if (weapon.loadsShells) {
      if (empty && weapon.reloadEmpty != null) {
        _begin(player, c, FirstPersonDoing.reload, weapon.reloadEmpty, 'reload');
      } else {
        _begin(player, c, FirstPersonDoing.loadStart, weapon.loadStart, 'reload');
      }
      return;
    }
    _begin(player, c, FirstPersonDoing.reload, (empty ? weapon.reloadEmpty : null) ?? weapon.reload, 'reload');
  }

  /// Whether a player stands still enough to rest a gun on something.
  static bool _still(FirstPersonControllerComponent? c) => c == null || (c.isGrounded && c.planarSpeed < 0.4);

  /// Whether there is something under a gun held out ahead for its bipod to
  /// stand on: a wall, a sill, a bench.
  bool _restUnder(Entity player) {
    final queries = _queries();
    if (queries == null) return false;
    final flat = Vector3(_fwd.x, 0, _fwd.z);
    if (flat.length < 0.5) return false;
    flat.normalize();
    final at = Vector3.copy(_eye)..addScaled(flat, 0.55);
    final hit = queries.raycast(at, Vector3(0, 1, 0), maxDistance: 0.62, ignore: player, includeSensors: false);
    return hit != null && hit.distance > 0.16 && hit.normal.y < -0.7;
  }

  void _throwGrenade(Entity player, FirstPersonCombatComponent c) {
    // From the left hand, up a little over where it looks.
    final at = Vector3.copy(_eye)
      ..addScaled(_right, -0.08)
      ..addScaled(_fwd, 0.45);
    final velocity = Vector3.copy(_fwd)
      ..scale(c.grenadeSpeed)
      ..y -= 2.4;
    final own = player.getComponent<CharacterBody3DComponent>()?.velocity;
    if (own != null) velocity.addScaled(own, 0.6);
    final grenade = world.createEntityWithComponents([
      TransformComponent(position: at),
      if (c.grenadeModel.isNotEmpty) ModelComponent(model: c.grenadeModel),
      Collider3DComponent(shape: Collider3DShape.sphere, radius: 0.045),
      RigidBody3DComponent(
        mass: 0.45,
        friction: 0.8,
        restitution: 0.35,
        angularDamping: 0.6,
        continuousCollision: true,
        initialVelocity: velocity,
        initialAngularVelocity: Vector3(9, 2, 4),
      ),
      Grenade3DComponent(fuse: c.grenadeFuse, damage: c.grenadeDamage, radius: c.grenadeRadius)..source = player,
    ], name: 'Grenade');
    world.events.fire(GrenadeThrown3DEvent(player, grenade));
  }

  void _shoot(Entity player, FirstPersonCombatComponent c, FirstPersonWeapon weapon, FirstPersonControllerComponent? controller) {
    // Stray from the aim: less aimed, more on the move or in the air.
    var spread = weapon.spread + (weapon.aimSpread - weapon.spread) * c.aim;
    if (controller != null) {
      spread *= 1 + math.min(controller.planarSpeed / 6, 1) * 0.8 + (controller.isGrounded ? 0 : 1.2);
    }
    if (c.steadied) spread *= weapon.bipodRecoil;
    final down = _fwd.cross(_right); // +Y is down: forward × right
    final queries = _queries();
    final hits = <Physics3DHit>[];
    Physics3DHit? first;
    // Everything one shot does to one thing is one blow to it.
    final harm = <Entity, (double, Physics3DHit, Vector3)>{};
    for (var i = 0; i < math.max(weapon.pellets, 1); i++) {
      final a = _random.nextDouble() * 2 * math.pi, r = math.sqrt(_random.nextDouble()) * spread;
      _dir
        ..setFrom(_fwd)
        ..addScaled(_right, math.cos(a) * r)
        ..addScaled(down, math.sin(a) * r)
        ..normalize();
      final hit = queries?.raycast(_eye, _dir, maxDistance: weapon.range, ignore: player, includeSensors: false);
      if (hit == null) continue;
      first ??= hit;
      hits.add(hit);
      final entity = hit.entity;
      if (entity == null) continue;
      final (sum, at, way) = harm[entity] ?? (0.0, hit, Vector3.copy(_dir));
      harm[entity] = (sum + weapon.damage, at, way);
    }
    harm.forEach((entity, blow) {
      final (amount, hit, way) = blow;
      damage(
        entity,
        amount,
        source: player,
        point: hit.point,
        direction: way,
        weapon: weapon.id,
        impulse: weapon.impulse * amount / weapon.damage,
      );
    });
    world.events.fire(
      WeaponFired3DEvent(
        player,
        weapon,
        Vector3.copy(_eye),
        Vector3.copy(weapon.pellets > 1 ? _fwd : _dir),
        first,
        hits: hits,
        suppressed: c.isSuppressed,
      ),
    );
  }

  void _strike(
    Entity player,
    FirstPersonCombatComponent c,
    FirstPersonWeapon weapon,
    double amount,
    double range, {
    double? radius,
    double? impulse,
  }) {
    final hit = _queries()?.sphereCast(_eye, radius ?? weapon.radius, _fwd, maxDistance: range, ignore: player);
    if (hit != null && hit.entity != null) {
      damage(
        hit.entity!,
        amount,
        source: player,
        point: hit.point,
        direction: _fwd,
        weapon: weapon.id,
        impulse: impulse ?? weapon.impulse,
      );
      _cameraOf(player)?.kick(visual: math.max(weapon.kick, 0.012) * 1.5);
    }
    world.events.fire(Struck3DEvent(player, weapon, hit, hand: c.hand));
  }

  // ── Explosions ───────────────────────────────────────────────────────────

  void _burn(double dt) {
    for (final e in world.query(const [Grenade3DComponent, TransformComponent]).toList()) {
      if (!e.isAlive) continue;
      final g = e.getComponent<Grenade3DComponent>()!;
      final shot = e.getComponent<Health3DComponent>()?.isDead ?? false;
      g.burned += dt;
      if (!shot && (g.fuse <= 0 || g.burned < g.fuse)) continue;
      final at = Vector3.copy(e.getComponent<TransformComponent>()!.position);
      world.destroyEntity(e);
      explode(at, damageAt: g.damage, radius: g.radius, impulse: g.impulse, source: g.source, cause: e);
    }
  }

  /// Something goes off at [at]: whatever has health within [radius], with
  /// nothing solid between, is hurt — [damageAt] at the centre, falling to
  /// none at the edge — and bodies are thrown outward by up to [impulse].
  /// Tells the game ([Exploded3DEvent]).
  void explode(
    Vector3 at, {
    double damageAt = 130,
    double radius = 5,
    double impulse = 60,
    Entity? source,
    Entity? cause,
  }) {
    final queries = _queries();
    // From just above what it lies on, so the floor does not shield all.
    final centre = Vector3.copy(at)..y -= 0.12;
    final reached = <Entity>{
      ...?queries?.overlapSphere(centre, radius),
      for (final e in world.query(const [Health3DComponent, FirstPersonControllerComponent])) e,
    };
    for (final e in reached) {
      if (e == cause || !e.isAlive) continue;
      final t = e.getComponent<TransformComponent>();
      if (t == null) continue;
      final middle = Vector3.copy(t.position);
      // A figure stands on its origin: its chest, not its feet.
      final collider = e.getComponent<Collider3DComponent>();
      if (collider != null) middle.add(collider.offset);
      if (e.hasComponent<FirstPersonControllerComponent>()) middle.y -= 0.9;
      final way = middle - centre;
      final distance = way.length;
      if (distance > radius) continue;
      if (distance > 0.05) {
        way.scale(1 / distance);
        final wall = queries?.raycast(centre, way, maxDistance: distance, ignore: cause, includeSensors: false);
        if (wall != null && wall.entity != e && _shields(wall.entity)) continue;
      } else {
        way.setValues(0, -1, 0);
      }
      final share = 1 - distance / radius;
      way
        ..y -= 0.45
        ..normalize();
      damage(e, damageAt * share, source: source, point: middle, direction: way, weapon: 'explosion', impulse: impulse * share);
      _cameraOf(e)?.kick(visual: 0.09 * share);
    }
    world.events.fire(Exploded3DEvent(Vector3.copy(at), radius, source: source));
  }

  /// Whether [e] stops an explosion: something fixed, not a crate or
  /// someone standing in the way.
  bool _shields(Entity? e) {
    if (e == null) return true;
    if (e.getComponent<RigidBody3DComponent>()?.bodyType == Body3DType.dynamic) return false;
    return _withHealth(e) == null;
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
