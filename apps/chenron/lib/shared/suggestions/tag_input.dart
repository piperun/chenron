import "package:chenron/shared/suggestions/filing_context.dart";
import "package:chenron/shared/suggestions/suggestion_field.dart";
import "package:chenron/utils/validation/tag_validator.dart";
import "package:chenron/shared/theme/theme_corners.dart";
import "package:database/features.dart";
import "package:material_ui/material_ui.dart";
import "package:vibe/vibe.dart";

/// How tags are offered in a [SuggestionField].
List<SuggestionOption<String>> tagOptions(
  Iterable<TagSuggestion> suggestions, {
  Set<String> exclude = const {},
}) =>
    [
      for (final tag in suggestions)
        if (!exclude.contains(tag.name))
          SuggestionOption(
            value: tag.name,
            label: tag.name,
            detail: tag.siteCount > 0
                ? "used on this site"
                : tag.folderCount > 0
                    ? "used in this folder"
                    : switch (tag.totalCount) {
                        0 => "unused",
                        1 => "1 use",
                        final n => "$n uses",
                      },
          ),
    ];

/// Text field, suggestions and removable chips for editing a set of tags.
///
/// Several tags can be entered at once, separated by commas. With [filing]
/// set, existing tags are suggested: a few as one-click chips, all of them
/// while typing.
class TagInput extends StatefulWidget {
  static const int _chipCount = 6;

  final Set<String> tags;
  final ValueChanged<String> onTagAdded;
  final ValueChanged<String> onTagRemoved;
  final FilingContext? filing;
  final String? labelText;
  final bool isDense;
  final String? keyPrefix;

  const TagInput({
    super.key,
    required this.tags,
    required this.onTagAdded,
    required this.onTagRemoved,
    this.filing,
    this.labelText,
    this.isDense = false,
    this.keyPrefix,
  });

  @override
  State<TagInput> createState() => _TagInputState();
}

class _TagInputState extends State<TagInput> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Key? _key(String name) =>
      widget.keyPrefix == null ? null : Key("${widget.keyPrefix}_$name");

  /// Adds everything in the field, or nothing if part of it is invalid.
  void _addTyped() {
    final parts = _controller.text
        .split(",")
        .map((s) => s.trim().toLowerCase())
        .where((s) => s.isNotEmpty)
        .toSet();

    for (final tag in parts) {
      final error = TagValidator.validateTag(tag) ??
          (widget.tags.contains(tag) ? "Tag '$tag' already exists" : null);
      if (error != null) {
        setState(() => _errorText = error);
        return;
      }
    }

    parts.forEach(widget.onTagAdded);
    _controller.clear();
    setState(() => _errorText = null);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SuggestionLoader<TagSuggestion>(
      filing: widget.filing,
      load: (db, filing) => db.getTagSuggestions(
        sites: filing.sites,
        folderIds: filing.folderIds,
      ),
      builder: (context, suggestions) {
        final options = tagOptions(suggestions, exclude: widget.tags);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: SuggestionField<String>(
                    key: _key("tag_input"),
                    controller: _controller,
                    focusNode: _focusNode,
                    options: options,
                    tokenFinder: commaSeparatedToken,
                    decoration: InputDecoration(
                      labelText: widget.labelText,
                      hintText: "tag1, tag2, tag3",
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.tag),
                      errorText: _errorText,
                      isDense: widget.isDense,
                    ),
                    onSelected: (_) => _addTyped(),
                    onSubmitted: (_) => _addTyped(),
                    onChanged: (_) {
                      if (_errorText != null) setState(() => _errorText = null);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                MinorButton(
                  key: _key("tag_add_button"),
                  label: "Add",
                  icon: Icons.add,
                  onPressed: () {
                    _addTyped();
                    _focusNode.requestFocus();
                  },
                ),
              ],
            ),
            SuggestedChips<String>(
              keyPrefix: "${widget.keyPrefix ?? "tags"}_tag_suggestion",
              labelPrefix: "#",
              options: options.take(TagInput._chipCount).toList(),
              onSelected: widget.onTagAdded,
            ),
            if (widget.tags.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final tag in widget.tags)
                    InputChip(
                      key: _key("tag_chip_$tag"),
                      label: Text("#$tag"),
                      onDeleted: () => widget.onTagRemoved(tag),
                      deleteIconColor: theme.colorScheme.onSecondaryContainer,
                      backgroundColor: theme.colorScheme.secondaryContainer,
                      labelStyle: TextStyle(
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: context.buttonRadius,
                        side: BorderSide(
                          color:
                              theme.colorScheme.secondary.withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}
