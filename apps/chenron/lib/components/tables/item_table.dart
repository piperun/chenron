import "package:collection/collection.dart";
import "package:material_ui/material_ui.dart";
import "package:mood_ui/mood_ui.dart";
import "package:signals/signals_flutter.dart";

import "package:chenron/notifiers/item_table_notifier.dart";

/// Items under headings, each with a checkbox.
///
/// A click on a row or Space checks it, Shift checks all up to it. The table
/// fills the height it is given.
class ItemTable<T> extends StatefulWidget {
  /// What a screen reader calls the table.
  final String label;
  final List<T> items;

  /// Names an item with a value that stays the same while it is edited.
  final Object Function(T item) idOf;

  /// At least one of them must be locked.
  final List<MoodTableColumn<T>> columns;

  /// What the sortable [columns] sort by, by their ids.
  final Map<String, Comparable<Object?> Function(T item)> sortKeys;
  final ItemTableNotifier notifier;

  const ItemTable({
    super.key,
    required this.label,
    required this.items,
    required this.idOf,
    required this.columns,
    this.sortKeys = const {},
    required this.notifier,
  });

  @override
  State<ItemTable<T>> createState() => _ItemTableState<T>();
}

class _ItemTableState<T> extends State<ItemTable<T>> {
  /// Keeps the column widths a person sets.
  final MoodTableLayoutController _layout =
      MoodTableLayoutController(const MoodTableLayout());
  MoodTableSort? _sort;
  Object? _focusedId;

  /// Where a click with Shift starts from.
  Object? _anchorId;

  @override
  void dispose() {
    _layout.dispose();
    super.dispose();
  }

  List<T> get _sortedItems {
    final sort = _sort;
    final key = widget.sortKeys[sort?.columnId];
    if (sort == null || key == null) return widget.items;
    // Unlike List.sort, this keeps equal items in their order.
    final items = [...widget.items];
    mergeSort(
      items,
      compare: (a, b) => key(a).compareTo(key(b)) * (sort.descending ? -1 : 1),
    );
    return items;
  }

  /// [column] with its cells in the colours of a checked row, which in some
  /// themes is as dark as the page is light.
  MoodTableColumn<T> _withRowColors(
    MoodTableColumn<T> column, {
    required bool Function(T item) isChecked,
  }) =>
      MoodTableColumn<T>(
        id: column.id,
        label: column.label,
        showLabel: column.showLabel,
        labelsCells: column.labelsCells,
        width: column.width,
        flex: column.flex,
        minWidth: column.minWidth,
        alignEnd: column.alignEnd,
        muted: column.muted,
        sortable: column.sortable,
        sortsDescendingFirst: column.sortsDescendingFirst,
        locked: column.locked,
        dropOrder: column.dropOrder,
        fades: column.fades,
        cell: (_, item) => _RowTheme(
          isChecked: isChecked(item),
          child: Builder(builder: (context) => column.cell(context, item)),
        ),
      );

  void _handleTap(List<Object> ids, int index, {required bool shift}) {
    final anchor = shift ? ids.indexWhere((id) => id == _anchorId) : -1;
    if (anchor < 0) {
      widget.notifier.toggle(ids[index]);
      _anchorId = ids[index];
      return;
    }
    final (first, last) = anchor < index ? (anchor, index) : (index, anchor);
    widget.notifier.setChecked(ids.sublist(first, last + 1), isChecked: true);
  }

  @override
  Widget build(BuildContext context) {
    final items = _sortedItems;
    final ids = items.map(widget.idOf).toList(growable: false);
    final focused = ids.indexWhere((id) => id == _focusedId);

    return SignalBuilder(builder: (context) {
      final checked = widget.notifier.checked.value;
      return MoodTable<T>(
        label: widget.label,
        columns: [
          MoodTableColumn<T>(
            id: "checked",
            label: "Checked",
            showLabel: false,
            width: 48,
            locked: true,
            cell: (context, item) {
              final id = widget.idOf(item);
              return _RowCheckbox(
                value: checked.contains(id),
                semanticLabel: "Check row",
                onChanged: () => widget.notifier.toggle(id),
              );
            },
          ),
          for (final column in widget.columns)
            _withRowColors(
              column,
              isChecked: (item) => checked.contains(widget.idOf(item)),
            ),
        ],
        layout: _layout,
        rowHeight: 44,
        rowCount: items.length,
        rowAt: (index) => MoodTableItemRow<T>(items[index]),
        idOf: widget.idOf,
        sort: _sort,
        onSort: (sort) => setState(() => _sort = sort),
        focusedRow: focused < 0 ? null : focused,
        onFocusRow: (index) => setState(() => _focusedId = ids[index]),
        isSelected: (index) => checked.contains(ids[index]),
        onTapRow: (index, {required control, required shift}) =>
            _handleTap(ids, index, shift: shift),
        leading: [
          if (items.length > 1)
            _CheckAllRow(
              checkedCount: ids.where(checked.contains).length,
              totalCount: ids.length,
              onChanged: ({required isChecked}) =>
                  widget.notifier.setChecked(ids, isChecked: isChecked),
            ),
        ],
      );
    });
  }
}

class _RowTheme extends StatelessWidget {
  final bool isChecked;
  final Widget child;

  const _RowTheme({required this.isChecked, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!isChecked) return Theme(data: theme, child: child);

    final row = MoodTheme.colorsOf(context);
    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(
          primary: row.onSurface,
          secondary: row.onSurface,
          tertiary: row.onSurface,
          error: row.onSurface,
          onSurface: row.onSurface,
          onSurfaceVariant: row.onSurface,
          primaryContainer: row.secondaryContainer,
          secondaryContainer: row.secondaryContainer,
          onSecondaryContainer: row.onSecondaryContainer,
        ),
        iconButtonTheme: IconButtonThemeData(
          style: IconButton.styleFrom(foregroundColor: row.onSurface),
        ),
      ),
      child: child,
    );
  }
}

class _CheckAllRow extends StatelessWidget {
  final int checkedCount;
  final int totalCount;
  final void Function({required bool isChecked}) onChanged;

  const _CheckAllRow({
    required this.checkedCount,
    required this.totalCount,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isAllChecked = checkedCount == totalCount;
    void toggle() => onChanged(isChecked: !isAllChecked);

    return InkWell(
      // The checkbox takes the focus.
      canRequestFocus: false,
      onTap: toggle,
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: Center(
              child: _RowCheckbox(
                value: isAllChecked
                    ? true
                    : checkedCount == 0
                        ? false
                        : null,
                semanticLabel: "Check all rows",
                onChanged: toggle,
              ),
            ),
          ),
          const SizedBox(width: MoodTable.cellPadding),
          Text(
            checkedCount == 0
                ? "Select all"
                : "$checkedCount of $totalCount selected",
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: MoodTheme.colorsOf(context).onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}

/// A checkbox in the colours of the row it is in, which on a selected one
/// aren't those of the page.
class _RowCheckbox extends StatelessWidget {
  /// Null for some, but not all.
  final bool? value;
  final String semanticLabel;
  final VoidCallback onChanged;

  const _RowCheckbox({
    required this.value,
    required this.semanticLabel,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = MoodTheme.colorsOf(context);
    return Checkbox(
      value: value,
      tristate: value == null,
      onChanged: (_) => onChanged(),
      semanticLabel: semanticLabel,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      activeColor: colors.primary,
      checkColor: colors.onPrimary,
      side: BorderSide(color: colors.controlEdge, width: 1.5),
    );
  }
}
