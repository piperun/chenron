import "package:chenron/notifiers/item_table_notifier.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late ItemTableNotifier notifier;

  setUp(() => notifier = ItemTableNotifier());
  tearDown(() => notifier.dispose());

  test("toggles one id at a time", () {
    notifier.toggle("a");
    notifier.toggle("b");
    expect(notifier.checked.value, {"a", "b"});

    notifier.toggle("a");
    expect(notifier.isChecked("a"), isFalse);
    expect(notifier.isChecked("b"), isTrue);
  });

  test("checks and unchecks several, leaving the others", () {
    notifier.setChecked(["a", "b", "c"], isChecked: true);
    notifier.setChecked(["b", "x"], isChecked: false);
    expect(notifier.checked.value, {"a", "c"});

    notifier.clear();
    expect(notifier.checked.value, isEmpty);
  });
}
