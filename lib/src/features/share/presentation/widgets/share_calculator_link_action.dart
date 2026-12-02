import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:loan_ranger/src/features/share/domain/models/shared_calculator_link.dart';
import 'package:loan_ranger/src/features/share/domain/services/calculator_link_codec.dart';
import 'package:share_plus/share_plus.dart';

/// Encodes [payload] into a stateless web link, copies it to the clipboard,
/// and notifies the user with a quick "View / Share" action.
Future<void> copyAndShareCalculatorLink(
  BuildContext context, {
  required SharedCalculatorPayload payload,
  List<String> summaryItems = const <String>[],
}) async {
  final url = CalculatorLinkCodec.encode(payload).toString();
  final messenger = ScaffoldMessenger.maybeOf(context);

  try {
    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) return;
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: Text('${payload.kind.displayName} link copied'),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: 'View / Share',
          onPressed: () {
            if (!context.mounted) return;
            unawaited(
              ShareCalculatorLinkDialog.show(
                context,
                title: 'Share ${payload.kind.displayName}',
                url: url,
                summaryItems: summaryItems,
              ),
            );
          },
        ),
      ),
    );
  } catch (_) {
    if (!context.mounted) return;
    await ShareCalculatorLinkDialog.show(
      context,
      title: 'Share ${payload.kind.displayName}',
      url: url,
      summaryItems: summaryItems,
    );
  }
}

class ShareCalculatorLinkIconButton extends StatelessWidget {
  const ShareCalculatorLinkIconButton({
    super.key,
    required this.onPressed,
    this.tooltip = 'Copy calculator link',
  });

  final VoidCallback? onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: const Key('share_calculator_link_button'),
      icon: const Icon(Icons.link),
      tooltip: tooltip,
      onPressed: onPressed,
    );
  }
}

class ShareCalculatorLinkDialog extends StatelessWidget {
  const ShareCalculatorLinkDialog({
    super.key,
    required this.title,
    required this.url,
    this.summaryItems = const <String>[],
  });

  final String title;
  final String url;
  final List<String> summaryItems;

  static Future<void> show(
    BuildContext context, {
    required String title,
    required String url,
    List<String> summaryItems = const <String>[],
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => ShareCalculatorLinkDialog(
        title: title,
        url: url,
        summaryItems: summaryItems,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isCompact = MediaQuery.sizeOf(context).width < 600;

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.link, color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(title, overflow: TextOverflow.ellipsis)),
        ],
      ),
      content: SizedBox(
        width: isCompact ? double.maxFinite : 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Anyone who opens this link in the web app will get this exact setup ready to use.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (summaryItems.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final item in summaryItems)
                      Chip(
                        label: Text(item),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                child: SelectableText(
                  url,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        OutlinedButton.icon(
          onPressed: () async {
            final box = context.findRenderObject() as RenderBox?;
            final Rect? shareOrigin = box != null
                ? (box.localToGlobal(Offset.zero) & box.size)
                : null;
            await SharePlus.instance.share(
              ShareParams(
                text: url,
                subject: title,
                sharePositionOrigin: shareOrigin,
              ),
            );
          },
          icon: const Icon(Icons.share_outlined),
          label: const Text('Share'),
        ),
        FilledButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: url));
            if (!context.mounted) return;
            Navigator.of(context).pop();
            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
              const SnackBar(
                content: Text('Calculator link copied to clipboard'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          },
          icon: const Icon(Icons.copy),
          label: const Text('Copy Link'),
        ),
      ],
    );
  }
}
