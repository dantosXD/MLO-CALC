import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:loan_ranger/src/features/nlp/application/providers/ai_agent_provider.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/agui_events.dart';
import 'package:provider/provider.dart';

/// Live developer & MLO audit inspector displaying AG-UI protocol events,
/// synchronized shared state, and active A2UI surfaces.
class AgUiInspectorSheet extends StatelessWidget {
  const AgUiInspectorSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const AgUiInspectorSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final agent = context.watch<AiAgentProvider>();
    const encoder = JsonEncoder.withIndent('  ');

    return SafeArea(
      child: DraggableScrollableSheet(
        initialChildSize: 0.75,
        minChildSize: 0.45,
        maxChildSize: 0.95,
        expand: false,
        builder: (_, scrollController) {
          return DefaultTabController(
            length: 3,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 12, 6),
                  child: Row(
                    children: [
                      const Icon(Icons.terminal_outlined, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'AG-UI & A2UI Inspector',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: agent.eventLog.isEmpty
                            ? null
                            : () async {
                                final jsonl = agent.eventLog
                                    .map((e) => jsonEncode(e.toJson()))
                                    .join('\n');
                                await Clipboard.setData(
                                  ClipboardData(text: jsonl),
                                );
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Copied AG-UI JSONL log'),
                                  ),
                                );
                              },
                        icon: const Icon(Icons.copy, size: 16),
                        label: const Text('Copy JSONL'),
                      ),
                    ],
                  ),
                ),
                TabBar(
                  tabs: [
                    Tab(text: 'Events (${agent.eventLog.length})'),
                    const Tab(text: 'Shared State'),
                    Tab(text: 'A2UI (${agent.activeSurfaces.length})'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _EventsTab(
                        events: agent.eventLog,
                        scrollController: scrollController,
                        encoder: encoder,
                      ),
                      SingleChildScrollView(
                        padding: const EdgeInsets.all(14),
                        child: SelectableText(
                          agent.sharedState.isEmpty
                              ? 'No AG-UI state snapshot captured yet.'
                              : encoder.convert(agent.sharedState),
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                          ),
                        ),
                      ),
                      _SurfacesTab(agent: agent, encoder: encoder),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _EventsTab extends StatelessWidget {
  const _EventsTab({
    required this.events,
    required this.scrollController,
    required this.encoder,
  });

  final List<AgUiEvent> events;
  final ScrollController scrollController;
  final JsonEncoder encoder;

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Run the AI Agent to inspect live AG-UI protocol events.',
          ),
        ),
      );
    }

    final reversed = events.reversed.toList(growable: false);
    final scheme = Theme.of(context).colorScheme;
    return ListView.separated(
      controller: scrollController,
      padding: const EdgeInsets.all(12),
      itemCount: reversed.length,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (context, index) {
        final event = reversed[index];
        final badgeColor = _badgeColor(scheme, event.type);
        return Card(
          margin: EdgeInsets.zero,
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 12),
            leading: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                event.type.wireName,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: badgeColor,
                ),
              ),
            ),
            title: Text(
              _subtitleForEvent(event),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: SelectableText(
                  encoder.convert(event.toJson()),
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static Color _badgeColor(ColorScheme scheme, AgUiEventType type) {
    switch (type) {
      case AgUiEventType.runError:
        return scheme.error;
      case AgUiEventType.runStarted:
      case AgUiEventType.runFinished:
        return Colors.green.shade700;
      case AgUiEventType.toolCallStart:
      case AgUiEventType.toolCallArgs:
      case AgUiEventType.toolCallEnd:
      case AgUiEventType.toolCallResult:
        return Colors.deepPurple;
      case AgUiEventType.stateSnapshot:
      case AgUiEventType.stateDelta:
        return Colors.teal.shade700;
      case AgUiEventType.custom:
        return Colors.orange.shade800;
      default:
        return scheme.primary;
    }
  }

  static String _subtitleForEvent(AgUiEvent event) {
    if (event.toolName != null) return 'tool: ${event.toolName}';
    if (event.customName != null) return 'custom: ${event.customName}';
    if (event.stepName != null) return 'step: ${event.stepName}';
    if (event.delta != null) return event.delta!;
    if (event.errorMessage != null) return event.errorMessage!;
    if (event.patchOps.isNotEmpty) {
      return '${event.patchOps.length} patch op(s)';
    }
    return event.timestamp.toIso8601String();
  }
}

class _SurfacesTab extends StatelessWidget {
  const _SurfacesTab({required this.agent, required this.encoder});

  final AiAgentProvider agent;
  final JsonEncoder encoder;

  @override
  Widget build(BuildContext context) {
    final surfaces = agent.activeSurfaces.values.toList(growable: false);
    if (surfaces.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('No A2UI surfaces rendered in this session yet.'),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: surfaces.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final s = surfaces[index];
        return Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.title ?? s.surfaceId,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  'surfaceId: ${s.surfaceId} • root: ${s.rootId} • ${s.components.length} components',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                SelectableText(
                  encoder.convert(s.dataModel),
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
