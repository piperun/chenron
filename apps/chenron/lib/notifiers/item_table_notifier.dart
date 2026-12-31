import "package:signals/signals.dart";

/// The checked rows of a table, by the id of their items.
///
/// An item that leaves the table stays in here, so callers look for the
/// checked ones among the items they show.
class ItemTableNotifier {
  final Signal<Set<Object>> checked = signal(const <Object>{});

  bool isChecked(Object id) => checked.value.contains(id);

  void toggle(Object id) => setChecked([id], isChecked: !isChecked(id));

  void setChecked(Iterable<Object> ids, {required bool isChecked}) {
    checked.value = isChecked
        ? {...checked.value, ...ids}
        : checked.value.difference(ids.toSet());
  }

  void clear() => checked.value = const <Object>{};

  void dispose() => checked.dispose();
}
