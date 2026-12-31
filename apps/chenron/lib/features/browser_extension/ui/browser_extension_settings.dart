import "dart:async";

import "package:chenron/features/browser_extension/service/extension_access.dart";
import "package:chenron/features/settings/ui/shared/settings_section.dart";
import "package:chenron/features/settings/ui/shared/switch_row.dart";
import "package:chenron/locator.dart";
import "package:chenron/shared/dialogs/confirm_dialog.dart";
import "package:chenron/utils/safe_async.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter/services.dart";
import "package:page_layout/page_layout.dart";
import "package:signals/signals_flutter.dart";
import "package:vibe/vibe.dart";

class BrowserExtensionSettings extends StatefulWidget {
  const BrowserExtensionSettings({super.key});

  @override
  State<BrowserExtensionSettings> createState() =>
      _BrowserExtensionSettingsState();
}

class _BrowserExtensionSettingsState extends State<BrowserExtensionSettings> {
  final ExtensionAccess _access = locator.get<ExtensionAccess>();
  bool _isBusy = false;

  Future<void> _run(String operation, Future<void> Function() action) async {
    setState(() => _isBusy = true);
    await safeAwait<void>(
      tag: "BrowserExtensionSettings",
      operation: operation,
      action: action,
    );
    if (mounted) setState(() => _isBusy = false);
  }

  Future<void> _copyCode(String code) async {
    await safeAwait<void>(
      tag: "BrowserExtensionSettings",
      operation: "copy the connection code",
      action: () async {
        await Clipboard.setData(ClipboardData(text: code));
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Connection code copied")),
        );
      },
    );
  }

  Future<void> _renewCode() async {
    final isConfirmed = await showConfirmDialog(
      context,
      title: "Make a new code?",
      message: "Connected browsers can't save links until you paste the new "
          "code into the extension.",
      confirmLabel: "Make new code",
    );
    if (isConfirmed) await _run("renew the code", _access.renewCode);
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(builder: (context) {
      final state = _access.state.value;
      final code = state.code;
      final error = state.error;

      return SettingsSection(
        title: "Save from your browser",
        description:
            "Save the page you are on, with tags and folders suggested "
            "for its site. Chenron has to be running.",
        children: [
          SwitchRow(
            key: const Key("browser_extension_switch"),
            label: "Allow the browser extension",
            detail: "Only from this computer, and only with the code. Applies "
                "right away.",
            value: state.isEnabled,
            onChanged: _isBusy
                ? null
                : (value) => unawaited(value
                    ? _run("allow the browser extension", _access.enable)
                    : _run("block the browser extension", _access.disable)),
          ),
          if (error != null)
            _ConnectionError(
              message: error,
              onRetry: _isBusy
                  ? null
                  : () => unawaited(
                      _run("allow the browser extension", _access.enable)),
            )
          else if (code != null)
            _ConnectionCode(
              code: code,
              onCopy: () => unawaited(_copyCode(code)),
              onRenew: _isBusy ? null : () => unawaited(_renewCode()),
            ),
        ],
      );
    });
  }
}

class _ConnectionCode extends StatelessWidget {
  final String code;
  final VoidCallback onCopy;
  final VoidCallback? onRenew;

  const _ConnectionCode({
    required this.code,
    required this.onCopy,
    required this.onRenew,
  });

  @override
  Widget build(BuildContext context) {
    return FormRow(
      label: "Connection code",
      detail: const Text(
        "To connect a browser, copy this code, click Chenron in the browser's "
        "toolbar and paste it there.",
      ),
      place: FormRowPlace.below,
      control: ValueLine(
        value: SelectableText(
          code,
          key: const Key("browser_extension_code"),
          style: const TextStyle(fontFamily: "monospace"),
        ),
        actions: [
          MinorButton(
            key: const Key("browser_extension_copy"),
            label: "Copy code",
            icon: Icons.copy,
            onPressed: onCopy,
          ),
          MinorButton(label: "New code", onPressed: onRenew),
        ],
      ),
    );
  }
}

class _ConnectionError extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const _ConnectionError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.error;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: ValueLine(
        value: Row(
          children: [
            Icon(Icons.error_outline, color: color),
            const SizedBox(width: 12),
            Expanded(child: Text(message, style: TextStyle(color: color))),
          ],
        ),
        actions: [MinorButton(label: "Try again", onPressed: onRetry)],
      ),
    );
  }
}
