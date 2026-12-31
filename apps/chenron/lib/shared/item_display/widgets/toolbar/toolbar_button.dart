import "package:material_ui/material_ui.dart";
import "package:chenron/shared/item_display/widgets/toolbar/toolbar_button_style.dart";

class ToolbarButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  const ToolbarButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 16),
      label: Text(label),
      style: toolbarButtonStyle(context),
    );
  }
}
