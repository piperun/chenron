import "package:material_ui/material_ui.dart";
import "package:page_layout/page_layout.dart";

/// A setting that is on or off. A click anywhere on the row changes it.
class SwitchRow extends StatelessWidget {
  final String label;
  final String? detail;
  final bool value;

  /// Null if it can't be changed now.
  final ValueChanged<bool>? onChanged;

  const SwitchRow({
    super.key,
    required this.label,
    this.detail,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    final detail = this.detail;

    return MergeSemantics(
      child: MouseRegion(
        cursor: onChanged == null
            ? SystemMouseCursors.basic
            : SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // The switch says all of this itself.
          excludeFromSemantics: true,
          onTap: onChanged == null ? null : () => onChanged(!value),
          child: FormRow(
            label: label,
            detail: detail == null ? null : Text(detail),
            enabled: onChanged != null,
            control: Switch(value: value, onChanged: onChanged),
          ),
        ),
      ),
    );
  }
}
