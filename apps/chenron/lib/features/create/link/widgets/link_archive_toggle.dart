import "package:material_ui/material_ui.dart";

const missingArchiveKeysHint =
    "Add your archive.org keys in Settings to use this";

class LinkArchiveToggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  /// Whether archive.org keys are set. Without them the switch is off.
  final bool canArchive;

  const LinkArchiveToggle({
    super.key,
    required this.value,
    required this.onChanged,
    required this.canArchive,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: SwitchListTile(
          key: const Key("archive_toggle_switch"),
          title: const Text("Archive new links"),
          subtitle: Text(canArchive
              ? "Send them to archive.org when they are saved"
              : missingArchiveKeysHint),
          value: canArchive && value,
          onChanged: canArchive ? onChanged : null,
          contentPadding: EdgeInsets.zero,
        ),
      ),
    );
  }
}

