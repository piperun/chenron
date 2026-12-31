import "package:chenron/shared/section_card/section_card.dart";
import "package:chenron/shared/suggestions/filing_context.dart";
import "package:chenron/shared/suggestions/tag_input.dart";
import "package:material_ui/material_ui.dart";

class TagSection extends StatelessWidget {
  final String? title;
  final String? description;
  final Set<String> tags;
  final ValueChanged<String> onTagAdded;
  final ValueChanged<String> onTagRemoved;
  final String? keyPrefix;

  /// Ranks the suggested tags. Null for no suggestions.
  final FilingContext? filing;

  const TagSection({
    super.key,
    this.title,
    this.description,
    required this.tags,
    required this.onTagAdded,
    required this.onTagRemoved,
    this.keyPrefix,
    this.filing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return CardSection(
      title: Text(
        title ?? "Tags",
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      description: description != null
          ? Text(
              description!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          : null,
      sectionIcon: const Icon(Icons.sell),
      children: [
        TagInput(
          tags: tags,
          onTagAdded: onTagAdded,
          onTagRemoved: onTagRemoved,
          filing: filing,
          labelText: "Add tag",
          keyPrefix: keyPrefix,
        ),
      ],
    );
  }
}
