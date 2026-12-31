import "package:app_logger/app_logger.dart";
import "package:chenron/features/settings/coordinator/settings_coordinator.dart";
import "package:chenron/features/settings/state/archive_settings.dart";
import "package:chenron/features/settings/ui/archive/components/archive_org_credentials.dart";
import "package:chenron/features/settings/ui/shared/settings_section.dart";
import "package:chenron/features/settings/ui/shared/switch_row.dart";
import "package:chenron/locator.dart";
import "package:material_ui/material_ui.dart";
import "package:signals/signals_flutter.dart";

class ArchiveSettingsPanel extends SignalWidget {
  const ArchiveSettingsPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final notifier = locator.get<SettingsCoordinator>().archive;
    final ArchiveSettings snapshot = notifier.current.value;

    final bool s3KeysPresent = snapshot.hasArchiveOrgKeys;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SettingsSection(
          title: "Default Archiving Behavior",
          children: [
            // Nothing sends links to archive.is yet, so don't pretend
            // otherwise.
            const SwitchRow(
              label: "Archive to archive.is by Default",
              detail: "Not available yet.",
              value: false,
              onChanged: null,
            ),
            SwitchRow(
              label: "Archive to archive.org by Default",
              detail: s3KeysPresent
                  ? "New links start with archiving on. You can change it for "
                      "each link."
                  : "Enter S3 Access Key and Secret Key below to enable this "
                      "option.",
              value: snapshot.archivesNewLinks,
              onChanged: s3KeysPresent
                  ? (value) {
                      notifier
                          .update((s) => s.copyWith(defaultArchiveOrg: value));
                      loggerGlobal.info(
                        "ArchiveSettingsPanel",
                        "Default archive.org changed: $value",
                      );
                    }
                  : null,
            ),
          ],
        ),
        const ArchiveOrgCredentialsWidget(),
      ],
    );
  }
}
