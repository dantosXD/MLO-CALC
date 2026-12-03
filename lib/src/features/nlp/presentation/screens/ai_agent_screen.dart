import 'package:flutter/material.dart';
import 'package:loan_ranger/src/core/navigation/app_router.dart';
import 'package:loan_ranger/src/features/nlp/application/providers/ai_agent_provider.dart';
import 'package:loan_ranger/src/features/nlp/application/providers/nlp_settings_provider.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/a2ui_models.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/ai_agent_models.dart';
import 'package:loan_ranger/src/features/nlp/domain/models/ai_model_config.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/agent_attachment_picker.dart';
import 'package:loan_ranger/src/features/nlp/presentation/widgets/a2ui_surface_renderer.dart';
import 'package:loan_ranger/src/features/nlp/presentation/widgets/agui_inspector_sheet.dart';
import 'package:loan_ranger/src/features/settings/presentation/screens/settings_screen.dart';
import 'package:provider/provider.dart';

/// Full-screen conversational AI Agent capable of reading images/PDFs and
/// immediately configuring any feature, program, template, skill, or setting.
class AiAgentScreen extends StatelessWidget {
  const AiAgentScreen({super.key, this.attachmentPicker});

  final AgentAttachmentPicker? attachmentPicker;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<NlpSettingsProvider>();
    final agent = context.watch<AiAgentProvider>();
    final modelOption = AiModelCatalog.describe(
      settings.modelConfig.modelId,
      settings.availableModels,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Agent'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Chip(
              avatar: Icon(
                settings.hasKey ? Icons.auto_awesome : Icons.key_off_outlined,
                size: 16,
              ),
              label: Text(
                settings.hasKey ? modelOption.displayName : 'No API Key',
                style: const TextStyle(fontSize: 12),
              ),
              visualDensity: VisualDensity.compact,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.terminal_outlined),
            tooltip: 'AG-UI Inspector',
            onPressed: () => AgUiInspectorSheet.show(context),
          ),
          IconButton(
            icon: const Icon(Icons.delete_sweep_outlined),
            tooltip: 'New chat',
            onPressed: agent.isRunning || agent.messages.isEmpty
                ? null
                : () => agent.clearConversation(),
          ),
        ],
      ),
      body: AiAgentChatView(attachmentPicker: attachmentPicker),
    );
  }
}

/// Reusable conversational AI Agent panel embedded in [AiAgentScreen] and
/// [AiStudioScreen].
class AiAgentChatView extends StatefulWidget {
  const AiAgentChatView({
    super.key,
    this.embedded = false,
    this.attachmentPicker,
  });

  final bool embedded;
  final AgentAttachmentPicker? attachmentPicker;

  @override
  State<AiAgentChatView> createState() => _AiAgentChatViewState();
}

class _AiAgentChatViewState extends State<AiAgentChatView> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<AiAgentAttachment> _pendingAttachments = <AiAgentAttachment>[];

  late final AgentAttachmentPicker _picker;
  int _lastObservedCount = 0;
  bool _lastRunningState = false;

  @override
  void initState() {
    super.initState();
    _picker = widget.attachmentPicker ?? AgentAttachmentPicker();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Provider.of<AiAgentProvider?>(context, listen: false)?.load();
      Provider.of<NlpSettingsProvider?>(context, listen: false)?.load();
    });
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _pickFiles({String? prefillIfEmpty}) async {
    try {
      final picked = await _picker.pickImagesAndPdfs();
      if (!mounted || picked.isEmpty) return;
      _addPendingAttachments(picked);
      if (prefillIfEmpty != null && _textController.text.trim().isEmpty) {
        _textController.text = prefillIfEmpty;
        _textController.selection = TextSelection.collapsed(
          offset: prefillIfEmpty.length,
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not attach file: $e')));
    }
  }

  Future<void> _capturePhoto() async {
    try {
      final photo = await _picker.capturePhoto();
      if (!mounted || photo == null) return;
      _addPendingAttachments(<AiAgentAttachment>[photo]);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Camera capture failed: $e')));
    }
  }

  void _addPendingAttachments(List<AiAgentAttachment> items) {
    final remaining =
        AgentAttachmentPicker.maxAttachmentsPerMessage -
        _pendingAttachments.length;
    if (remaining <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Up to ${AgentAttachmentPicker.maxAttachmentsPerMessage} files can be attached per message.',
          ),
        ),
      );
      return;
    }

    setState(() {
      _pendingAttachments.addAll(items.take(remaining));
    });
    if (items.length > remaining) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Only the first ${AgentAttachmentPicker.maxAttachmentsPerMessage} attachments were kept.',
          ),
        ),
      );
    }
  }

  Future<void> _send([String? overrideText]) async {
    final agent = context.read<AiAgentProvider>();
    if (agent.isRunning) return;

    final text = (overrideText ?? _textController.text).trim();
    final attachments = overrideText == null
        ? List<AiAgentAttachment>.from(_pendingAttachments)
        : const <AiAgentAttachment>[];
    if (text.isEmpty && attachments.isEmpty) return;

    if (overrideText == null) {
      _textController.clear();
      setState(() => _pendingAttachments.clear());
    }

    await agent.sendMessage(text, attachments: attachments);
    _scrollToBottom();
  }

  void _prefillPrompt(String prompt) {
    _textController.text = prompt;
    _textController.selection = TextSelection.collapsed(offset: prompt.length);
  }

  Future<void> _openSettings() async {
    final router = Provider.of<AppRouter?>(context, listen: false);
    if (router != null && router.navigatorKey.currentState != null) {
      await router.openSettings();
      return;
    }
    if (!mounted) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));
  }

  Future<void> _openFeature(String featureId) async {
    final router = Provider.of<AppRouter?>(context, listen: false);
    if (router == null) return;
    if (featureId == 'settings') {
      await router.openSettings();
    } else if (featureId == 'arm_wizard') {
      await router.openArmWizard();
    } else {
      await router.openFeatureById(featureId);
    }
  }

  Future<void> _undoMessage(String messageId) async {
    final agent = context.read<AiAgentProvider>();
    final reverted = await agent.undoMessageChanges(messageId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          reverted
              ? 'Reverted changes from that agent turn.'
              : 'Undo snapshot is no longer available.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final agent = context.watch<AiAgentProvider>();
    final settings = context.watch<NlpSettingsProvider>();
    final messages = agent.messages;

    if (messages.length != _lastObservedCount ||
        agent.isRunning != _lastRunningState) {
      _lastObservedCount = messages.length;
      _lastRunningState = agent.isRunning;
      _scrollToBottom();
    }

    final scheme = Theme.of(context).colorScheme;
    final canSend =
        !agent.isRunning &&
        (_textController.text.trim().isNotEmpty ||
            _pendingAttachments.isNotEmpty);

    return Column(
      children: [
        if (widget.embedded && messages.isNotEmpty)
          Material(
            color: scheme.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Row(
                children: [
                  Icon(Icons.auto_awesome, size: 16, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Full-App Autonomous Agent',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => AgUiInspectorSheet.show(context),
                    icon: const Icon(Icons.terminal_outlined, size: 16),
                    label: const Text('Inspector'),
                  ),
                  TextButton.icon(
                    onPressed: agent.isRunning
                        ? null
                        : () => agent.clearConversation(),
                    icon: const Icon(Icons.delete_sweep_outlined, size: 16),
                    label: const Text('New Chat'),
                  ),
                ],
              ),
            ),
          ),
        if (!settings.hasKey &&
            settings.modelConfig.agUiEndpointUrl.trim().isEmpty)
          Material(
            color: scheme.tertiaryContainer,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    Icons.vpn_key_outlined,
                    size: 18,
                    color: scheme.onTertiaryContainer,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Add your Gemini API key in Settings to use the AI Agent and image/rate-sheet import.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onTertiaryContainer,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: _openSettings,
                    child: const Text('Configure API Key'),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: messages.isEmpty
              ? _AgentWelcomeView(
                  onImportImage: () => _pickFiles(
                    prefillIfEmpty:
                        'Extract all loan programs and rates from this image and set them up in the app.',
                  ),
                  onPrefill: _prefillPrompt,
                  onQuickSend: (prompt) => _send(prompt),
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
                  itemCount: messages.length + (agent.isRunning ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index >= messages.length) {
                      return _StreamingAssistantBubble(
                        status: agent.liveStatus ?? 'Thinking...',
                        streamingText: agent.streamingText,
                        liveActions: agent.liveTurnActions,
                      );
                    }
                    final msg = messages[index];
                    return _MessageBubble(
                      message: msg,
                      activeSurfaces: agent.activeSurfaces,
                      agentRunning: agent.isRunning,
                      onOpenFeature: _openFeature,
                      onUndo: () => _undoMessage(msg.id),
                      onSurfaceDataChanged: agent.updateSurfaceData,
                      onSurfaceUserAction: agent.dispatchA2UiAction,
                    );
                  },
                ),
        ),
        const Divider(height: 1),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_pendingAttachments.isNotEmpty) ...[
                  SizedBox(
                    height: 68,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _pendingAttachments.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, idx) {
                        final att = _pendingAttachments[idx];
                        return _PendingAttachmentTile(
                          attachment: att,
                          onRemove: () {
                            setState(() => _pendingAttachments.removeAt(idx));
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      tooltip: 'Attach image or PDF',
                      onPressed: agent.isRunning ? null : () => _pickFiles(),
                    ),
                    if (_picker.supportsCamera)
                      IconButton(
                        icon: const Icon(Icons.camera_alt_outlined),
                        tooltip: 'Take photo',
                        onPressed: agent.isRunning ? null : _capturePhoto,
                      ),
                    Expanded(
                      child: TextField(
                        controller: _textController,
                        minLines: 1,
                        maxLines: 5,
                        textInputAction: TextInputAction.newline,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          hintText:
                              'Tell the agent what to set up, or attach a rate sheet...',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(18)),
                          ),
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton.filled(
                      icon: const Icon(Icons.send_rounded),
                      tooltip: 'Send',
                      onPressed: canSend ? () => _send() : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _AgentWelcomeView extends StatelessWidget {
  const _AgentWelcomeView({
    required this.onImportImage,
    required this.onPrefill,
    required this.onQuickSend,
  });

  final VoidCallback onImportImage;
  final ValueChanged<String> onPrefill;
  final ValueChanged<String> onQuickSend;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 12),
        Center(
          child: CircleAvatar(
            radius: 30,
            backgroundColor: scheme.primaryContainer,
            child: Icon(
              Icons.auto_awesome,
              size: 30,
              color: scheme.onPrimaryContainer,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'MLO-Calc AI Agent',
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Text(
          'Chat naturally or attach rate sheets & loan program images to immediately set up loan programs, templates, AI skills, branding, and settings.',
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 20),
        Text(
          'Quick Actions',
          style: Theme.of(
            context,
          ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
              avatar: const Icon(Icons.image_outlined, size: 18),
              label: const Text('Import Loan Programs from Image'),
              onPressed: onImportImage,
            ),
            ActionChip(
              avatar: const Icon(Icons.badge_outlined, size: 18),
              label: const Text('Setup MLO Profile & Branding'),
              onPressed: () => onPrefill(
                'Set up my MLO profile: Name: , NMLS#: , Company: , Phone: , Email: , Accent Color: #0891B2',
              ),
            ),
            ActionChip(
              avatar: const Icon(Icons.sms_outlined, size: 18),
              label: const Text('Create SMS & Email Quote Templates'),
              onPressed: () => onQuickSend(
                'Create clean custom SMS and Email quote templates using my MLO profile details and assign them to the SMS and Email channels.',
              ),
            ),
            ActionChip(
              avatar: const Icon(Icons.psychology_outlined, size: 18),
              label: const Text('Create Custom Underwriting Skill'),
              onPressed: () => onPrefill(
                'Create a pinned AI skill named "Condition Scrub Checklist" in Underwriting that checks {{programName}}, {{loanAmount}}, {{interestRate}}, and {{piti}} for red flags.',
              ),
            ),
            ActionChip(
              avatar: const Icon(Icons.dark_mode_outlined, size: 18),
              label: const Text('Switch to Dark Mode & Modern Layout'),
              onPressed: () => onQuickSend(
                'Switch the app to Dark Mode and Modern calculator layout.',
              ),
            ),
            ActionChip(
              avatar: const Icon(Icons.calculate_outlined, size: 18),
              label: const Text('Run \$450k FHA Quote @ 6.25%'),
              onPressed: () => onQuickSend(
                'Set up an FHA 30-Year quote for a \$450,000 purchase price with 3.5% down at 6.25% for 30 years and calculate the payment.',
              ),
            ),
            ActionChip(
              avatar: const Icon(Icons.widgets_outlined, size: 18),
              label: const Text('Interactive Loan Builder (A2UI)'),
              onPressed: () => onQuickSend(
                'Render an interactive A2UI loan scenario builder card with sliders for Purchase Price, Down Payment %, and Interest Rate, plus an Apply to Calculator button.',
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.activeSurfaces,
    required this.agentRunning,
    required this.onOpenFeature,
    required this.onUndo,
    required this.onSurfaceDataChanged,
    required this.onSurfaceUserAction,
  });

  final AiAgentMessage message;
  final Map<String, A2UiSurfaceState> activeSurfaces;
  final bool agentRunning;
  final ValueChanged<String> onOpenFeature;
  final VoidCallback onUndo;
  final void Function(String surfaceId, String path, dynamic value)
  onSurfaceDataChanged;
  final ValueChanged<A2UiUserAction> onSurfaceUserAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (message.role == AiAgentRole.system) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              message.text,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        ),
      );
    }

    final isUser = message.role == AiAgentRole.user;
    final bgColor = isUser
        ? scheme.primaryContainer
        : (message.isError
              ? scheme.errorContainer
              : scheme.surfaceContainerHighest);
    final fgColor = isUser
        ? scheme.onPrimaryContainer
        : (message.isError ? scheme.onErrorContainer : scheme.onSurface);

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(isUser ? 16 : 4),
              bottomRight: Radius.circular(isUser ? 4 : 16),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (message.attachments.isNotEmpty) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final att in message.attachments)
                      _MessageAttachmentPreview(attachment: att),
                  ],
                ),
                const SizedBox(height: 8),
              ],
              if (message.text.isNotEmpty)
                SelectableText(
                  message.text,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: fgColor),
                ),
              for (final surface in message.surfaces)
                A2UiSurfaceRenderer(
                  surface: activeSurfaces[surface.surfaceId] ?? surface,
                  enabled: !agentRunning,
                  onDataChanged: (path, val) =>
                      onSurfaceDataChanged(surface.surfaceId, path, val),
                  onUserAction: onSurfaceUserAction,
                ),
              if (message.actions.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: scheme.surface.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Applied Actions (${message.actions.length})',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 6),
                      for (final action in message.actions)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: [
                              Icon(
                                action.success
                                    ? Icons.check_circle
                                    : Icons.error_outline,
                                size: 16,
                                color: action.success
                                    ? Colors.green.shade700
                                    : scheme.error,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  action.summary,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                              if (action.targetFeatureId != null)
                                TextButton(
                                  onPressed: () =>
                                      onOpenFeature(action.targetFeatureId!),
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                  ),
                                  child: const Text('View'),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              if (message.hasUndoSnapshot && !message.isUndone) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: onUndo,
                    icon: const Icon(Icons.undo, size: 16),
                    label: const Text('Undo changes'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
              ] else if (message.isUndone) ...[
                const SizedBox(height: 6),
                Text(
                  'Changes reverted',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MessageAttachmentPreview extends StatelessWidget {
  const _MessageAttachmentPreview({required this.attachment});

  final AiAgentAttachment attachment;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (attachment.isImage && attachment.hasBytes) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.memory(
          attachment.bytes!,
          width: 110,
          height: 110,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _fallbackChip(context, scheme),
        ),
      );
    }
    return _fallbackChip(context, scheme);
  }

  Widget _fallbackChip(BuildContext context, ColorScheme scheme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            attachment.isPdf ? Icons.picture_as_pdf : Icons.image_outlined,
            size: 16,
            color: scheme.primary,
          ),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: Text(
              attachment.name,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingAttachmentTile extends StatelessWidget {
  const _PendingAttachmentTile({
    required this.attachment,
    required this.onRemove,
  });

  final AiAgentAttachment attachment;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: attachment.isImage && attachment.hasBytes ? 64 : 136,
          height: 64,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: scheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: attachment.isImage && attachment.hasBytes
              ? Image.memory(
                  attachment.bytes!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const Icon(Icons.image_outlined),
                )
              : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      Icon(
                        attachment.isPdf
                            ? Icons.picture_as_pdf
                            : Icons.insert_drive_file_outlined,
                        size: 20,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          attachment.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                    ],
                  ),
                ),
        ),
        Positioned(
          top: -4,
          right: -4,
          child: Material(
            color: scheme.inverseSurface,
            shape: const CircleBorder(),
            child: InkWell(
              onTap: onRemove,
              customBorder: const CircleBorder(),
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Icon(
                  Icons.close,
                  size: 13,
                  color: scheme.onInverseSurface,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StreamingAssistantBubble extends StatelessWidget {
  const _StreamingAssistantBubble({
    required this.status,
    required this.streamingText,
    required this.liveActions,
  });

  final String status;
  final String streamingText;
  final List<AiAgentActionRecord> liveActions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
              bottomLeft: Radius.circular(4),
              bottomRight: Radius.circular(16),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (streamingText.trim().isNotEmpty) ...[
                SelectableText(
                  streamingText,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
              ],
              if (liveActions.isNotEmpty) ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final action in liveActions)
                      Chip(
                        avatar: Icon(
                          action.success
                              ? Icons.check_circle
                              : Icons.error_outline,
                          size: 14,
                          color: action.success
                              ? Colors.green.shade700
                              : scheme.error,
                        ),
                        label: Text(
                          action.summary,
                          style: const TextStyle(fontSize: 11),
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      status,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
