import "package:chenron/features/create/link/notifiers/create_link_notifier.dart";
import "package:chenron/shared/theme/theme_corners.dart";
import "package:material_ui/material_ui.dart";

class ModeSwitcher extends StatelessWidget {
  final InputMode mode;
  final ValueChanged<InputMode> onModeChanged;
  final String? hintText;

  const ModeSwitcher({
    super.key,
    required this.mode,
    required this.onModeChanged,
    this.hintText,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: theme.colorScheme.outline),
            borderRadius: context.cardRadius,
            color: theme.colorScheme.surfaceContainerHighest,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ModeButton(
                label: "Single",
                isActive: mode == InputMode.single,
                onTap: () => onModeChanged(InputMode.single),
              ),
              _ModeButton(
                key: const Key("bulk_mode_button"),
                label: "Bulk",
                isActive: mode == InputMode.bulk,
                onTap: () => onModeChanged(InputMode.bulk),
              ),
            ],
          ),
        ),
        if (hintText != null) ...[
          const SizedBox(width: 16),
          Flexible(
            child: Text(
              hintText!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ModeButton extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _ModeButton({
    super.key,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: onTap,
      borderRadius: context.buttonRadius,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isActive
              ? theme.colorScheme.primaryContainer
              : Colors.transparent,
          borderRadius: context.buttonRadius,
        ),
        child: Text(
          label,
          style: theme.textTheme.labelLarge?.copyWith(
            color: isActive
                ? theme.colorScheme.onPrimaryContainer
                : theme.colorScheme.onSurface,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}

