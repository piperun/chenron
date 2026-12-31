import "package:database/database.dart";
import "package:forrest/forrest.dart";

/// A place in the folder tree: the ids of the folders on the way there.
///
/// A folder can be in several folders and then is in the tree several times,
/// so its id alone doesn't tell the places apart.
extension type const FolderPath._(String _ids) implements Object {
  const FolderPath.root(String id) : this._(id);

  FolderPath operator /(String id) => FolderPath._("$_ids/$id");

  List<String> get ids => _ids.split("/");

  String get folderId => ids.last;

  /// How many folders it is in.
  int get depth => ids.length - 1;
}

/// How many rows a tree may have before a folder that is in several places
/// lists its contents only in the first one.
///
/// Folders that contain each other could fill a tree without end otherwise.
const _maxRows = 5000;

/// The folders as a tree, where a folder is below each folder it is in.
///
/// With a [filter], only folders with it in their title are left, and those
/// on the way to one.
List<TreeNode<FolderPath>> buildFolderTree({
  required List<Folder> folders,
  required Map<String, List<String>> subfolderIds,
  Map<String, Map<FolderItemType, int>> counts = const {},
  String filter = "",
}) {
  final foldersById = {for (final folder in folders) folder.id: folder};
  final nestedIds = {
    for (final MapEntry(key: id, value: children) in subfolderIds.entries)
      if (foldersById.containsKey(id)) ...children.where((c) => c != id),
  };
  final needle = filter.trim().toLowerCase();
  final placedIds = <String>{};
  var rows = 0;

  TreeNode<FolderPath>? build(Folder folder, FolderPath path) {
    final isFirstPlace = placedIds.add(folder.id);
    rows++;
    final idsAbove = path.ids.toSet();
    final children = [
      if (isFirstPlace || rows < _maxRows)
        for (final id in subfolderIds[folder.id] ?? const <String>[])
          if (foldersById[id] case final child? when !idsAbove.contains(id))
            build(child, path / id),
    ].nonNulls.toList();
    if (children.isEmpty && !folder.title.toLowerCase().contains(needle)) {
      return null;
    }
    return TreeNode(
      value: path,
      label: folder.title,
      detail: _describeCounts(counts[folder.id] ?? const {}),
      children: children,
    );
  }

  return [
    for (final folder in folders)
      if (!nestedIds.contains(folder.id))
        build(folder, FolderPath.root(folder.id)),
    // Folders that are only in each other have no place yet.
    for (final folder in folders)
      if (!placedIds.contains(folder.id))
        build(folder, FolderPath.root(folder.id)),
  ].nonNulls.toList();
}

/// The places in [nodes] with folders below them.
Iterable<FolderPath> branchesOf(Iterable<TreeNode<FolderPath>> nodes) sync* {
  for (final node in nodes) {
    if (node.children.isEmpty) continue;
    yield node.value;
    yield* branchesOf(node.children);
  }
}

String? _describeCounts(Map<FolderItemType, int> counts) {
  final parts = [
    for (final type in FolderItemType.values)
      if (counts[type] case final count? when count > 0)
        "$count ${type.name}${count == 1 ? "" : "s"}",
  ];
  return parts.isEmpty ? null : parts.join(", ");
}
