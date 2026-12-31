import "package:material_ui/material_ui.dart";
import "package:signals/signals.dart";

/// A hybrid search controller that combines Flutter's TextEditingController
/// with signals for reactive search handling.
///
/// This allows:
/// - TextField to use the native controller
/// - Other components to watch the query signal reactively
class SearchBarController {
  final TextEditingController _textController = TextEditingController();
  final Signal<String> _query = signal("");

  /// The focus of the search field.
  final FocusNode focusNode = FocusNode();
  
  /// Callback for when search is submitted (Enter pressed)
  void Function(String query)? onSubmitted;

  SearchBarController() {
    _textController.addListener(() {
      _query.value = _textController.text;
    });
  }

  /// The underlying TextEditingController for TextField
  TextEditingController get textController => _textController;

  /// The reactive signal for other components to watch
  Signal<String> get query => _query;

  /// Current query value
  String get value => _query.value;

  /// Set the query programmatically, with the caret at the end so typing can
  /// go on from there
  set value(String newValue) {
    _textController.value = TextEditingValue(
      text: newValue,
      selection: TextSelection.collapsed(offset: newValue.length),
    );
    // Signal updates automatically via listener
  }

  /// Go to the search field, with the query selected so that typing replaces it
  void focus() {
    focusNode.requestFocus();
    _textController.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _textController.text.length,
    );
  }

  /// Clear the search query
  void clear() {
    _textController.clear();
    // Signal updates automatically via listener
  }

  /// Update signal directly without affecting TextEditingController
  /// Use this when syncing from an external source (e.g. SearchBar)
  void updateSignal(String newValue) {
    _query.value = newValue;
  }

  void dispose() {
    focusNode.dispose();
    _textController.dispose();
    _query.dispose();
  }
}

