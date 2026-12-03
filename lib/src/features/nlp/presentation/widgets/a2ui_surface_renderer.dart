import 'package:flutter/material.dart';
import 'package:loan_ranger/src/core/utils/type_utils.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/a2ui_models.dart';

/// Native Material 3 renderer for declarative Google A2UI generative UI
/// surfaces inside the MLO-Calc AI Agent chat.
class A2UiSurfaceRenderer extends StatelessWidget {
  const A2UiSurfaceRenderer({
    super.key,
    required this.surface,
    required this.onDataChanged,
    required this.onUserAction,
    this.enabled = true,
  });

  final A2UiSurfaceState surface;
  final void Function(String jsonPointerPath, dynamic value) onDataChanged;
  final ValueChanged<A2UiUserAction> onUserAction;
  final bool enabled;

  static const int _maxDepth = 12;

  @override
  Widget build(BuildContext context) {
    final rootId = surface.rootId;
    if (!surface.isReady ||
        rootId == null ||
        !surface.components.containsKey(rootId)) {
      return const SizedBox.shrink();
    }

    final scheme = Theme.of(context).colorScheme;
    final body = _buildNode(context, rootId, visited: <String>{}, depth: 0);

    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (surface.title != null && surface.title!.trim().isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              color: scheme.primaryContainer.withValues(alpha: 0.45),
              child: Row(
                children: [
                  Icon(Icons.widgets_outlined, size: 16, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      surface.title!.trim(),
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Padding(padding: const EdgeInsets.all(12), child: body),
        ],
      ),
    );
  }

  dynamic _resolve(dynamic raw) =>
      A2UiJsonPointer.resolveBoundValue(raw, surface.dataModel);

  String _resolveText(dynamic raw, [String fallback = '']) {
    final resolved = _resolve(raw);
    if (resolved == null) return fallback;
    return resolved.toString();
  }

  Widget _buildNode(
    BuildContext context,
    String id, {
    required Set<String> visited,
    required int depth,
  }) {
    if (depth > _maxDepth || visited.contains(id)) {
      return const SizedBox.shrink();
    }
    final comp = surface.components[id];
    if (comp == null) return const SizedBox.shrink();

    final nextVisited = <String>{...visited, id};
    final props = comp.properties;
    final scheme = Theme.of(context).colorScheme;

    List<Widget> buildChildren() => comp.childrenIds
        .map(
          (cid) =>
              _buildNode(context, cid, visited: nextVisited, depth: depth + 1),
        )
        .toList(growable: false);

    switch (comp.component) {
      case 'Column':
        final children = buildChildren();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: _withVerticalSpacing(children, 8),
        );

      case 'Row':
        final children = buildChildren();
        if (children.isEmpty) return const SizedBox.shrink();
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Flexible(fit: FlexFit.loose, child: children[i]),
            ],
          ],
        );

      case 'Wrap':
        return Wrap(spacing: 8, runSpacing: 8, children: buildChildren());

      case 'Card':
        return Card(
          elevation: 0,
          color: scheme.surfaceContainerLow,
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: _withVerticalSpacing(buildChildren(), 8),
            ),
          ),
        );

      case 'Section':
        final title = _resolveText(props['title']);
        return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.7),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (title.isNotEmpty) ...[
                Text(
                  title,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(height: 6),
              ],
              ..._withVerticalSpacing(buildChildren(), 6),
            ],
          ),
        );

      case 'Divider':
        return const Divider(height: 12);

      case 'Spacer':
        final size = TypeUtils.toDouble(props['size']) ?? 8;
        return SizedBox(height: size, width: size);

      case 'Text':
        final text = _resolveText(props['text']);
        final hint = (props['usageHint'] as String?)?.toLowerCase() ?? 'body';
        final baseStyle = Theme.of(context).textTheme;
        final TextStyle? style = switch (hint) {
          'h1' => baseStyle.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          'h2' => baseStyle.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          'h3' => baseStyle.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          'caption' => baseStyle.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
          'label' => baseStyle.labelMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          _ => baseStyle.bodyMedium,
        };
        return Text(text, style: style);

      case 'Metric':
        final label = _resolveText(props['label']);
        final value = _resolveText(props['value']);
        final subtitle = _resolveText(props['subtitle']);
        final toneColor = _toneColor(scheme, props['tone'] as String?);
        return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: toneColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: toneColor.withValues(alpha: 0.28)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (label.isNotEmpty)
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              const SizedBox(height: 2),
              Text(
                value,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: toneColor,
                ),
              ),
              if (subtitle.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        );

      case 'Badge':
        final label = _resolveText(props['label'] ?? props['text']);
        final toneColor = _toneColor(scheme, props['tone'] as String?);
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: toneColor.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: toneColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        );

      case 'KeyValue':
        final label = _resolveText(props['label']);
        final value = _resolveText(props['value']);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                value,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        );

      case 'ProgressBar':
        final label = _resolveText(props['label']);
        final rawVal = TypeUtils.toDouble(_resolve(props['value'])) ?? 0.0;
        final clamped = rawVal > 1.0
            ? (rawVal / 100.0).clamp(0.0, 1.0)
            : rawVal.clamp(0.0, 1.0);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (label.isNotEmpty) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(label, style: Theme.of(context).textTheme.labelMedium),
                  Text(
                    '${(clamped * 100).toStringAsFixed(0)}%',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
              const SizedBox(height: 4),
            ],
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: clamped, minHeight: 7),
            ),
          ],
        );

      case 'Callout':
        final title = _resolveText(props['title']);
        final text = _resolveText(props['text']);
        final tone = (props['tone'] as String?)?.toLowerCase() ?? 'info';
        final toneColor = _toneColor(scheme, tone);
        final icon = switch (tone) {
          'success' => Icons.check_circle_outline,
          'warning' => Icons.warning_amber_rounded,
          'error' => Icons.error_outline,
          _ => Icons.info_outline,
        };
        return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: toneColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: toneColor.withValues(alpha: 0.3)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: toneColor),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (title.isNotEmpty)
                      Text(
                        title,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: toneColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    if (text.isNotEmpty)
                      Text(text, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        );

      case 'Icon':
        final name = _resolveText(props['name'], 'auto_awesome');
        return Icon(_resolveIcon(name), size: 20, color: scheme.primary);

      case 'TextField':
        final path = _valuePath(props);
        final label = _resolveText(props['label']);
        final hintText = _resolveText(props['hint']);
        final currentVal = path != null
            ? (A2UiJsonPointer.read(surface.dataModel, path)?.toString() ?? '')
            : _resolveText(props['value']);
        return _BoundTextField(
          key: ValueKey<String>('${surface.surfaceId}_${comp.id}'),
          label: label,
          hintText: hintText,
          value: currentVal,
          enabled: enabled,
          onChanged: (next) {
            if (path != null) {
              onDataChanged(path, next);
            }
          },
        );

      case 'Slider':
        final path = _valuePath(props);
        final label = _resolveText(props['label']);
        final suffix = _resolveText(props['suffix']);
        final min = TypeUtils.toDouble(props['min']) ?? 0.0;
        final rawMax = TypeUtils.toDouble(props['max']) ?? 100.0;
        final max = rawMax <= min ? min + 1.0 : rawMax;
        final divisions = (props['divisions'] as num?)?.toInt();
        final rawCurrent = path != null
            ? TypeUtils.toDouble(A2UiJsonPointer.read(surface.dataModel, path))
            : TypeUtils.toDouble(_resolve(props['value']));
        final current = (rawCurrent ?? min).clamp(min, max);
        final formatted = current % 1 == 0
            ? current.toStringAsFixed(0)
            : current
                  .toStringAsFixed(3)
                  .replaceAll(RegExp(r'0+$'), '')
                  .replaceAll(RegExp(r'\.$'), '');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
                Text(
                  '$formatted$suffix',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            Slider(
              value: current,
              min: min,
              max: max,
              divisions: divisions,
              onChanged: enabled && path != null
                  ? (v) => onDataChanged(path, v)
                  : null,
            ),
          ],
        );

      case 'Switch':
        final path = _valuePath(props);
        final label = _resolveText(props['label']);
        final checked = _resolveBool(
          path != null
              ? A2UiJsonPointer.read(surface.dataModel, path)
              : _resolve(props['value']),
        );
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(label, style: Theme.of(context).textTheme.bodyMedium),
          value: checked,
          onChanged: enabled && path != null
              ? (v) => onDataChanged(path, v)
              : null,
        );

      case 'Checkbox':
        final path = _valuePath(props);
        final label = _resolveText(props['label']);
        final checked = _resolveBool(
          path != null
              ? A2UiJsonPointer.read(surface.dataModel, path)
              : _resolve(props['value']),
        );
        return CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(label, style: Theme.of(context).textTheme.bodyMedium),
          value: checked,
          onChanged: enabled && path != null
              ? (v) => onDataChanged(path, v ?? false)
              : null,
        );

      case 'ChoiceChips':
        final path = _valuePath(props);
        final label = _resolveText(props['label']);
        final rawOptions = props['options'];
        final options = rawOptions is List
            ? rawOptions.map((e) => e.toString()).toList(growable: false)
            : const <String>[];
        final current = path != null
            ? (A2UiJsonPointer.read(surface.dataModel, path)?.toString() ?? '')
            : _resolveText(props['value']);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (label.isNotEmpty) ...[
              Text(label, style: Theme.of(context).textTheme.labelMedium),
              const SizedBox(height: 6),
            ],
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final option in options)
                  ChoiceChip(
                    label: Text(option),
                    selected: option == current,
                    onSelected: enabled && path != null
                        ? (_) => onDataChanged(path, option)
                        : null,
                  ),
              ],
            ),
          ],
        );

      case 'Button':
        final label = _resolveText(props['label'] ?? props['text'], 'Action');
        final actionName = _resolveText(
          props['actionName'] ?? props['action'],
          label,
        );
        final navigateTo = (props['navigateToScreen'] as String?)?.trim();
        final variant =
            (props['variant'] as String?)?.toLowerCase() ?? 'filled';
        final rawCtx = props['actionContext'] ?? props['context'];
        final resolvedContext = <String, dynamic>{};
        if (rawCtx is Map) {
          for (final entry in rawCtx.entries) {
            resolvedContext[entry.key.toString()] = _resolve(entry.value);
          }
        }

        void handlePressed() {
          onUserAction(
            A2UiUserAction(
              surfaceId: surface.surfaceId,
              sourceComponentId: comp.id,
              actionName: actionName,
              context: resolvedContext,
              dataModel: surface.dataModel,
              navigateToScreen: navigateTo,
              timestamp: DateTime.now().toUtc(),
            ),
          );
        }

        final onPressed = enabled ? handlePressed : null;
        return switch (variant) {
          'tonal' => FilledButton.tonal(
            onPressed: onPressed,
            child: Text(label),
          ),
          'outlined' => OutlinedButton(
            onPressed: onPressed,
            child: Text(label),
          ),
          'text' => TextButton(onPressed: onPressed, child: Text(label)),
          _ => FilledButton(onPressed: onPressed, child: Text(label)),
        };

      default:
        return Text(
          'Unsupported A2UI component: ${comp.component}',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        );
    }
  }

  static String? _valuePath(Map<String, dynamic> props) {
    final direct = (props['valuePath'] as String?)?.trim();
    if (direct != null && direct.isNotEmpty) return direct;
    final val = props['value'];
    if (val is Map) {
      final p = ((val['@path'] ?? val['path']) as String?)?.trim();
      if (p != null && p.isNotEmpty) return p;
    }
    return null;
  }

  static bool _resolveBool(dynamic raw) {
    if (raw is bool) return raw;
    if (raw is num) return raw != 0;
    if (raw is String) return raw.toLowerCase() == 'true';
    return false;
  }

  static List<Widget> _withVerticalSpacing(
    List<Widget> children,
    double spacing,
  ) {
    if (children.isEmpty) return const <Widget>[];
    final out = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) out.add(SizedBox(height: spacing));
      out.add(children[i]);
    }
    return out;
  }

  static Color _toneColor(ColorScheme scheme, String? tone) {
    switch (tone?.toLowerCase()) {
      case 'success':
        return Colors.green.shade700;
      case 'warning':
        return Colors.orange.shade700;
      case 'error':
        return scheme.error;
      case 'info':
      default:
        return scheme.primary;
    }
  }

  static IconData _resolveIcon(String name) {
    switch (name.toLowerCase()) {
      case 'home':
        return Icons.home_outlined;
      case 'calculate':
        return Icons.calculate_outlined;
      case 'percent':
        return Icons.percent;
      case 'attach_money':
        return Icons.attach_money;
      case 'check':
        return Icons.check_circle_outline;
      case 'warning':
        return Icons.warning_amber_rounded;
      case 'info':
        return Icons.info_outline;
      case 'trending_up':
        return Icons.trending_up;
      case 'trending_down':
        return Icons.trending_down;
      case 'account_balance':
        return Icons.account_balance_outlined;
      case 'star':
        return Icons.star_outline;
      case 'settings':
        return Icons.settings_outlined;
      default:
        return Icons.auto_awesome;
    }
  }
}

class _BoundTextField extends StatefulWidget {
  const _BoundTextField({
    super.key,
    required this.label,
    required this.hintText,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final String label;
  final String hintText;
  final String value;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  State<_BoundTextField> createState() => _BoundTextFieldState();
}

class _BoundTextFieldState extends State<_BoundTextField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(covariant _BoundTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      enabled: widget.enabled,
      onChanged: widget.onChanged,
      decoration: InputDecoration(
        labelText: widget.label.isEmpty ? null : widget.label,
        hintText: widget.hintText.isEmpty ? null : widget.hintText,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
    );
  }
}
