import "package:chenron/components/TextBase/editable_code_field.dart";
import "package:chenron/features/create/link/models/validation_result.dart";
import "package:chenron/features/create/link/widgets/validation_error_panel.dart";
import "package:chenron/shared/suggestions/suggestion_field.dart";
import "package:flutter/material.dart";

class SingleInput extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onAdd;
  final String? errorText;
  final String? keyPrefix;

  /// Offered while typing inline tags.
  final List<SuggestionOption<String>> tagOptions;
  final bool autofocus;

  const SingleInput({
    super.key,
    required this.controller,
    required this.onAdd,
    this.errorText,
    this.keyPrefix,
    this.tagOptions = const [],
    this.autofocus = false,
  });

  /// The inline tag at the caret: anything after ` #`, or a word in the list
  /// after `|`. The formats are those of UrlParserService.
  static TextRange? _inlineTag(TextEditingValue value) {
    if (!value.selection.isValid) return null;
    final before = value.text.substring(0, value.selection.end);
    final typed = (RegExp(r"\s#(\w*)$").firstMatch(before) ??
            RegExp(r"\|.*?(\w+)$").firstMatch(before))
        ?.group(1);
    if (typed == null) return null;
    final rest = RegExp(r"^\w*").stringMatch(
      value.text.substring(value.selection.end),
    )!;
    return TextRange(
      start: before.length - typed.length,
      end: before.length + rest.length,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const ValueKey("single"),
      children: [
        Expanded(
          child: SuggestionField<String>(
            key: keyPrefix != null
                ? Key("${keyPrefix}_single_url_field")
                : null,
            controller: controller,
            autofocus: autofocus,
            options: tagOptions,
            tokenFinder: _inlineTag,
            openOnEmptyToken: true,
            completionSuffix: " ",
            // The tag is part of the line now; Enter adds it with the link.
            onSelected: (_) {},
            onSubmitted: (_) => onAdd(),
            decoration: InputDecoration(
              labelText: "URL",
              hintText: "https://example.com | tag1, tag2",
              border: const OutlineInputBorder(),
              prefixIcon: const Icon(Icons.link),
              errorText: errorText,
            ),
          ),
        ),
        const SizedBox(width: 12),
        FilledButton.icon(
          key: keyPrefix != null
              ? Key("${keyPrefix}_add_button")
              : const Key("single_add_button"),
          onPressed: onAdd,
          icon: const Icon(Icons.add, size: 18),
          label: const Text("Add"),
        ),
      ],
    );
  }
}

class BulkInput extends StatelessWidget {
  final GlobalKey<EditableCodeFieldState> fieldKey;
  final BulkValidationResult? validationResult;
  final VoidCallback onAdd;
  final VoidCallback onClear;
  final VoidCallback? onDismissErrors;

  const BulkInput({
    super.key,
    required this.fieldKey,
    this.validationResult,
    required this.onAdd,
    required this.onClear,
    this.onDismissErrors,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          "URLs (one per line)",
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 8),
        EditableCodeField(
          key: fieldKey,
          validationResult: validationResult,
          maxLines: 8,
        ),
        // Error panel
        if (validationResult != null && validationResult!.hasErrors)
          ValidationErrorPanel(
            validationResult: validationResult!,
            onDismiss: onDismissErrors,
          ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              key: const Key("bulk_clear_button"),
              onPressed: onClear,
              child: const Text("Clear"),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              key: const Key("bulk_add_button"),
              onPressed: onAdd,
              icon: const Icon(Icons.upload, size: 18),
              label: const Text("Add"),
            ),
          ],
        ),
      ],
    );
  }
}
