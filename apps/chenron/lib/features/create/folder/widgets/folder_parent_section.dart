import "package:chenron/shared/section_card/section_card.dart";
import "package:chenron/shared/suggestions/folder_input.dart";
import "package:database/database.dart";
import "package:material_ui/material_ui.dart";

class FolderParentSection extends StatelessWidget {
  final List<Folder> selectedFolders;
  final ValueChanged<List<Folder>> onFoldersChanged;
  final String? currentFolderId;

  const FolderParentSection({
    super.key,
    required this.selectedFolders,
    required this.onFoldersChanged,
    this.currentFolderId,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return CardSection(
      sectionIcon: const Icon(Icons.folder),
      title: Text(
        "Parent Folders",
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      description: Text(
        "Add this folder to existing folders (optional)",
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      children: [
        FolderInput(
          selected: selectedFolders,
          allowEmpty: true,
          movingFolderId: currentFolderId,
          dialogTitle: "Select Parent Folders",
          keyPrefix: "parent",
          onAdded: (folder) => onFoldersChanged([...selectedFolders, folder]),
          onRemoved: (folder) => onFoldersChanged(
            selectedFolders.where((f) => f.id != folder.id).toList(),
          ),
          onChosen: onFoldersChanged,
        ),
      ],
    );
  }
}
