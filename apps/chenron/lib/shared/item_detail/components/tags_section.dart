import "package:material_ui/material_ui.dart";
import "package:database/database.dart";

import "package:chenron/shared/suggestions/filing_context.dart";
import "package:chenron/shared/suggestions/tag_input.dart";
import "package:chenron/shared/theme/theme_corners.dart";

class TagsSection extends StatelessWidget {
  final List<Tag> tags;
  final bool isEditing;

  /// Called with the name of the new tag.
  final ValueChanged<String> onTagAdded;

  /// Called with the id of the removed tag.
  final ValueChanged<String> onTagRemoved;

  /// Ranks the suggested tags. Null for no suggestions.
  final FilingContext? filing;

  const TagsSection({
    super.key,
    required this.tags,
    required this.isEditing,
    required this.onTagAdded,
    required this.onTagRemoved,
    this.filing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final idsByName = {for (final tag in tags) tag.name: tag.id};

    return InfoSection(
      title: "Tags",
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isEditing) ...[
            TagInput(
              tags: idsByName.keys.toSet(),
              onTagAdded: onTagAdded,
              onTagRemoved: (name) => onTagRemoved(idsByName[name]!),
              filing: filing,
              isDense: true,
              keyPrefix: "item_detail",
            ),
            if (tags.isEmpty) const SizedBox(height: 12),
          ],
          if (tags.isEmpty)
            Text(
              "No tags",
              style: TextStyle(
                fontSize: 13,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                fontStyle: FontStyle.italic,
              ),
            )
          else if (!isEditing)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: tags.map((tag) => ReadOnlyTagChip(tag: tag)).toList(),
            ),
        ],
      ),
    );
  }
}

class ReadOnlyTagChip extends StatelessWidget {
  final Tag tag;

  const ReadOnlyTagChip({super.key, required this.tag});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final Color baseColor =
        tag.color != null ? Color(tag.color!) : colorScheme.secondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: baseColor.withValues(alpha: 0.1),
        borderRadius: context.buttonRadius,
        border: Border.all(color: baseColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.tag, size: 12, color: baseColor),
          const SizedBox(width: 4),
          Text(
            tag.name,
            style: TextStyle(
              fontSize: 11,
              color: baseColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class InfoSection extends StatelessWidget {
  final String title;
  final Widget child;

  const InfoSection({
    super.key,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}
