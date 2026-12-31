import "package:material_ui/material_ui.dart";
import "dart:async";
import "package:chenron/shared/constants/durations.dart";
import "package:chenron/shared/search/search_filter.dart";
import "package:chenron/features/shell/widgets/add_item_modal.dart";
import "package:chenron/features/shell/ui/sections/navigation_section.dart";
import "package:chenron/features/shell/ui/sections/appbar_section.dart";
import "package:chenron/features/shell/models/folder_tree.dart";
import "package:chenron/features/shell/ui/folders_navigation_rail.dart";
import "package:chenron/features/shell/ui/shell_app_bar.dart";
import "package:database/database.dart";
import "package:core/patterns/include_options.dart";
import "package:chenron/locator.dart";
import "package:chenron/features/shell/ui/current_page_builder.dart";
import "package:chenron/features/settings/models/settings_category.dart";
import "package:chenron/features/settings/ui/settings_navigation_rail.dart";
import "package:chenron/features/folder_viewer/pages/folder_viewer_page.dart";
import "package:chenron/shared/navigation/activity_log_request.dart";
import "package:chenron/shared/shortcuts/app_shortcuts.dart";
import "package:chenron/shared/viewer/item_handler.dart";
import "package:app_logger/app_logger.dart";
import "package:database/features.dart";
import "package:forrest/forrest.dart";
import "package:signals/signals.dart";

/// Global signal for the main search filter, accessible from anywhere
final globalSearchFilterSignal = signal<SearchFilter?>(null);

class RootPage extends StatefulWidget {
  const RootPage({super.key});

  @override
  State<RootPage> createState() => _RootPageState();
}

class _RootPageState extends State<RootPage> {
  AppPage _currentPage = AppPage.statistics;
  AppPage? _previousPage;
  bool _isExtended = true;
  // Kept here because the rail is gone while the settings are open.
  final _openFolders = TreeController<FolderPath>();
  NavigationSection _currentSection = NavigationSection.viewer;
  SettingsCategory _settingsCategory = SettingsCategory.defaultSelection;
  late final SearchFilter _searchFilter;

  /// Status chips the activity log opens with; set per navigation so a
  /// toast-driven visit lands on failed entries while the appbar button
  /// opens unfiltered.
  Set<String> _activityLogInitialStatuses = const {};
  late int _seenActivityLogRequests;
  late final void Function() _disposeActivityLogRequestEffect;

  @override
  void initState() {
    super.initState();
    // Create search filter without debounce for instant local filtering
    // GlobalSearchBar has its own debouncer for database suggestions
    _searchFilter = SearchFilter(
      features: const IncludeOptions.empty(),
    );
    _searchFilter.setup();
    // Store in global signal for external access
    globalSearchFilterSignal.value = _searchFilter;

    // "View Log" toast actions bump this counter from anywhere in the
    // tree; each bump navigates here. The seen-count guard skips the
    // effect's initial dependency-collection run.
    _seenActivityLogRequests = activityLogOpenRequest.peek();
    _disposeActivityLogRequestEffect = effect(() {
      final requests = activityLogOpenRequest.value;
      if (requests == _seenActivityLogRequests) return;
      _seenActivityLogRequests = requests;
      _navigateToActivityLog(
        initialStatuses: {BackgroundJobStatus.failed},
      );
    });
  }

  @override
  void dispose() {
    _disposeActivityLogRequestEffect();
    globalSearchFilterSignal.value = null;
    _searchFilter.dispose();
    _openFolders.dispose();
    super.dispose();
  }

  void _showCreateModal() {
    unawaited(showDialog(
      context: context,
      builder: (context) => AddItemModal(
        onTypeSelected: _navigateToCreatePage,
      ),
    ));
  }

  /// Whether leaving the current page keeps everything entered there.
  bool get _canLeavePage =>
      !_currentPage.isCreateFlow && _currentPage != AppPage.settings;

  void _navigateToCreatePage(FolderItemType type) {
    final page = switch (type) {
      FolderItemType.link => AppPage.createLink,
      FolderItemType.folder => AppPage.createFolder,
      FolderItemType.document => null, // TODO: Update when document page exists
    };
    if (page == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Documents can't be added yet")),
      );
      return;
    }
    setState(() {
      _previousPage = _currentPage;
      _currentPage = page;
    });
  }

  void _returnToPreviousPage() {
    setState(() {
      _currentPage = _previousPage ?? AppPage.statistics;
      _previousPage = null;
    });
  }

  void _handleSectionSelected(NavigationSection section) {
    if (_currentSection == section && _currentPage != AppPage.settings) {
      loggerGlobal.fine(
        "RootPage",
        "Already on section: ${section.label}. Ignoring selection.",
      );
      return;
    }

    loggerGlobal.fine("RootPage", "Navigating to ${section.label}.");
    setState(() {
      _currentSection = section;
      // Reset to the default page for the section when navigating from settings
      if (_currentPage == AppPage.settings || _currentPage.isCreateFlow) {
        _currentPage = AppPage.statistics; // Default page
      }
    });
  }

  void _handleFolderSelected(String folderId) {
    loggerGlobal.fine("RootPage", "Folder selected: $folderId");

    // Navigate to the FolderViewerPage to show folder contents
    unawaited(Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => FolderViewerPage(
          folderId: folderId,
          onItemTap: openFolderItem,
          onTagSearch: _searchInViewer,
        ),
      ),
    ));
  }

  void _searchInViewer(String query) {
    // Leaving a create page would throw away what was entered there.
    if (!_currentPage.isCreateFlow) {
      setState(() {
        _currentPage = AppPage.statistics;
        _currentSection = NavigationSection.viewer;
      });
    }
    _searchFilter.controller.value = query;
    // The viewer listens for submitted searches only once it is on screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFilter.controller.onSubmitted?.call(query);
    });
  }

  void _navigateToActivityLog({Set<String> initialStatuses = const {}}) {
    setState(() {
      _previousPage = _currentPage;
      _currentPage = AppPage.activityLog;
      _activityLogInitialStatuses = initialStatuses;
    });
  }

  void _navigateToSettings() {
    setState(() {
      _previousPage = _currentPage;
      _currentPage = AppPage.settings;
      _settingsCategory = SettingsCategory.defaultSelection;
    });
  }

  void _returnFromSettings() {
    setState(() {
      _currentPage = _previousPage ?? AppPage.statistics;
      _previousPage = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return RouteShortcuts(
      bindings: {
        AppShortcut.newLink: _canLeavePage
            ? () => _navigateToCreatePage(FolderItemType.link)
            : null,
        AppShortcut.search:
            _currentPage.isMainView ? _searchFilter.controller.focus : null,
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: ShellAppBar(
          currentPage: _currentPage,
          onSettingsPressed: _navigateToSettings,
          onActivityLogPressed: _navigateToActivityLog,
          onBack: _returnToPreviousPage,
          searchFilter: _searchFilter,
        ),
        body: Row(
          children: [
            if (_currentPage == AppPage.settings)
              SettingsNavigationRail(
                selectedCategory: _settingsCategory,
                onCategorySelected: (cat) =>
                    setState(() => _settingsCategory = cat),
                isExtended: _isExtended,
                onToggleExtended: () =>
                    setState(() => _isExtended = !_isExtended),
                onBack: _returnFromSettings,
              )
            else
              FoldersNavigationRail(
                openFolders: _openFolders,
                onFolderSelected: _handleFolderSelected,
                isExtended: _isExtended,
                onToggleExtended: () =>
                    setState(() => _isExtended = !_isExtended),
                onAddPressed: _showCreateModal,
                currentSection: _currentSection,
                onSectionSelected: _handleSectionSelected,
              ),
            Expanded(
              child: AnimatedSwitcher(
                duration: kDefaultAnimationDuration,
                switchInCurve: Curves.easeInOut,
                switchOutCurve: Curves.easeInOut,
                child: KeyedSubtree(
                  key: ValueKey(_currentPage.name),
                  child: CurrentPageBuilder(
                    currentPage: _currentPage,
                    currentSection: _currentSection,
                    searchFilter: _searchFilter,
                    onClose: _returnToPreviousPage,
                    onSaved: _handleSaved,
                    settingsCategory: _settingsCategory,
                    activityLogInitialStatuses: _activityLogInitialStatuses,
                    database: locator
                        .get<Signal<AppDatabaseLifecycle>>()
                        .value
                        .appDatabase,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _handleSaved() {
    // Return to previous page
    _returnToPreviousPage();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text("Item saved"),
          backgroundColor: Theme.of(context).colorScheme.primary,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }
}
