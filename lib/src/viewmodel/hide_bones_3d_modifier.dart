import 'package:just_game_engine/just_game_engine_3d.dart';

/// A pose step that shrinks bones to nothing, and everything under them:
/// a first-person body's head and arms (the eyes are inside the one, the
/// hands are drawn apart), or an item a hand holds while it is put away.
///
/// Bones are named as in the model ([hidden]); a name it lacks is skipped.
final class HideBones3DModifier implements PoseModifier3D {
  /// Hides [hidden].
  HideBones3DModifier([Iterable<String> hidden = const []]) : hidden = {...hidden};

  /// The bones hidden now; change it at will.
  final Set<String> hidden;

  ModelData? _model;
  final Map<String, int> _nodes = {};

  @override
  bool get isActive => hidden.isNotEmpty;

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
    final scales = context.pose.scales;
    for (final name in hidden) {
      final node = _nodes[name];
      if (node == null) continue;
      scales[node * 3] = 1e-4;
      scales[node * 3 + 1] = 1e-4;
      scales[node * 3 + 2] = 1e-4;
      context.changed(node);
    }
  }
}
