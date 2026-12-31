import "package:chenron/components/search_field.dart";
import "package:chenron/shared/constants/durations.dart";
import "package:chenron/shared/search/search_controller.dart";
import "package:chenron/shared/search/search_features.dart";
import "package:chenron/shared/search/search_feature_service.dart";
import "package:chenron/shared/search/suggestions_overlay.dart";
import "package:chenron/shared/shortcuts/app_shortcuts.dart";
import "package:database/database.dart";
import "package:core/patterns/include_options.dart";
import "package:material_ui/material_ui.dart";
import "package:chenron/locator.dart";
import "package:mood_ui/mood_ui.dart";
import "package:signals/signals_flutter.dart";

/// Global search bar with suggestions, history, and navigation
///
/// By default, all features are enabled (debounce, history, suggestions, navigation).
/// Features can be customized using the [features] parameter.
class GlobalSearchBar extends StatefulWidget {
  final IncludeOptions<SearchFeature> features;
  final SearchBarController? externalController;

  // Feature-specific configuration
  final Duration debounceDuration;
  final String? historyKey;
  final int maxHistoryItems;

  const GlobalSearchBar({
    super.key,
    this.features = const IncludeOptions<SearchFeature>({
      SearchFeature.debounce,
      SearchFeature.history,
      SearchFeature.suggestions,
      SearchFeature.navigation,
    }),
    this.externalController,
    this.debounceDuration = kDefaultDebounceDuration,
    this.historyKey = "global_search",
    this.maxHistoryItems = 10,
  });

  @override
  State<GlobalSearchBar> createState() => _GlobalSearchBarState();
}

class _GlobalSearchBarState extends State<GlobalSearchBar> {
  late final SearchBarController _queryController;
  late final bool _ownsController;
  late final SearchFeatureService _featureManager;

  @override
  void initState() {
    super.initState();

    // Use external controller if provided, otherwise create our own
    if (widget.externalController != null) {
      _queryController = widget.externalController!;
      _ownsController = false;
    } else {
      _queryController = SearchBarController();
      _ownsController = true;
    }

    // Create feature manager
    _featureManager = SearchFeatureService(
      features: widget.features,
      debounceDuration: widget.debounceDuration,
      historyKey: widget.historyKey,
      maxHistoryItems: widget.maxHistoryItems,
    );
    _featureManager.setup(_queryController);
  }

  @override
  void dispose() {
    _featureManager.dispose(_queryController);
    // Only dispose controller if we own it
    if (_ownsController) {
      _queryController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final searchBar = _GlobalSearchBarView(controller: _queryController);

    if (!_featureManager.has(SearchFeature.suggestions)) return searchBar;

    final db = locator.get<Signal<AppDatabaseLifecycle>>();
    return SuggestionsOverlay(
      controller: _queryController,
      db: db,
      debounceDuration: widget.debounceDuration,
      onItemSelected: _saveToHistory,
      child: searchBar,
    );
  }

  Future<void> _saveToHistory({
    required String type,
    required String id,
    required String title,
  }) async {
    if (_featureManager.has(SearchFeature.history)) {
      await _featureManager.saveQuery(
        type: type,
        id: id,
        title: title,
      );
    }
  }
}

class _GlobalSearchBarView extends StatelessWidget {
  final SearchBarController controller;

  const _GlobalSearchBarView({required this.controller});

  @override
  Widget build(BuildContext context) {
    return SearchField(
      label: "Search",
      controller: controller.textController,
      focusNode: controller.focusNode,
      // Looked up on use: pages register their handler after this is built.
      onSearch: (query) => controller.onSubmitted?.call(query),
      configuration: MoodInputConfiguration(
        placeholder: AppShortcut.search.hint("Search across all items..."),
        // It is in the app bar, which has no room for a line below it.
        reserveMessageSpace: false,
      ),
    );
  }
}
