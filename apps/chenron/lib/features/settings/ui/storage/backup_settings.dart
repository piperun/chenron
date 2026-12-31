import "package:basedir/directory.dart";
import "package:chenron/base_dirs/schema.dart";
import "package:chenron/features/settings/coordinator/settings_coordinator.dart";
import "package:chenron/features/settings/state/backup_settings.dart";
import "package:chenron/features/settings/ui/shared/path_mode_selector.dart";
import "package:chenron/features/settings/ui/shared/settings_section.dart";
import "package:chenron/locator.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:page_layout/page_layout.dart";
import "package:signals/signals_flutter.dart";

enum _IntervalUnit { hours, days }

/// Sentinel value used in the dropdown to indicate "Custom" selection.
const _customSentinel = "__custom__";

class BackupSettings extends StatefulWidget {
  const BackupSettings({super.key});

  @override
  State<BackupSettings> createState() => _BackupSettingsState();
}

class _BackupSettingsState extends State<BackupSettings> {
  late final BackupSettingsNotifier _notifier;
  late TextEditingController _customAmountController;
  bool _isCustomInterval = false;
  _IntervalUnit _customUnit = _IntervalUnit.hours;

  static const _presetOptions = <(String, String?)>[
    ("Off", null),
    ("Every 4 hours", "0 0 */4 * * *"),
    ("Every 8 hours", "0 0 */8 * * *"),
    ("Every 12 hours", "0 0 */12 * * *"),
    ("Every 24 hours", "0 0 0 * * *"),
  ];

  static bool _isPreset(String? cron) {
    return _presetOptions.any((o) => o.$2 == cron);
  }

  /// Parse a custom cron expression into (amount, unit).
  static (int, _IntervalUnit)? _parseCustomCron(String cron) {
    final hourMatch = RegExp(r"^0 0 \*/(\d+) \* \* \*$").firstMatch(cron);
    if (hourMatch != null) {
      return (int.parse(hourMatch.group(1)!), _IntervalUnit.hours);
    }
    final dayMatch = RegExp(r"^0 0 0 \*/(\d+) \* \*$").firstMatch(cron);
    if (dayMatch != null) {
      return (int.parse(dayMatch.group(1)!), _IntervalUnit.days);
    }
    return null;
  }

  static String _buildCron(int amount, _IntervalUnit unit) {
    return switch (unit) {
      _IntervalUnit.hours => "0 0 */$amount * * *",
      _IntervalUnit.days => "0 0 0 */$amount * *",
    };
  }

  @override
  void initState() {
    super.initState();
    _notifier = locator.get<SettingsCoordinator>().backup;

    final currentCron = _notifier.current.peek().backupInterval;
    if (currentCron != null && !_isPreset(currentCron)) {
      _isCustomInterval = true;
      final parsed = _parseCustomCron(currentCron);
      if (parsed != null) {
        _customAmountController =
            TextEditingController(text: parsed.$1.toString());
        _customUnit = parsed.$2;
      } else {
        _customAmountController = TextEditingController(text: "1");
      }
    } else {
      _customAmountController = TextEditingController(text: "2");
    }
  }

  @override
  void dispose() {
    _customAmountController.dispose();
    super.dispose();
  }

  Future<String> _getDefaultBackupPath() async {
    final baseDirsFuture =
        locator.get<Signal<Future<BaseDirectories<ChenronDir>?>>>();
    final baseDirs = await baseDirsFuture.value;
    return baseDirs?.backupAppDir.path ?? "Unknown";
  }

  void _applyCustomInterval() {
    final amount = int.tryParse(_customAmountController.text);
    if (amount != null && amount > 0) {
      final cron = _buildCron(amount, _customUnit);
      _notifier.update((s) => s.copyWith(backupInterval: cron));
    }
  }

  String _labelForCron(String? cronExpression) {
    for (final (label, cron) in _presetOptions) {
      if (cron == cronExpression) return label;
    }
    if (cronExpression == null) return "Off";
    final parsed = _parseCustomCron(cronExpression);
    if (parsed != null) {
      final unit = parsed.$2 == _IntervalUnit.hours ? "hours" : "days";
      return "Every ${parsed.$1} $unit";
    }
    return "Custom";
  }

  String _formatTimestamp(DateTime? timestamp) {
    if (timestamp == null) return "Never";
    final now = DateTime.now();
    final diff = now.difference(timestamp);
    if (diff.inMinutes < 1) return "Just now";
    if (diff.inHours < 1) return "${diff.inMinutes}m ago";
    if (diff.inDays < 1) return "${diff.inHours}h ago";
    return "${diff.inDays}d ago";
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SettingsSection(
          title: "Backup Schedule",
          description:
              "Automatically back up your database at regular intervals.",
          children: [
            FormRow(
              label: "Frequency",
              control: SignalBuilder(builder: (context) {
                final interval = _notifier.current.value.backupInterval;
                return DropdownButton<String>(
                  value: _isCustomInterval ? _customSentinel : (interval ?? ""),
                  onChanged: (value) {
                    if (value == _customSentinel) {
                      setState(() => _isCustomInterval = true);
                      _applyCustomInterval();
                    } else {
                      setState(() => _isCustomInterval = false);
                      _notifier.update((s) => s.copyWith(
                            backupInterval: value == "" ? null : value,
                          ));
                    }
                  },
                  items: [
                    ..._presetOptions.map(
                      (option) => DropdownMenuItem<String>(
                        value: option.$2 ?? "",
                        child: Text(option.$1),
                      ),
                    ),
                    const DropdownMenuItem<String>(
                      value: _customSentinel,
                      child: Text("Custom"),
                    ),
                  ],
                );
              }),
            ),
            if (_isCustomInterval)
              FormRow(
                label: "Every",
                control: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 64,
                      child: TextField(
                        controller: _customAmountController,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 10,
                          ),
                        ),
                        onChanged: (_) => _applyCustomInterval(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    DropdownButton<_IntervalUnit>(
                      value: _customUnit,
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() => _customUnit = value);
                        _applyCustomInterval();
                      },
                      items: const [
                        DropdownMenuItem(
                          value: _IntervalUnit.hours,
                          child: Text("hours"),
                        ),
                        DropdownMenuItem(
                          value: _IntervalUnit.days,
                          child: Text("days"),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
        SettingsSection(
          title: "Backup Location",
          description: "Where database backups are stored.",
          children: [
            PathModeSelector(
              currentPath: _notifier.current.peek().backupPath,
              options: [
                PathModeOption(
                  label: "Default",
                  resolveSubtitle: _getDefaultBackupPath,
                ),
                const PathModeOption(label: "Custom", isCustom: true),
              ],
              fieldLabel: "Backup Path",
              onPathChanged: (value) =>
                  _notifier.update((s) => s.copyWith(backupPath: value)),
            ),
          ],
        ),
        SettingsSection(
          title: "Backup Status",
          children: [
            FormRow(
              label: "Last backup",
              control: SignalBuilder(
                builder: (context) =>
                    Text(_formatTimestamp(_notifier.lastBackupTimestamp.value)),
              ),
            ),
            FormRow(
              label: "Current schedule",
              control: SignalBuilder(
                builder: (context) =>
                    Text(_labelForCron(_notifier.current.value.backupInterval)),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
