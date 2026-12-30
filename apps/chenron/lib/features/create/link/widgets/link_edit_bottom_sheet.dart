import "package:database/database.dart";
import "package:flutter/material.dart";
import "package:chenron/features/create/link/models/link_entry.dart";
import "package:chenron/features/create/link/widgets/link_archive_toggle.dart";
import "package:chenron/shared/bottom_sheet/bottom_sheet_scaffold.dart";
import "package:chenron/shared/bottom_sheet/sheet_action_bar.dart";
import "package:chenron/shared/shortcuts/app_shortcuts.dart";
import "package:chenron/shared/suggestions/filing_context.dart";
import "package:chenron/shared/suggestions/tag_input.dart";
import "package:chenron/shared/ui/folder_picker.dart";

class LinkEditBottomSheet extends StatefulWidget {
  final LinkEntry entry;
  final void Function(LinkEntry entry, List<Folder> folders) onSave;
  final VoidCallback onCancel;
  final List<Folder> currentFolders;

  /// Whether archive.org keys are set. Without them the switch is off.
  final bool canArchive;

  const LinkEditBottomSheet({
    super.key,
    required this.entry,
    required this.onSave,
    required this.onCancel,
    required this.currentFolders,
    required this.canArchive,
  });

  @override
  State<LinkEditBottomSheet> createState() => _LinkEditBottomSheetState();
}

class _LinkEditBottomSheetState extends State<LinkEditBottomSheet> {
  late TextEditingController _urlController;
  late bool _isArchived;
  late Set<String> _tags;
  late List<Folder> _currentFolders;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: widget.entry.url);
    _tags = widget.entry.tags.toSet();
    _isArchived = widget.entry.isArchived;
    _currentFolders = List.from(widget.currentFolders);
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  void _handleSave() {
    final url = _urlController.text.trim();
    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text("URL cannot be empty"),
          backgroundColor: Theme.of(context).colorScheme.error,
          duration: const Duration(seconds: 3),
        ),
      );
      return;
    }

    final updatedEntry = widget.entry.copyWith(
      url: url,
      tags: _tags.toList(),
      isArchived: _isArchived,
      folderIds: _currentFolders.map((f) => f.id).toList(),
    );

    widget.onSave(updatedEntry, _currentFolders);
  }

  FilingContext get _filing => FilingContext.of(
        urls: [widget.entry.url],
        folderIds: _currentFolders.map((f) => f.id),
      );

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.viewInsetsOf(context).bottom;

    return RouteShortcuts(
      bindings: {AppShortcuts.save: _handleSave},
      child: BottomSheetScaffold(
        headerIcon: Icons.edit,
        title: "Edit Link",
        onClose: widget.onCancel,
        bodyBuilder: (scrollController) => SingleChildScrollView(
          controller: scrollController,
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: bottomPadding + 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _UrlField(controller: _urlController),
              const SizedBox(height: 20),
              const _SectionTitle("Tags"),
              const SizedBox(height: 8),
              TagInput(
                tags: _tags,
                filing: _filing,
                onTagAdded: (tag) => setState(() => _tags.add(tag)),
                onTagRemoved: (tag) => setState(() => _tags.remove(tag)),
              ),
              const SizedBox(height: 20),
              FolderPicker(
                initialFolders: _currentFolders,
                filing: _filing,
                onFoldersSelected: (folders) {
                  setState(() => _currentFolders = folders);
                },
              ),
              const SizedBox(height: 20),
              _ArchiveToggle(
                value: _isArchived,
                canArchive: widget.canArchive,
                onChanged: (value) => setState(() => _isArchived = value),
              ),
            ],
          ),
        ),
        actions: SheetActionBar(
          trailing: [
            TextButton(
              onPressed: widget.onCancel,
              child: const Text("Cancel"),
            ),
            Tooltip(
              message: AppShortcuts.hint("Update", AppShortcuts.save),
              child: FilledButton.icon(
                onPressed: _handleSave,
                icon: const Icon(Icons.save, size: 18),
                label: const Text("Update"),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
      );
}

class _UrlField extends StatelessWidget {
  final TextEditingController controller;

  const _UrlField({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle("URL"),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: "https://example.com",
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.link),
          ),
          keyboardType: TextInputType.url,
        ),
      ],
    );
  }
}

class _ArchiveToggle extends StatelessWidget {
  final bool value;
  final bool canArchive;
  final ValueChanged<bool> onChanged;

  const _ArchiveToggle({
    required this.value,
    required this.canArchive,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      title: const Text("Archive"),
      subtitle: Text(canArchive
          ? "Send this link to archive.org when it is saved"
          : missingArchiveKeysHint),
      value: canArchive && value,
      onChanged: canArchive ? onChanged : null,
      contentPadding: EdgeInsets.zero,
    );
  }
}
