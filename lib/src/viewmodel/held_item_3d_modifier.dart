import 'dart:math' as math;

import 'package:just_game_engine/just_game_engine_3d.dart';

/// A pose step for a held item, over whatever clip plays: parts held back
/// along it ([back]: a slide on an empty magazine, a bolt on a jam) and
/// turned out of it ([turned]: a bipod's legs). It also reads how the clip
/// turns the view ([viewBone]) for the camera to follow.
///
/// Parts are bones named as in the model, their own axes the item's: +X
/// right, +Y along the barrel. A name it lacks is skipped.
final class HeldItem3DModifier implements PoseModifier3D {
  /// A step reading the view's turn from [viewBone].
  HeldItem3DModifier({this.viewBone = 'View'});

  /// The bone whose turn is the view's.
  final String viewBone;

  /// How far each part is held back, metres (or further, if the clip has it
  /// further).
  final Map<String, double> back = {};

  /// How far each part is turned about its own right, radians.
  final Map<String, double> turned = {};

  /// How the clip turns the view, radians: up, right, and rolled right.
  double viewPitch = 0, viewYaw = 0, viewRoll = 0;

  ModelData? _model;
  final Map<String, int> _nodes = {};

  @override
  bool get isActive => true;

  @override
  void apply(PoseModifier3DContext context) {
    if (!identical(_model, context.model)) {
      _model = context.model;
      _nodes.clear();
      final nodes = context.model.nodes;
      for (var i = 0; i < nodes.length; i++) {
        final name = nodes[i].name;
        if (name != null) _nodes[name] = i;
      }
    }
    final pose = context.pose;
    back.forEach((name, metres) {
      final node = _nodes[name];
      if (node == null) return;
      final y = (context.model.nodes[node].translation?.y ?? 0) - metres;
      if (pose.translations[node * 3 + 1] <= y) return;
      pose.translations[node * 3 + 1] = y;
      context.changed(node);
    });
    turned.forEach((name, angle) {
      final node = _nodes[name];
      if (node == null) return;
      pose.rotations
        ..[node * 4] = math.sin(angle / 2)
        ..[node * 4 + 1] = 0
        ..[node * 4 + 2] = 0
        ..[node * 4 + 3] = math.cos(angle / 2);
      context.changed(node);
    });
    final view = _nodes[viewBone];
    if (view == null) return;
    // From rest to now, about the model's axes: +X its left, +Y up, +Z
    // ahead.
    final rest = context.model.nodes[view].rotation, now = pose.rotations;
    if (rest == null) return;
    final x = now[view * 4], y = now[view * 4 + 1], z = now[view * 4 + 2], w = now[view * 4 + 3];
    final a = -rest.x, b = -rest.y, c = -rest.z, d = rest.w;
    var dx = w * a + x * d + y * c - z * b;
    var dy = w * b - x * c + y * d + z * a;
    var dz = w * c + x * b - y * a + z * d;
    if (w * d - x * a - y * b - z * c < 0) {
      dx = -dx;
      dy = -dy;
      dz = -dz;
    }
    // Small turns: twice the vector part.
    viewPitch = -2 * dx;
    viewYaw = -2 * dy;
    viewRoll = 2 * dz;
  }
}
