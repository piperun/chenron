import "package:chenron/features/shell/models/folder_tree.dart";
import "package:database/database.dart";
import "package:flutter_test/flutter_test.dart";
import "package:forrest/forrest.dart";

Folder _folder(String id, [String? title]) => Folder(
      id: id,
      title: title ?? id,
      description: "",
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

/// The tree as text: `a(b c(d))`.
String _describe(List<TreeNode<FolderPath>> nodes) => nodes
    .map((node) => node.children.isEmpty
        ? node.label
        : "${node.label}(${_describe(node.children)})")
    .join(" ");

String _tree(
  String ids,
  Map<String, List<String>> subfolderIds, {
  String filter = "",
}) =>
    _describe(buildFolderTree(
      folders: ids.split(" ").map(_folder).toList(),
      subfolderIds: subfolderIds,
      filter: filter,
    ));

void main() {
  group("buildFolderTree", () {
    test("puts folders below the folders they are in", () {
      expect(
        _tree("a b c d e", {
          "a": ["b", "c"],
          "c": ["d"],
        }),
        "a(b c(d)) e",
      );
    });

    test("shows a folder in every folder it is in", () {
      final roots = buildFolderTree(
        folders: [_folder("a"), _folder("b"), _folder("c"), _folder("d")],
        subfolderIds: {
          "a": ["c"],
          "b": ["c"],
          "c": ["d"],
        },
      );

      expect(_describe(roots), "a(c(d)) b(c(d))");
      final places = [for (final root in roots) root.children.single.value];
      expect(places.map((path) => path.folderId), ["c", "c"]);
      expect(places.toSet(), hasLength(2));
      expect(places.map((path) => path.depth), [1, 1]);
    });

    test("ends where folders contain each other", () {
      expect(
        _tree("a b c", {
          "a": ["b"],
          "b": ["a", "c"],
        }),
        "a(b(c))",
      );
      expect(
        _tree("a b", {
          "a": ["a", "b"],
        }),
        "a(b)",
      );
    });

    test("ignores folders that don't exist", () {
      expect(
        _tree("a b", {
          "a": ["gone"],
          "gone": ["b"],
        }),
        "a b",
      );
    });

    test("keeps what matches a filter and the way to it", () {
      const subfolderIds = {
        "code": ["dart", "rust"],
        "dart": ["flutter"],
      };
      const ids = "code dart rust flutter travel";
      expect(_tree(ids, subfolderIds, filter: "FLUT "), "code(dart(flutter))");
      expect(_tree(ids, subfolderIds, filter: "r"),
          "code(dart(flutter) rust) travel");
      expect(_tree(ids, subfolderIds, filter: "code"), "code");
      expect(_tree(ids, subfolderIds, filter: "nothing"), "");
    });

    test("stays small when many folders all contain each other", () {
      final ids = List.generate(40, (i) => "f$i");
      final roots = buildFolderTree(
        folders: ids.map(_folder).toList(),
        subfolderIds: {for (final id in ids) id: ids},
      );

      int count(List<TreeNode<FolderPath>> nodes) =>
          nodes.fold(0, (total, node) => total + 1 + count(node.children));
      expect(count(roots), lessThan(10000));
    });

    test("describes what is in a folder", () {
      final roots = buildFolderTree(
        folders: [_folder("a"), _folder("b")],
        subfolderIds: const {},
        counts: {
          "a": {
            FolderItemType.link: 3,
            FolderItemType.document: 0,
            FolderItemType.folder: 1,
          },
          "b": {FolderItemType.link: 0},
        },
      );
      expect(roots.map((node) => node.detail), ["3 links, 1 folder", null]);
    });
  });

  test("branchesOf names every place with folders below it", () {
    final roots = buildFolderTree(
      folders: [_folder("a"), _folder("b"), _folder("c"), _folder("d")],
      subfolderIds: {
        "a": ["b"],
        "b": ["c"],
      },
    );
    expect(branchesOf(roots).map((path) => path.folderId), ["a", "b"]);
  });
}
