import "package:material_ui/material_ui.dart";

class TextHighlighter {
  static const _matchStyle = TextStyle(fontWeight: FontWeight.bold);

  /// [text] in parts, with each match of [query] in bold.
  static List<TextSpan> highlight(String text, String query) {
    if (query.isEmpty) return [TextSpan(text: text)];

    final spans = <TextSpan>[];
    var lastMatchEnd = 0;
    for (final match in RegExp(
      RegExp.escape(query),
      caseSensitive: false,
    ).allMatches(text)) {
      if (match.start != lastMatchEnd) {
        spans.add(TextSpan(text: text.substring(lastMatchEnd, match.start)));
      }
      spans.add(TextSpan(text: match.group(0), style: _matchStyle));
      lastMatchEnd = match.end;
    }
    if (lastMatchEnd != text.length) {
      spans.add(TextSpan(text: text.substring(lastMatchEnd)));
    }
    return spans;
  }
}
