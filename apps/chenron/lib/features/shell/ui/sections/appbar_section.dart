// Navigation sections that appear in the sidebar

import "package:chenron/features/statistics/pages/statistics_page.dart";
import "package:chenron/features/settings/models/settings_category.dart";
import "package:chenron/features/settings/pages/configuration.dart";
import "package:chenron/features/shell/ui/sections/navigation_section.dart";
import "package:chenron/features/viewer/pages/viewer.dart";
import "package:chenron/features/create/link/pages/create_link.dart";
import "package:chenron/features/create/folder/pages/create_folder.dart";
import "package:chenron/shared/search/search_filter.dart";
import "package:material_ui/material_ui.dart";

enum AppPage {
  statistics(NavigationSection.statistics),
  viewer(NavigationSection.viewer),
  createLink(null),
  createFolder(null),
  settings(null),
  activityLog(null);

  final NavigationSection? navSection;
  const AppPage(this.navSection);

  /// Returns true if this page is a temporary create flow
  bool get isCreateFlow {
    return this == AppPage.createLink || this == AppPage.createFolder;
  }

  /// Whether the main-view app bar (search + settings) should be shown.
  bool get isMainView {
    return this == AppPage.statistics || this == AppPage.viewer;
  }

  /// Display label for contextual app bar titles.
  String get label => switch (this) {
        AppPage.statistics => "Statistics",
        AppPage.viewer => "Viewer",
        AppPage.createLink => "New Link",
        AppPage.createFolder => "New Folder",
        AppPage.settings => "Settings",
        AppPage.activityLog => "Activity Log",
      };

  Widget getPage({
    VoidCallback? onClose,
    VoidCallback? onSaved,
    SearchFilter? searchFilter,
  }) {
    switch (this) {
      case AppPage.statistics:
        return const StatisticsPage(padding: 16);
      case AppPage.viewer:
        return Viewer(searchFilter: searchFilter);
      case AppPage.createLink:
        return CreateLinkPage(
          hideAppBar: true,
          onClose: onClose,
          onSaved: onSaved,
        );
      case AppPage.createFolder:
        return CreateFolderPage(
          hideAppBar: true,
          onClose: onClose,
          onSaved: onSaved,
        );
      case AppPage.settings:
        // Settings routing is handled by _CurrentPageBuilder in RootPage,
        // this fallback uses the default category.
        return ConfigPage(
            selectedCategory: SettingsCategory.defaultSelection);
      case AppPage.activityLog:
        // Handled by CurrentPageBuilder in RootPage.
        return const SizedBox.shrink();
    }
  }
}

