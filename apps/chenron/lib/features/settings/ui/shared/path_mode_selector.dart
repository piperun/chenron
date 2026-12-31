import "dart:async";

import "package:file_picker/file_picker.dart";
import "package:material_ui/material_ui.dart";
import "package:page_layout/page_layout.dart";
import "package:vibe/vibe.dart";

/// Describes one option in a [PathModeSelector].
class PathModeOption {
  final String label;

  /// Resolves the path shown while this option is selected.
  final Future<String> Function()? resolveSubtitle;

  /// Resolves the path value when this option is selected.
  /// If null, selecting this option calls [PathModeSelector.onPathChanged]
  /// with null (i.e. "use default").
  final Future<String> Function()? resolveValue;

  /// If true, this option shows a text field and folder picker.
  final bool isCustom;

  const PathModeOption({
    required this.label,
    this.resolveSubtitle,
    this.resolveValue,
    this.isCustom = false,
  });
}

/// A settings row for choosing between a default path, optional named paths,
/// and a custom user-specified path.
class PathModeSelector extends StatefulWidget {
  /// The current stored path, or null if using the default.
  final String? currentPath;

  /// Available options. Options with [PathModeOption.isCustom] show a
  /// text field and folder picker button.
  final List<PathModeOption> options;

  /// Called when the selected path changes. Receives null for default mode.
  final ValueChanged<String?> onPathChanged;

  /// The row's label.
  final String fieldLabel;

  /// Called during init to detect which option index matches [currentPath].
  /// Only invoked when [currentPath] is non-null. If not provided, defaults
  /// to the first custom option index.
  final Future<int> Function(String path)? detectInitialMode;

  const PathModeSelector({
    super.key,
    this.currentPath,
    required this.options,
    required this.onPathChanged,
    this.fieldLabel = "Path",
    this.detectInitialMode,
  });

  @override
  State<PathModeSelector> createState() => _PathModeSelectorState();
}

class _PathModeSelectorState extends State<PathModeSelector> {
  late TextEditingController _pathController;
  late int _selectedIndex;
  late Map<int, Future<String>> _subtitleFutures;

  int get _customIndex {
    final idx = widget.options.indexWhere((o) => o.isCustom);
    return idx >= 0 ? idx : widget.options.length - 1;
  }

  @override
  void initState() {
    super.initState();
    _pathController = TextEditingController(text: widget.currentPath ?? "");
    _subtitleFutures = _buildSubtitleFutures();

    if (widget.currentPath == null) {
      _selectedIndex = 0;
    } else {
      _selectedIndex = _customIndex;
      if (widget.detectInitialMode != null) {
        unawaited(_detectMode(widget.currentPath!));
      }
    }
  }

  Map<int, Future<String>> _buildSubtitleFutures() {
    return {
      for (var i = 0; i < widget.options.length; i++)
        if (widget.options[i].resolveSubtitle != null)
          i: widget.options[i].resolveSubtitle!(),
    };
  }

  Future<void> _detectMode(String path) async {
    final index = await widget.detectInitialMode!(path);
    if (mounted) setState(() => _selectedIndex = index);
  }

  @override
  void dispose() {
    _pathController.dispose();
    super.dispose();
  }

  void _handleModeChanged(int index) {
    setState(() => _selectedIndex = index);

    final option = widget.options[index];
    if (option.isCustom) {
      if (_pathController.text.isNotEmpty) {
        widget.onPathChanged(_pathController.text);
      }
    } else if (option.resolveValue != null) {
      _pathController.clear();
      unawaited(_applyResolvedValue(option));
    } else {
      widget.onPathChanged(null);
      _pathController.clear();
    }
  }

  Future<void> _applyResolvedValue(PathModeOption option) async {
    final path = await option.resolveValue!();
    widget.onPathChanged(path);
  }

  Future<void> _handlePickFolder() async {
    final result = await FilePicker.getDirectoryPath();
    if (result == null || !mounted) return;
    setState(() => _pathController.text = result);
    widget.onPathChanged(result);
  }

  void _onPathChanged(String value) {
    if (widget.options[_selectedIndex].isCustom && value.trim().isNotEmpty) {
      widget.onPathChanged(value.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final options = widget.options;
    final isCustomSelected = options[_selectedIndex].isCustom;
    final subtitle = _subtitleFutures[_selectedIndex];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        FormRow(
          label: widget.fieldLabel,
          detail: subtitle == null
              ? null
              : FutureBuilder<String>(
                  future: subtitle,
                  builder: (context, snapshot) =>
                      Text(snapshot.data ?? "Loading..."),
                ),
          control: SegmentedButton<int>(
            segments: [
              for (final (index, option) in options.indexed)
                ButtonSegment<int>(value: index, label: Text(option.label)),
            ],
            selected: {_selectedIndex},
            onSelectionChanged: (chosen) => _handleModeChanged(chosen.first),
          ),
        ),
        if (isCustomSelected)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ValueLine(
              value: TextField(
                controller: _pathController,
                decoration: const InputDecoration(
                  labelText: "Folder",
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: _onPathChanged,
              ),
              actions: [
                MinorButton(
                  label: "Browse",
                  icon: Icons.folder_open,
                  onPressed: _handlePickFolder,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
