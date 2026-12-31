import "package:material_ui/material_ui.dart";
import "package:chenron/shared/item_display/widgets/toolbar/toolbar_button_style.dart";
import "package:chenron/shared/theme/theme_corners.dart";

class DeleteModeButton extends StatelessWidget {
  final bool isDeleteMode;
  final VoidCallback? onToggle;

  const DeleteModeButton({
    super.key,
    required this.isDeleteMode,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onToggle,
      icon: Icon(
        isDeleteMode ? Icons.check_box : Icons.check_box_outlined,
        size: 16,
      ),
      label: Text(isDeleteMode ? "Selecting" : "Select"),
      style: toolbarButtonStyle(
        context,
        highlight: isDeleteMode ? Theme.of(context).colorScheme.primary : null,
      ),
    );
  }
}

class ViewToggleButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onPressed;

  const ViewToggleButton({
    super.key,
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: isSelected ? theme.colorScheme.primary : Colors.transparent,
      borderRadius: context.buttonRadius,
      child: InkWell(
        onTap: onPressed,
        borderRadius: context.buttonRadius,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 18,
                color: isSelected
                    ? theme.colorScheme.onPrimary
                    : theme.colorScheme.onSurface,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  color: isSelected
                      ? theme.colorScheme.onPrimary
                      : theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
