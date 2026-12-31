import "dart:async";
import "package:chenron/locator.dart";
import "package:chenron/shared/suggestions/filing_context.dart";
import "package:chenron/shared/suggestions/folder_input.dart";
import "package:chenron/utils/safe_async.dart";
import "package:database/database.dart";
import "package:database/features.dart";
import "package:material_ui/material_ui.dart";
import "package:signals/signals_flutter.dart";

/// Picks the folders something is filed in.
///
/// Unless [allowEmpty] or [readOnly] is set, starting without any
/// [initialFolders] selects the default folder and reports it. That choice is
/// only a fallback: the first folder the user picks replaces it.
class FolderPicker extends StatefulWidget {
  final void Function(List<Folder> selectedFolders) onFoldersSelected;
  final List<Folder>? initialFolders;
  final bool readOnly;
  final bool allowEmpty;

  /// Ranks the suggested folders.
  final FilingContext filing;

  /// See [FolderInput.movingFolderId].
  final String? movingFolderId;

  const FolderPicker({
    super.key,
    required this.onFoldersSelected,
    this.initialFolders,
    this.readOnly = false,
    this.allowEmpty = false,
    this.filing = const FilingContext(),
    this.movingFolderId,
  });

  @override
  State<FolderPicker> createState() => _FolderPickerState();
}

class _FolderPickerState extends State<FolderPicker> {
  List<Folder> _selected = [];
  bool _isLoading = false;

  /// Whether the selection is the fallback rather than anyone's choice.
  bool _isFallback = false;

  @override
  void initState() {
    super.initState();
    _selected = List.of(widget.initialFolders ?? const []);
    if (_selected.isEmpty && !widget.allowEmpty && !widget.readOnly) {
      _isLoading = true;
      unawaited(_selectDefaultFolder());
    }
  }

  Future<void> _selectDefaultFolder() async {
    final folder = await safeAwait<Folder?>(
      tag: "FolderPicker",
      operation: "load default folder",
      action: () async {
        final db =
            locator.get<Signal<AppDatabaseLifecycle>>().value.appDatabase;
        final id = await db.getDefaultFolderId();
        return id == null ? null : (await db.getFolder(folderId: id))?.data;
      },
      // This is a background auto-select; the user gets a UI snackbar
      // if they actually open the folder picker dialog and that load
      // fails. Logging the failure is enough here.
      showSnackBarOnError: false,
    );
    if (!mounted) return;
    setState(() => _isLoading = false);
    if (folder != null) {
      _select([folder]);
      _isFallback = true;
    }
  }

  void _select(List<Folder> folders) {
    _isFallback = false;
    setState(() => _selected = folders);
    widget.onFoldersSelected(List.of(folders));
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const SizedBox(
        height: 50,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Selected Folders",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        FolderInput(
          selected: _selected,
          filing: widget.filing,
          readOnly: widget.readOnly,
          allowEmpty: widget.allowEmpty,
          movingFolderId: widget.movingFolderId,
          onAdded: (folder) =>
              _select([if (!_isFallback) ..._selected, folder]),
          onRemoved: (folder) =>
              _select(_selected.where((f) => f.id != folder.id).toList()),
          onChosen: _select,
        ),
      ],
    );
  }
}
