import "dart:math" as math;

import "package:flutter/material.dart";
import "package:flutter/services.dart";

/// One entry a [SuggestionField] can offer.
@immutable
class SuggestionOption<T> {
  final T value;

  /// What is matched against the typed text, and what completes it.
  final String label;

  /// Muted text at the end of the row, e.g. why this is suggested.
  final String? detail;

  const SuggestionOption({
    required this.value,
    required this.label,
    this.detail,
  });
}

/// Finds the part of the text that is being completed. Returning null means
/// nothing at the caret can be completed.
typedef SuggestionTokenFinder = TextRange? Function(TextEditingValue value);

/// The whole text is one token.
TextRange? wholeTextToken(TextEditingValue value) =>
    TextRange(start: 0, end: value.text.length);

/// The comma-separated part the caret is in, without surrounding spaces.
TextRange? commaSeparatedToken(TextEditingValue value) {
  final text = value.text;
  final caret = value.selection.isValid ? value.selection.end : text.length;
  var start = caret == 0 ? 0 : text.lastIndexOf(",", caret - 1) + 1;
  var end = text.indexOf(",", caret);
  if (end == -1) end = text.length;
  while (start < end && text[start] == " ") {
    start++;
  }
  while (end > start && text[end - 1] == " ") {
    end--;
  }
  return TextRange(start: start, end: end);
}

/// A text field that offers matching [options] while the user types.
///
/// The keyboard never has to be left: ↑/↓ move through the matches, Tab takes
/// the highlighted (or else the first) one, Esc closes the list. Enter takes
/// the highlighted match if there is one and otherwise submits the text as
/// typed, so new values can still be entered. Focus stays in the field
/// afterwards, ready for the next value.
///
/// [options] are offered in the given order, except that matches at the start
/// of a label come before matches further in.
class SuggestionField<T> extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final InputDecoration decoration;
  final List<SuggestionOption<T>> options;

  /// Called once the chosen label has been written into [controller].
  final ValueChanged<T> onSelected;

  /// Called when the user presses Enter without having chosen a match.
  final ValueChanged<String> onSubmitted;
  final ValueChanged<String>? onChanged;

  final SuggestionTokenFinder tokenFinder;

  /// Written after a chosen label.
  final String completionSuffix;

  /// Whether to open for a token without any text in it yet. Otherwise that
  /// takes a press of ↓.
  final bool openOnEmptyToken;

  /// Whether the first match starts out highlighted, so that Enter takes it.
  /// For fields that only accept existing values.
  final bool highlightFirst;

  final bool autofocus;
  final int maxOptions;

  const SuggestionField({
    super.key,
    required this.controller,
    required this.options,
    required this.onSelected,
    required this.onSubmitted,
    this.focusNode,
    this.decoration = const InputDecoration(),
    this.onChanged,
    this.tokenFinder = wholeTextToken,
    this.completionSuffix = "",
    this.openOnEmptyToken = false,
    this.highlightFirst = false,
    this.autofocus = false,
    this.maxOptions = 8,
  });

  @override
  State<SuggestionField<T>> createState() => _SuggestionFieldState<T>();
}

class _SuggestionFieldState<T> extends State<SuggestionField<T>> {
  static const double _rowHeight = 40;

  /// Keeps the details near the labels under a wide field.
  static const double _maxWidth = 480;

  final OverlayPortalController _portal = OverlayPortalController();
  final ScrollController _scrollController = ScrollController();
  FocusNode? _ownFocusNode;

  List<SuggestionOption<T>> _matches = const [];
  String? _query;
  int _highlighted = -1;

  /// The highlight as last drawn; [_highlighted] is reset without a redraw.
  int _shownHighlight = -1;
  late String _lastText;

  /// Closed with Esc; stays closed until the text changes.
  bool _isDismissed = false;

  /// Opened with ↓ although there is no text to match yet.
  bool _isRequested = false;

  FocusNode get _focusNode =>
      widget.focusNode ?? (_ownFocusNode ??= FocusNode());

  bool get _isOpen => _matches.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _lastText = widget.controller.text;
    widget.controller.addListener(_onEdited);
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(SuggestionField<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onEdited);
      widget.controller.addListener(_onEdited);
      _lastText = widget.controller.text;
    }
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownFocusNode)?.removeListener(_onFocusChanged);
      _focusNode.addListener(_onFocusChanged);
    }
    // The overlay can't be shown or hidden while building.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _update();
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onEdited);
    _focusNode.removeListener(_onFocusChanged);
    _ownFocusNode?.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onEdited() {
    final text = widget.controller.text;
    if (text != _lastText) {
      _lastText = text;
      _isDismissed = false;
      _isRequested = false;
      _highlighted = -1;
    }
    _update();
  }

  void _onFocusChanged() {
    if (!_focusNode.hasFocus) _isRequested = false;
    _update();
  }

  /// Brings the list in line with the text, the focus and the options.
  void _update() {
    final query = _currentQuery();
    final matches = query == null ? <SuggestionOption<T>>[] : _match(query);
    final highlighted = matches.isEmpty
        ? -1
        : _highlighted.clamp(
            widget.highlightFirst || _isRequested ? 0 : -1,
            matches.length - 1,
          );
    if (query == _query &&
        highlighted == _shownHighlight &&
        _sameOptions(matches, _matches)) {
      return;
    }

    setState(() {
      _query = query;
      _matches = matches;
      _highlighted = highlighted;
      _shownHighlight = highlighted;
    });
    if (_isOpen != _portal.isShowing) _portal.toggle();
  }

  bool _sameOptions(
          List<SuggestionOption<T>> a, List<SuggestionOption<T>> b) =>
      a.length == b.length &&
      Iterable<int>.generate(a.length).every((i) =>
          a[i].value == b[i].value &&
          a[i].label == b[i].label &&
          a[i].detail == b[i].detail);

  /// The text to match, or null while the list has to stay closed.
  String? _currentQuery() {
    if (!_focusNode.hasFocus || _isDismissed) return null;
    final token = widget.tokenFinder(widget.controller.value);
    if (token == null) return null;
    final query = token.textInside(widget.controller.text).toLowerCase();
    return query.isEmpty && !widget.openOnEmptyToken && !_isRequested
        ? null
        : query;
  }

  List<SuggestionOption<T>> _match(String query) {
    final atStart = <SuggestionOption<T>>[];
    final inside = <SuggestionOption<T>>[];
    for (final option in widget.options) {
      final index = option.label.toLowerCase().indexOf(query);
      if (index == 0) {
        atStart.add(option);
        if (atStart.length == widget.maxOptions) break;
      } else if (index > 0) {
        inside.add(option);
      }
    }
    return [...atStart, ...inside].take(widget.maxOptions).toList();
  }

  void _highlight(int index) {
    setState(() => _highlighted = _shownHighlight = index);
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    final top = index * _rowHeight;
    _scrollController.jumpTo(
      position.pixels
          .clamp(top + _rowHeight - position.viewportDimension, top)
          .clamp(position.minScrollExtent, position.maxScrollExtent),
    );
  }

  void _select(SuggestionOption<T> option) {
    final value = widget.controller.value;
    final token = widget.tokenFinder(value) ?? wholeTextToken(value)!;
    final completed = "${option.label}${widget.completionSuffix}";
    widget.controller.value = TextEditingValue(
      text: token.textBefore(value.text) +
          completed +
          token.textAfter(value.text),
      selection:
          TextSelection.collapsed(offset: token.start + completed.length),
    );
    _dismiss();
    _focusNode.requestFocus();
    widget.onSelected(option.value);
  }

  void _dismiss() {
    _isDismissed = true;
    _isRequested = false;
    _update();
  }

  void _submit(String text) {
    if (_isOpen && _highlighted >= 0) {
      _select(_matches[_highlighted]);
    } else {
      widget.onSubmitted(text);
    }
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    final composing = widget.controller.value.composing;
    if (event is KeyUpEvent ||
        keyboard.isShiftPressed ||
        keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed ||
        // The keys belong to the input method until it is done.
        (composing.isValid && !composing.isCollapsed)) {
      return KeyEventResult.ignored;
    }

    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowDown when _isOpen:
        _highlight((_highlighted + 1) % _matches.length);
      case LogicalKeyboardKey.arrowDown:
        _isDismissed = false;
        _isRequested = true;
        _update();
        if (!_isOpen) {
          _isRequested = false;
          return KeyEventResult.ignored;
        }
      case LogicalKeyboardKey.arrowUp when _isOpen:
        _highlight(_highlighted <= 0 ? _matches.length - 1 : _highlighted - 1);
      case LogicalKeyboardKey.tab when _isOpen:
        _select(_matches[math.max(_highlighted, 0)]);
      case LogicalKeyboardKey.escape when _isOpen:
        _dismiss();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return OverlayPortal.overlayChildLayoutBuilder(
      controller: _portal,
      overlayChildBuilder: _buildList,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: _onKeyEvent,
        child: TextField(
          controller: widget.controller,
          focusNode: _focusNode,
          autofocus: widget.autofocus,
          decoration: widget.decoration,
          onChanged: widget.onChanged,
          // Replaces the default, which gives up focus on Enter.
          onEditingComplete: widget.controller.clearComposing,
          onSubmitted: _submit,
        ),
      ),
    );
  }

  Widget _buildList(BuildContext context, OverlayChildLayoutInfo layout) {
    if (!_isOpen || layout.childPaintTransform.determinant() == 0) {
      return const SizedBox.shrink();
    }

    const gap = 4.0;
    const hintHeight = 28.0;
    final field = MatrixUtils.transformRect(
      layout.childPaintTransform,
      Offset.zero & layout.childSize,
    );
    final insets = MediaQuery.viewInsetsOf(context);
    final below =
        layout.overlaySize.height - insets.bottom - field.bottom - 2 * gap;
    final above = field.top - 2 * gap;
    final wanted = _matches.length * _rowHeight + hintHeight + 2;
    final opensUp = below < wanted && above > below;
    final height =
        math.min(wanted, math.max(opensUp ? above : below, _rowHeight));

    return Positioned(
      left: field.left,
      width: math.min(field.width, _maxWidth),
      top: opensUp ? field.top - gap - height : field.bottom + gap,
      height: height,
      // Counts as part of the field, so clicking a row doesn't unfocus it.
      child: TextFieldTapRegion(
        child: ExcludeFocus(
          child: _SuggestionList<T>(
            options: _matches,
            query: _query ?? "",
            highlighted: _highlighted,
            rowHeight: _rowHeight,
            hintHeight: height < 2 * _rowHeight ? 0 : hintHeight,
            scrollController: _scrollController,
            onSelected: _select,
          ),
        ),
      ),
    );
  }
}

class _SuggestionList<T> extends StatelessWidget {
  final List<SuggestionOption<T>> options;
  final String query;
  final int highlighted;
  final double rowHeight;
  final double hintHeight;
  final ScrollController scrollController;
  final ValueChanged<SuggestionOption<T>> onSelected;

  const _SuggestionList({
    required this.options,
    required this.query,
    required this.highlighted,
    required this.rowHeight,
    required this.hintHeight,
    required this.scrollController,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted =
        theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);

    // The theme decides how round surfaces are.
    final cardShape = theme.cardTheme.shape;
    final shape = cardShape is OutlinedBorder
        ? cardShape
        : RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));

    return Material(
      elevation: 8,
      color: colors.surface,
      shape: shape.copyWith(
        side: BorderSide(color: colors.outline.withValues(alpha: 0.4)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: scrollController,
              padding: EdgeInsets.zero,
              itemExtent: rowHeight,
              itemCount: options.length,
              itemBuilder: (context, index) {
                final option = options[index];
                final isHighlighted = index == highlighted;
                final textColor =
                    isHighlighted ? colors.onSecondaryContainer : null;
                return Semantics(
                  selected: isHighlighted,
                  child: Ink(
                    decoration: isHighlighted
                        ? BoxDecoration(
                            color: colors.secondaryContainer,
                            // The colour alone is faint in some themes.
                            border: Border(
                              left: BorderSide(color: colors.primary, width: 3),
                            ),
                          )
                        : null,
                    child: InkWell(
                      onTap: () => onSelected(option),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: [
                            Expanded(child: _label(option.label, theme, textColor)),
                            if (option.detail != null)
                              Text(
                                option.detail!,
                                style: muted?.copyWith(color: textColor),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (hintHeight > 0)
            SizedBox(
              height: hintHeight,
              child: Center(
                child: Text(
                  highlighted >= 0
                      ? "Enter to pick  ·  Arrows to choose  ·  Esc to close"
                      : "Tab to complete  ·  Arrows to choose  ·  Esc to close",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: muted?.copyWith(fontSize: 11),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _label(String label, ThemeData theme, Color? color) {
    final start = label.toLowerCase().indexOf(query);
    final end = start + query.length;
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: label.substring(0, start)),
        TextSpan(
          text: label.substring(start, end),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        TextSpan(text: label.substring(end)),
      ]),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.bodyMedium?.copyWith(color: color),
    );
  }
}

/// A row of one-click suggestions. Takes no space when there are none.
class SuggestedChips<T> extends StatelessWidget {
  final List<SuggestionOption<T>> options;
  final ValueChanged<T> onSelected;
  final String keyPrefix;

  /// Written before every label, e.g. `#` for tags.
  final String labelPrefix;

  const SuggestedChips({
    super.key,
    required this.options,
    required this.onSelected,
    required this.keyPrefix,
    this.labelPrefix = "",
  });

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            "Suggested",
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          for (final option in options)
            ActionChip(
              key: Key("${keyPrefix}_${option.label}"),
              visualDensity: VisualDensity.compact,
              avatar: const Icon(Icons.add, size: 16),
              label: Text("$labelPrefix${option.label}"),
              tooltip: option.detail,
              onPressed: () => onSelected(option.value),
            ),
        ],
      ),
    );
  }
}
