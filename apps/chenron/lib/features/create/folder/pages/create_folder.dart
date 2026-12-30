import "package:chenron/components/forms/folder_form.dart";
import "package:flutter/material.dart";

import "package:chenron/features/create/folder/services/folder_persistence_service.dart";
import "package:chenron/shared/shortcuts/app_shortcuts.dart";
import "package:chenron/utils/safe_async.dart";

class CreateFolderPage extends StatefulWidget {
  final bool hideAppBar;
  final ValueChanged<VoidCallback>? onSaveCallbackReady;
  final ValueChanged<bool>? onValidationChanged;
  final VoidCallback? onClose;
  final VoidCallback? onSaved;

  const CreateFolderPage({
    super.key,
    this.hideAppBar = false,
    this.onSaveCallbackReady,
    this.onValidationChanged,
    this.onClose,
    this.onSaved,
  });

  @override
  State<CreateFolderPage> createState() => _CreateFolderPageState();
}

class _CreateFolderPageState extends State<CreateFolderPage> {
  FolderFormData? _currentFormData;
  bool _isFormValid = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();

    // Provide save callback to parent if requested
    widget.onSaveCallbackReady?.call(_saveFolder);

    // Initially invalid (empty form)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.onValidationChanged?.call(false);
    });
  }

  void _onFormDataChanged(FolderFormData formData) {
    _currentFormData = formData;
  }

  void _onFormValidationChanged(bool isValid) {
    widget.onValidationChanged?.call(isValid);
    setState(() => _isFormValid = isValid);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return RouteShortcuts(
      bindings: {AppShortcuts.save: _isFormValid ? _saveFolder : null},
      child: Scaffold(
        appBar: widget.hideAppBar
            ? null
            : AppBar(
                title: const Text("Create Folder"),
                actions: [
                  IconButton(
                    key: const Key("create_folder_save_button"),
                    icon: const Icon(Icons.save),
                    tooltip: AppShortcuts.hint("Save", AppShortcuts.save),
                    onPressed: _isFormValid ? _saveFolder : null,
                  ),
                ],
              ),
        body: Column(
          children: [
            // Header with close button when in main page mode
            if (widget.hideAppBar && widget.onClose != null)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: theme.colorScheme.outlineVariant),
                  ),
                ),
                child: Row(
                  children: [
                    IconButton(
                      key: const Key("create_folder_close_button"),
                      icon: const Icon(Icons.close),
                      onPressed: widget.onClose,
                      tooltip: "Close",
                    ),
                    const SizedBox(width: 8),
                    Text(
                      "Create Folder",
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Tooltip(
                      message: AppShortcuts.hint("Save", AppShortcuts.save),
                      child: FilledButton.icon(
                        key: const Key("create_folder_header_save_button"),
                        onPressed: _isFormValid ? _saveFolder : null,
                        icon: const Icon(Icons.save, size: 18),
                        label: const Text("Save"),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: SingleChildScrollView(
                  child: FolderForm(
                    existingFolder: null,
                    keyPrefix: "create_folder",
                    onDataChanged: _onFormDataChanged,
                    onValidationChanged: _onFormValidationChanged,
                    titleOverride: "Add tags to this folder",
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveFolder() async {
    if (_isSaving || !_isFormValid || _currentFormData == null) return;

    _isSaving = true;
    final ok = await safeAwait<bool>(
      tag: "CreateFolderPage",
      operation: "save folder",
      action: () async {
        await FolderPersistenceService().saveFolder(_currentFormData!);
        return true;
      },
    );
    if (ok != true) _isSaving = false;
    if (!mounted || ok != true) return;
    if (widget.onSaved != null) {
      widget.onSaved!();
    } else {
      Navigator.pop(context);
    }
  }
}
