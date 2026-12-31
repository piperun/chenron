import "package:chenron/features/settings/coordinator/settings_coordinator.dart";
import "package:chenron/features/settings/state/archive_settings.dart";
import "package:chenron/features/settings/ui/shared/settings_section.dart";
import "package:chenron/locator.dart";
import "package:material_ui/material_ui.dart";
import "package:page_layout/page_layout.dart";

class ArchiveOrgCredentialsWidget extends StatefulWidget {
  const ArchiveOrgCredentialsWidget({super.key});

  @override
  State<ArchiveOrgCredentialsWidget> createState() =>
      _ArchiveOrgCredentialsWidgetState();
}

class _ArchiveOrgCredentialsWidgetState
    extends State<ArchiveOrgCredentialsWidget> {
  late final ArchiveSettingsNotifier _notifier;
  late final TextEditingController _accessKeyController;
  late final TextEditingController _secretKeyController;

  @override
  void initState() {
    super.initState();
    _notifier = locator.get<SettingsCoordinator>().archive;
    final initial = _notifier.current.peek();
    _accessKeyController =
        TextEditingController(text: initial.archiveOrgS3AccessKey);
    _secretKeyController =
        TextEditingController(text: initial.archiveOrgS3SecretKey);

    _accessKeyController.addListener(_onAccessKeyChanged);
    _secretKeyController.addListener(_onSecretKeyChanged);
  }

  void _onAccessKeyChanged() {
    final current = _notifier.current.peek();
    if (current.archiveOrgS3AccessKey != _accessKeyController.text) {
      _notifier.update(
          (s) => s.copyWith(archiveOrgS3AccessKey: _accessKeyController.text));
    }
  }

  void _onSecretKeyChanged() {
    final current = _notifier.current.peek();
    if (current.archiveOrgS3SecretKey != _secretKeyController.text) {
      _notifier.update(
          (s) => s.copyWith(archiveOrgS3SecretKey: _secretKeyController.text));
    }
  }

  @override
  void dispose() {
    _accessKeyController.removeListener(_onAccessKeyChanged);
    _secretKeyController.removeListener(_onSecretKeyChanged);
    _accessKeyController.dispose();
    _secretKeyController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final snapshot = _notifier.current.peek();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final externalAccess = snapshot.archiveOrgS3AccessKey ?? "";
      final externalSecret = snapshot.archiveOrgS3SecretKey ?? "";
      if (_accessKeyController.text != externalAccess) {
        _accessKeyController.value = _accessKeyController.value.copyWith(
          text: externalAccess,
          selection: TextSelection.collapsed(offset: externalAccess.length),
        );
      }
      if (_secretKeyController.text != externalSecret) {
        _secretKeyController.value = _secretKeyController.value.copyWith(
          text: externalSecret,
          selection: TextSelection.collapsed(offset: externalSecret.length),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    const String serviceName = "archive.org";

    return SettingsSection(
      title: "$serviceName Keys",
      description: "Needed to upload to $serviceName through its S3-compatible "
          "API. Leave them blank if you don't archive there.",
      children: [
        _KeyRow(
          label: "S3 Access Key",
          hint: "Enter your $serviceName S3 access key",
          controller: _accessKeyController,
        ),
        _KeyRow(
          label: "S3 Secret Key",
          hint: "Enter your $serviceName S3 secret key",
          controller: _secretKeyController,
          isSecret: true,
        ),
      ],
    );
  }
}

class _KeyRow extends StatelessWidget {
  final String label;
  final String hint;
  final TextEditingController controller;
  final bool isSecret;

  const _KeyRow({
    required this.label,
    required this.hint,
    required this.controller,
    this.isSecret = false,
  });

  @override
  Widget build(BuildContext context) {
    // Names the field for screen readers.
    return MergeSemantics(
      child: FormRow(
        label: label,
        place: FormRowPlace.below,
        control: TextField(
          controller: controller,
          obscureText: isSecret,
          decoration: InputDecoration(
            hintText: hint,
            border: const OutlineInputBorder(),
            filled: true,
          ),
        ),
      ),
    );
  }
}
