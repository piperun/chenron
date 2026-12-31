import "dart:async";

import "package:chenron/locator.dart";
import "package:chenron/shared/suggestions/filing_context.dart";
import "package:chenron/shared/suggestions/folder_selection_dialog.dart";
import "package:chenron/shared/suggestions/suggestion_field.dart";
import "package:database/database.dart";
import "package:database/features.dart";
import "package:material_ui/material_ui.dart";
import "package:signals/signals_flutter.dart";
import "package:chenron/shared/theme/theme_corners.dart";

/// Chips, text field and suggestions for editing a set of folders.
///
/// Typing part of a name and pressing Enter adds the best match. The dialog
/// behind "Add Folder" is there for browsing and for changing several at once.
class FolderInput extends StatefulWidget {
  static const int _chipCount = 5;

  final List<Folder> selected;
  final ValueChanged<Folder> onAdded;
  final ValueChanged<Folder> onRemoved;

  /// Called with the complete selection made in the dialog.
  final ValueChanged<List<Folder>> onChosen;

  final FilingContext filing;
  final bool allowEmpty;
  final bool readOnly;

  /// The folder being filed, if it is one. It can't go into itself or into
  /// anything below it, so those are never offered.
  final String? movingFolderId;
  final String dialogTitle;
  final String keyPrefix;

  const FolderInput({
    super.key,
    required this.selected,
    required this.onAdded,
    required this.onRemoved,
    required this.onChosen,
    this.filing = const FilingContext(),
    this.allowEmpty = false,
    this.readOnly = false,
    this.movingFolderId,
    this.dialogTitle = "Select Folders",
    this.keyPrefix = "folder",
  });

  @override
  State<FolderInput> createState() => _FolderInputState();
}

class _FolderInputState extends State<FolderInput> {
  final TextEditingController _controller = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<List<FolderSuggestion>> _loadSuggestions(
    AppDatabase db,
    FilingContext filing,
  ) async {
    final moving = widget.movingFolderId;
    final excluded = moving == null
        ? const <String>{}
        : {moving, ...await db.getDescendantFolderIds(folderId: moving)};
    final suggestions = await db.getFolderSuggestions(sites: filing.sites);
    return suggestions.where((s) => !excluded.contains(s.folder.id)).toList();
  }

  List<SuggestionOption<Folder>> _options(List<FolderSuggestion> suggestions) {
    final selectedIds = widget.selected.map((f) => f.id).toSet();
    return [
      for (final s in suggestions)
        if (!selectedIds.contains(s.folder.id))
          SuggestionOption(
            value: s.folder,
            label: s.folder.title,
            detail: s.siteCount > 0
                ? "${s.siteCount} from this site"
                : s.totalCount == 1
                    ? "1 item"
                    : "${s.totalCount} items",
          ),
    ];
  }

  void _add(Folder folder) {
    _controller.clear();
    widget.onAdded(folder);
  }

  void _browse() {
    unawaited(showDialog<void>(
      context: context,
      builder: (context) => FolderSelectionDialog(
        db: locator.get<Signal<AppDatabaseLifecycle>>().value.appDatabase,
        title: widget.dialogTitle,
        selectedFolders: widget.selected,
        allowEmpty: widget.allowEmpty,
        movingFolderId: widget.movingFolderId,
        onSelect: widget.onChosen,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final canRemove =
        !widget.readOnly && (widget.allowEmpty || widget.selected.length > 1);
    final chips = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final folder in widget.selected)
          Chip(
            shape: RoundedRectangleBorder(borderRadius: context.buttonRadius),
            label: Text(folder.title),
            onDeleted: canRemove ? () => widget.onRemoved(folder) : null,
          ),
        if (!widget.readOnly)
          ActionChip(
            shape: RoundedRectangleBorder(borderRadius: context.buttonRadius),
            avatar: const Icon(Icons.add, size: 18),
            label: const Text("Add Folder"),
            tooltip: "Browse all folders",
            onPressed: _browse,
          ),
      ],
    );
    if (widget.readOnly) return chips;

    return SuggestionLoader<FolderSuggestion>(
      filing: widget.filing,
      load: _loadSuggestions,
      builder: (context, suggestions) {
        final options = _options(suggestions);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            chips,
            const SizedBox(height: 12),
            SuggestionField<Folder>(
              key: Key("${widget.keyPrefix}_folder_input"),
              controller: _controller,
              options: options,
              highlightFirst: true,
              decoration: InputDecoration(
                hintText: "Type a folder name",
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.create_new_folder_outlined),
                errorText: _errorText,
                isDense: true,
              ),
              onSelected: _add,
              onSubmitted: (text) {
                if (text.trim().isEmpty) return;
                setState(() => _errorText = "No other folder matches '$text'");
              },
              onChanged: (_) {
                if (_errorText != null) setState(() => _errorText = null);
              },
            ),
            SuggestedChips<Folder>(
              keyPrefix: "${widget.keyPrefix}_folder_suggestion",
              options: options.take(FolderInput._chipCount).toList(),
              onSelected: _add,
            ),
          ],
        );
      },
    );
  }
}
