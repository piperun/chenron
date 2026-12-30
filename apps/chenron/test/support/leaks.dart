import "package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart";

/// For tests that put rows into a table: TrinaGrid's scroll bars don't dispose
/// their notifiers and animations.
final ignoreGridLeaks = LeakTesting.settings.withIgnored(
  notDisposed: {
    "ChangeNotifier": null,
    "CurvedAnimation": null,
    "_NullElement": null,
  },
);
