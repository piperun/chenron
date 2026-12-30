import "package:database/database.dart";
import "package:drift/drift.dart";

/// A tag offered while filing something, with the reasons it ranks where it
/// does. Counts are numbers of tagged items.
class TagSuggestion {
  final String name;
  final int? color;

  /// Links on one of the requested sites that carry this tag.
  final int siteCount;

  /// Items in one of the requested folders (or the folders themselves) that
  /// carry this tag.
  final int folderCount;

  /// Everything that carries this tag.
  final int totalCount;

  const TagSuggestion({
    required this.name,
    required this.color,
    required this.siteCount,
    required this.folderCount,
    required this.totalCount,
  });
}

/// A folder offered while filing something.
class FolderSuggestion {
  final Folder folder;

  /// Links on one of the requested sites that already live in this folder.
  final int siteCount;

  /// Everything in this folder.
  final int totalCount;

  const FolderSuggestion({
    required this.folder,
    required this.siteCount,
    required this.totalCount,
  });
}

/// The site a URL belongs to, in the form the suggestion queries compare:
/// lowercase host without a leading `www.`. Null when [url] has no host yet,
/// e.g. because it is still being typed.
String? suggestionSiteOf(String url) {
  final host = Uri.tryParse(url.trim())?.host.toLowerCase() ?? "";
  if (host.isEmpty) return null;
  return host.startsWith("www.") ? host.substring(4) : host;
}

extension SuggestionReadExtensions on AppDatabase {
  /// Every tag, best guess first: tags already used on links from [sites],
  /// then tags used inside [folderIds], then the most used ones overall.
  ///
  /// [sites] are values from [suggestionSiteOf].
  Future<List<TagSuggestion>> getTagSuggestions({
    Set<String> sites = const {},
    Set<String> folderIds = const {},
  }) async {
    final folderParams = _placeholders(folderIds.length);
    final rows = await customSelect(
      """
WITH site_links AS (${_siteLinks(sites.length)}),
folder_items AS (
  SELECT item_id AS id FROM items WHERE folder_id IN ($folderParams)
  UNION
  SELECT id FROM folders WHERE id IN ($folderParams)
)
SELECT
  t.name AS name,
  t.color AS color,
  COUNT(mr.id) AS total_count,
  COALESCE(SUM(mr.item_id IN (SELECT id FROM site_links)), 0) AS site_count,
  COALESCE(SUM(mr.item_id IN (SELECT id FROM folder_items)), 0) AS folder_count
FROM tags t
LEFT JOIN metadata_records mr
  ON mr.metadata_id = t.id AND mr.type_id = ${MetadataTypeEnum.tag.index}
GROUP BY t.id
ORDER BY site_count DESC, folder_count DESC, total_count DESC, t.name
""",
      variables: [
        for (final site in sites) Variable<String>(site),
        for (final id in folderIds) Variable<String>(id),
        for (final id in folderIds) Variable<String>(id),
      ],
      readsFrom: {tags, metadataRecords, links, items, folders},
    ).get();

    return [
      for (final row in rows)
        TagSuggestion(
          name: row.read<String>("name"),
          color: row.readNullable<int>("color"),
          siteCount: row.read<int>("site_count"),
          folderCount: row.read<int>("folder_count"),
          totalCount: row.read<int>("total_count"),
        ),
    ];
  }

  /// Every folder, best guess first: folders that already hold links from
  /// [sites], then the fullest ones.
  ///
  /// [sites] are values from [suggestionSiteOf].
  Future<List<FolderSuggestion>> getFolderSuggestions({
    Set<String> sites = const {},
  }) async {
    final rows = await customSelect(
      """
WITH site_links AS (${_siteLinks(sites.length)})
SELECT
  f.*,
  COUNT(i.id) AS total_count,
  COALESCE(SUM(i.item_id IN (SELECT id FROM site_links)), 0) AS site_count
FROM folders f
LEFT JOIN items i ON i.folder_id = f.id
GROUP BY f.id
ORDER BY site_count DESC, total_count DESC, f.title, f.id
""",
      variables: [for (final site in sites) Variable<String>(site)],
      readsFrom: {folders, items, links},
    ).get();

    return [
      for (final row in rows)
        FolderSuggestion(
          folder: folders.map(row.data),
          siteCount: row.read<int>("site_count"),
          totalCount: row.read<int>("total_count"),
        ),
    ];
  }
}

String _placeholders(int count) => List.filled(count, "?").join(", ");

/// Ids of the links on the sites bound to the next [siteCount] variables.
///
/// The site is cut out of the path rather than matched with LIKE, so
/// `github.com` matches neither `gist.github.com` nor an archived
/// `https://web.archive.org/web/https://github.com/…`.
String _siteLinks(int siteCount) => """
  SELECT id FROM (
    SELECT id, substr(rest, 1, min(
      instr(rest || '/', '/'),
      instr(rest || '?', '?'),
      instr(rest || '#', '#'),
      instr(rest || ':', ':')
    ) - 1) AS site
    FROM (
      SELECT id, CASE WHEN tail LIKE 'www.%' THEN substr(tail, 5) ELSE tail END
        AS rest
      FROM (
        SELECT id, lower(substr(path, instr(path, '://') + 3)) AS tail
        FROM links
        WHERE instr(path, '://') > 0
      )
    )
  )
  WHERE site IN (${_placeholders(siteCount)})
""";
