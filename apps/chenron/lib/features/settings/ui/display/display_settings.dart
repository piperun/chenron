import "package:chenron/features/settings/coordinator/settings_coordinator.dart";
import "package:chenron/features/settings/state/display_settings.dart";
import "package:chenron/features/settings/ui/shared/settings_section.dart";
import "package:chenron/features/settings/ui/shared/switch_row.dart";
import "package:chenron/locator.dart";
import "package:chenron/shared/utils/time_formatter.dart";
import "package:material_ui/material_ui.dart";
import "package:page_layout/page_layout.dart";
import "package:signals/signals_flutter.dart";

class DisplaySettingsPanel extends SignalWidget {
  const DisplaySettingsPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final notifier = locator.get<SettingsCoordinator>().display;
    final DisplaySettings snapshot = notifier.current.value;
    final isRelative = snapshot.timeDisplayFormat == 0;
    final example = isRelative
        ? TimeFormatter.formatRelative(
            DateTime.now().subtract(const Duration(hours: 2)))
        : TimeFormatter.formatAbsolute(DateTime.now());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SettingsSection(
          title: "Items",
          children: [
            FormRow(
              label: "Time format",
              detail: Text("Example: $example"),
              control: SegmentedButton<int>(
                segments: const [
                  ButtonSegment<int>(value: 0, label: Text("Relative")),
                  ButtonSegment<int>(value: 1, label: Text("Absolute")),
                ],
                selected: {snapshot.timeDisplayFormat},
                onSelectionChanged: (chosen) => notifier
                    .update((s) => s.copyWith(timeDisplayFormat: chosen.first)),
              ),
              explanation: const Text(
                "Hover over or click the info icon of an item to see the full "
                "timestamp.",
              ),
            ),
            FormRow(
              label: "Clicking an item",
              control: SegmentedButton<int>(
                segments: const [
                  ButtonSegment<int>(
                    value: 0,
                    label: Text("Open Item"),
                    icon: Icon(Icons.open_in_new),
                  ),
                  ButtonSegment<int>(
                    value: 1,
                    label: Text("Show Details"),
                    icon: Icon(Icons.info_outline),
                  ),
                ],
                selected: {snapshot.itemClickAction},
                onSelectionChanged: (chosen) => notifier
                    .update((s) => s.copyWith(itemClickAction: chosen.first)),
              ),
            ),
          ],
        ),
        SettingsSection(
          title: "Card Display",
          description: "Choose which elements to show on item cards.",
          children: [
            SwitchRow(
              label: "Images",
              value: snapshot.showImages,
              onChanged: (value) =>
                  notifier.update((s) => s.copyWith(showImages: value)),
            ),
            SwitchRow(
              label: "Description",
              value: snapshot.showDescription,
              onChanged: (value) =>
                  notifier.update((s) => s.copyWith(showDescription: value)),
            ),
            SwitchRow(
              label: "Tags",
              value: snapshot.showTags,
              onChanged: (value) =>
                  notifier.update((s) => s.copyWith(showTags: value)),
            ),
            SwitchRow(
              label: "Copy button",
              value: snapshot.showCopyLink,
              onChanged: (value) =>
                  notifier.update((s) => s.copyWith(showCopyLink: value)),
            ),
          ],
        ),
      ],
    );
  }
}
