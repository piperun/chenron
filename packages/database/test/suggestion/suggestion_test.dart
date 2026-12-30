import "package:chenron_mockups/chenron_mockups.dart";
import "package:database/database.dart";
import "package:database/features.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  setUpAll(() {
    installFakePathProvider();
    installTestLogger();
  });

  late AppDatabase database;

  setUp(() {
    database = AppDatabase(databaseName: "test_suggestions", debugMode: true);
  });

  tearDown(() async {
    await database.delete(database.metadataRecords).go();
    await database.delete(database.items).go();
    await database.delete(database.links).go();
    await database.delete(database.tags).go();
    await database.delete(database.folders).go();
    await database.close();
  });

  Future<String> addFolder(String title, {List<String> tags = const []}) async {
    final result = await database.createFolder(
      folderInfo: FolderDraft(title: title, description: ""),
      tags: _tags(tags),
    );
    return result.folderId;
  }

  Future<void> addLink(
    String url, {
    List<String> tags = const [],
    List<String> folders = const [],
  }) async {
    final link = await database.createLink(link: url, tags: _tags(tags));
    for (final folderId in folders) {
      await database.addItemToFolder(
        folderId: folderId,
        itemId: link.linkId,
        type: FolderItemType.link,
      );
    }
  }

  Future<List<String>> tagNames({
    Set<String> sites = const {},
    Set<String> folderIds = const {},
  }) async {
    final found = await database.getTagSuggestions(
      sites: sites,
      folderIds: folderIds,
    );
    return found.map((s) => s.name).toList();
  }

  group("suggestionSiteOf", () {
    test("lowercases the host and drops www.", () {
      expect(suggestionSiteOf("https://WWW.GitHub.com/a"), "github.com");
      expect(suggestionSiteOf(" http://a.b.dev:8080/x?y#z "), "a.b.dev");
    });

    test("is null while there is no host", () {
      expect(suggestionSiteOf(""), isNull);
      expect(suggestionSiteOf("https://"), isNull);
      expect(suggestionSiteOf("github"), isNull);
      expect(suggestionSiteOf("http://[broken"), isNull);
    });
  });

  group("getTagSuggestions", () {
    test("is empty without tags", () async {
      expect(await database.getTagSuggestions(), isEmpty);
    });

    test("ranks by overall use when nothing is known about the item",
        () async {
      await addLink("https://one.example", tags: ["rare", "common"]);
      await addLink("https://two.example", tags: ["common"]);
      await database.addTag("unused");

      expect(await tagNames(), ["common", "rare", "unused"]);
    });

    test("puts tags from the same site first", () async {
      await addLink("https://one.example", tags: ["common"]);
      await addLink("https://two.example", tags: ["common"]);
      await addLink("https://github.com/a/b", tags: ["code"]);

      expect(await tagNames(sites: {"github.com"}), ["code", "common"]);
    });

    test("then tags from the chosen folders, including the folder's own",
        () async {
      final folder = await addFolder("Cooking", tags: ["food"]);
      await addLink("https://a.example", tags: ["common"]);
      await addLink("https://b.example", tags: ["common"]);
      await addLink("https://c.example", tags: ["baking"], folders: [folder]);

      final names = await tagNames(folderIds: {folder});

      expect(names.take(2), unorderedEquals(["baking", "food"]));
      expect(names.last, "common");
    });

    test("reports why each tag was ranked", () async {
      final folder = await addFolder("Projects");
      await addLink("https://github.com/a", tags: ["code"], folders: [folder]);
      await addLink("https://github.com/b", tags: ["code"]);
      await addLink("https://other.example", tags: ["code"]);

      final code = (await database.getTagSuggestions(
        sites: {"github.com"},
        folderIds: {folder},
      ))
          .single;

      expect(code.siteCount, 2);
      expect(code.folderCount, 1);
      expect(code.totalCount, 3);
    });

    test("matches the site exactly, however the URL is written", () async {
      for (final url in [
        "https://github.com",
        "http://www.github.com/a",
        "https://GitHub.com?tab=stars",
        "https://github.com:443/b",
        "https://github.com#readme",
      ]) {
        await addLink(url, tags: ["match"]);
      }
      for (final url in [
        "https://gist.github.com/a",
        "https://github.community/a",
        "https://notgithub.com/a",
        "https://web.archive.org/web/https://github.com/a",
      ]) {
        await addLink(url, tags: ["other"]);
      }

      final found = await database.getTagSuggestions(sites: {"github.com"});

      expect({for (final s in found) s.name: s.siteCount},
          {"match": 5, "other": 0});
    });
  });

  group("getFolderSuggestions", () {
    test("puts folders holding links from the same site first", () async {
      final big = await addFolder("Everything");
      final code = await addFolder("Coding");
      await addLink("https://a.example", folders: [big]);
      await addLink("https://b.example", folders: [big]);
      await addLink("https://github.com/a", folders: [code]);

      final ranked =
          await database.getFolderSuggestions(sites: {"github.com"});

      expect(ranked.map((s) => s.folder.id), [code, big]);
      expect(ranked.first.siteCount, 1);
      expect(ranked.last.totalCount, 2);
    });

    test("falls back to the fullest folder, then the title", () async {
      final zebra = await addFolder("Zebras");
      final apple = await addFolder("Apples");
      final full = await addFolder("Middle");
      await addLink("https://a.example", folders: [full]);

      final ranked = await database.getFolderSuggestions();

      expect(ranked.map((s) => s.folder.id), [full, apple, zebra]);
    });

    test("returns the complete folder row", () async {
      final id = await addFolder("Coding");

      final suggested = (await database.getFolderSuggestions()).single.folder;

      expect(suggested, (await database.getFolder(folderId: id))!.data);
    });
  });
}

List<Metadata> _tags(List<String> names) => [
      for (final name in names)
        Metadata(value: name, type: MetadataTypeEnum.tag),
    ];
