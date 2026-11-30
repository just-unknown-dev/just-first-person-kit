/// The design-time half of the first-person kit: its pieces as prefabs in
/// a 3-D scene's viewport menu and the Level Designer, and scene-tree
/// icons.
///
/// Kept out of `just_first_person_kit.dart` so the runtime library carries
/// no dependency on `just_editor_core`, the editor's module contract.
/// Import this only from a debug entry point.
///
/// ```dart
/// await JustGameEditorPlugin.register(engine: engine, modules: [FirstPersonModule()]);
/// ```
library;

export 'src/editor/first_person_editor.dart';
