import "dart:async";

import "package:chenron/utils/safe_async.dart";
import "package:database/database.dart";
import "package:database/features.dart";
import "package:material_ui/material_ui.dart";
import "package:vibe/vibe.dart";

/// Lists every folder with a checkbox, for browsing and for changing several
/// at once.
class FolderSelectionDialog extends StatefulWidget {
  final AppDatabase db;
  final String title;
  final List<Folder> selectedFolders;
  final void Function(List<Folder>) onSelect;
  final bool allowEmpty;

  /// The folder being filed, if it is one. It and everything below it are
  /// left out: choosing one of them would put the folder inside itself.
  final String? movingFolderId;

  const FolderSelectionDialog({
    super.key,
    required this.db,
    required this.selectedFolders,
    required this.onSelect,
    this.title = "Select Folders",
    this.allowEmpty = false,
    this.movingFolderId,
  });

  @override
  State<FolderSelectionDialog> createState() => _FolderSelectionDialogState();
}

class _FolderSelectionDialogState extends State<FolderSelectionDialog> {
  /// By id: a folder's other columns can change while it is selected.
  late final Map<String, Folder> _selected = {
    for (final folder in widget.selectedFolders) folder.id: folder,
  };
  List<Folder> _folders = [];
  String _searchQuery = "";
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_loadFolders());
  }

  Future<void> _loadFolders() async {
    final folders = await safeAwait<List<Folder>>(
      tag: "FolderSelectionDialog",
      operation: "load folders",
      action: () async {
        final moving = widget.movingFolderId;
        final excluded = moving == null
            ? const <String>{}
            : {
                moving,
                ...await widget.db.getDescendantFolderIds(folderId: moving),
              };
        final results = await widget.db.getAllFolders();
        return [
          for (final result in results)
            if (!excluded.contains(result.data.id)) result.data,
        ];
      },
    );
    if (!mounted) return;
    setState(() {
      _folders = folders ?? [];
      _isLoading = false;
    });
  }

  void _toggle(Folder folder, {required bool selected}) {
    setState(() {
      if (selected) {
        _selected[folder.id] = folder;
      } else if (widget.allowEmpty || _selected.length > 1) {
        _selected.remove(folder.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchQuery.toLowerCase();
    final shown =
        _folders.where((f) => f.title.toLowerCase().contains(query)).toList();

    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              autofocus: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: "Search folders...",
                border: OutlineInputBorder(),
              ),
              onChanged: (value) => setState(() => _searchQuery = value),
            ),
            const SizedBox(height: 16),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (shown.isEmpty)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  query.isEmpty
                      ? "No folders available"
                      : "No folders found matching '$_searchQuery'",
                ),
              )
            else
              Flexible(
                // Bounded list inside a min-height dialog column; shrinkWrap is
                // the correct sizing here, so the slivers suggestion doesn't apply.
                // ignore: avoid-shrink-wrap-in-lists
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: shown.length,
                  itemBuilder: (context, index) {
                    final folder = shown[index];
                    return CheckboxListTile(
                      title: Text(folder.title),
                      subtitle: folder.description.isNotEmpty
                          ? Text(
                              folder.description,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            )
                          : null,
                      value: _selected.containsKey(folder.id),
                      onChanged: (selected) =>
                          _toggle(folder, selected: selected ?? false),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Cancel"),
        ),
        MinorButton(
          label: "Done",
          onPressed: () {
            widget.onSelect(_selected.values.toList());
            Navigator.pop(context);
          },
        ),
      ],
    );
  }
}
