import "package:material_ui/material_ui.dart";
import "package:chenron/shared/item_display/widgets/toolbar/toolbar_button_style.dart";
import "package:chenron/shared/theme/theme_corners.dart";

class TagFilterButton extends StatelessWidget {
  final int includedCount;
  final int excludedCount;
  final VoidCallback? onPressed;

  const TagFilterButton({
    super.key,
    required this.includedCount,
    required this.excludedCount,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasFilters = includedCount > 0 || excludedCount > 0;

    return OutlinedButton(
      onPressed: onPressed,
      style: toolbarButtonStyle(
        context,
        highlight: hasFilters ? theme.colorScheme.secondary : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.local_offer_outlined, size: 16),
          const SizedBox(width: 8),
          const Text("Tags"),
          if (includedCount > 0 || excludedCount > 0) ...[
            const SizedBox(width: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (includedCount > 0)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.tertiary,
                      borderRadius: context.buttonRadius,
                    ),
                    child: Text(
                      "+$includedCount",
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.colorScheme.onTertiary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                if (includedCount > 0 && excludedCount > 0)
                  const SizedBox(width: 4),
                if (excludedCount > 0)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.error,
                      borderRadius: context.buttonRadius,
                    ),
                    child: Text(
                      "-$excludedCount",
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.colorScheme.onError,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
