// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// Bases retain runtime parameters that a declaration may omit.
// ignore_for_file: unused_element_parameter

part of 'search_field.dart';

// **************************************************************************
// InputGenerator
// **************************************************************************

abstract class _$SearchField extends StatelessWidget {
  const _$SearchField(
      {super.key,
      required this.label,
      this.controller,
      this.focusNode,
      this.configuration = const MoodInputConfiguration(),
      this.enabled = true,
      required this.onSearch,
      this.live = false,
      this.loading = false,
      this.scope,
      this.suggestionsBuilder,
      this.submitLabel = 'Search',
      this.loadingLabel = 'Searching'});
  final String label;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final MoodInputConfiguration configuration;
  final bool enabled;
  final ValueChanged<String> onSearch;
  final bool live, loading;
  final Widget? scope;
  final MoodSearchSuggestionsBuilder? suggestionsBuilder;
  final String submitLabel, loadingLabel;
  @override
  Widget build(BuildContext context) => MoodRuntime.search(
        label: label,
        controller: controller,
        focusNode: focusNode,
        configuration: configuration,
        enabled: enabled,
        showLabel: false,
        density: MoodDensity.compact,
        required: false,
        clearable: true,
        countLimit: null,
        countFormat: MoodCountFormat.used,
        pointerPlacement: MoodPointerPlacement.inside,
        onSearch: onSearch,
        live: live,
        loading: loading,
        scope: scope,
        debounce: const Duration(microseconds: 0),
        suggestionsBuilder: suggestionsBuilder,
        submitLabel: submitLabel,
        loadingLabel: loadingLabel,
      );
}
