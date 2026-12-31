import "package:material_ui/material_ui.dart";
import "package:mood_ui/mood_ui.dart";

part "search_field.mood.dart";

/// A search field. Enter or the arrow in it reports the query.
@MoodInput(
  kind: MoodInputKind.search,
  showLabel: false,
  clearable: true,
  density: MoodDensity.compact,
  // There is no room for it beside the field in the app bar.
  pointerPlacement: MoodPointerPlacement.inside,
)
class SearchField extends _$SearchField {
  const SearchField({
    super.key,
    required super.label,
    required super.onSearch,
    super.controller,
    super.focusNode,
    super.configuration,
  });
}
