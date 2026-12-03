import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:loan_ranger/src/features/settings/domain/models/app_backup_bundle.dart';
import 'package:loan_ranger/src/features/settings/domain/services/app_backup_service.dart';
import 'package:loan_ranger/src/features/settings/domain/services/backup_file_io.dart';
import 'package:loan_ranger/src/features/settings/domain/services/backup_format_codec.dart';

class ExportBackupDialog extends StatefulWidget {
  const ExportBackupDialog({super.key, required this.backupService});

  final AppBackupService backupService;

  static Future<void> show(
    BuildContext context, {
    required AppBackupService backupService,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => ExportBackupDialog(backupService: backupService),
    );
  }

  @override
  State<ExportBackupDialog> createState() => _ExportBackupDialogState();
}

class _ExportBackupDialogState extends State<ExportBackupDialog> {
  BackupFormat _format = BackupFormat.json;
  final Set<BackupSection> _sections = Set<BackupSection>.from(
    BackupSection.values,
  );
  bool _busy = false;
  String? _error;

  String _buildFileName() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return 'mlo_calc_backup_$y$m$d.${_format.extension}';
  }

  Future<String?> _generateEncoded() async {
    if (_sections.isEmpty) {
      setState(() => _error = 'Select at least one section to export.');
      return null;
    }
    return widget.backupService.exportEncoded(
      format: _format,
      sections: _sections,
    );
  }

  Future<void> _copyToClipboard() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final encoded = await _generateEncoded();
      if (encoded == null) return;
      await Clipboard.setData(ClipboardData(text: encoded));
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text('Copied ${_format.label} backup to clipboard'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _error = 'Export failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveOrDownloadFile() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final encoded = await _generateEncoded();
      if (encoded == null) return;
      final fileName = _buildFileName();
      final outcome = await saveBackupFile(
        fileName: fileName,
        content: encoded,
        mimeType: _format.mimeType,
      );
      if (!mounted) return;
      if (outcome.saved) {
        Navigator.of(context).pop();
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(outcome.message),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        setState(() => _error = outcome.message);
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Export failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareFile() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final encoded = await _generateEncoded();
      if (encoded == null) return;
      final fileName = _buildFileName();
      await shareBackupFile(
        fileName: fileName,
        content: encoded,
        mimeType: _format.mimeType,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = 'Share failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isCompact = MediaQuery.sizeOf(context).width < 600;

    return AlertDialog(
      title: const Text('Export Settings & History'),
      content: SizedBox(
        width: isCompact ? double.maxFinite : 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Format', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              SegmentedButton<BackupFormat>(
                key: const Key('backup_export_format'),
                segments: const [
                  ButtonSegment(
                    value: BackupFormat.json,
                    label: Text('JSON (.json)'),
                  ),
                  ButtonSegment(
                    value: BackupFormat.yaml,
                    label: Text('YAML (.yaml)'),
                  ),
                ],
                selected: {_format},
                onSelectionChanged: _busy
                    ? null
                    : (s) => setState(() => _format = s.first),
              ),
              const SizedBox(height: 16),
              Text('Include in backup', style: theme.textTheme.labelLarge),
              const SizedBox(height: 4),
              for (final section in BackupSection.values)
                CheckboxListTile(
                  value: _sections.contains(section),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(section.label),
                  subtitle: Text(section.description),
                  onChanged: _busy
                      ? null
                      : (checked) {
                          setState(() {
                            if (checked == true) {
                              _sections.add(section);
                            } else {
                              _sections.remove(section);
                            }
                            _error = null;
                          });
                        },
                ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      size: 18,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'API keys are never included in exports.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        TextButton.icon(
          key: const Key('backup_export_copy'),
          onPressed: _busy ? null : _copyToClipboard,
          icon: const Icon(Icons.copy_outlined, size: 18),
          label: const Text('Copy'),
        ),
        if (supportsShareFile)
          OutlinedButton.icon(
            key: const Key('backup_export_share'),
            onPressed: _busy ? null : _shareFile,
            icon: const Icon(Icons.ios_share, size: 18),
            label: const Text('Share File'),
          ),
        if (supportsDirectFileSave)
          FilledButton.icon(
            key: const Key('backup_export_save'),
            onPressed: _busy ? null : _saveOrDownloadFile,
            icon: _busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_outlined, size: 18),
            label: const Text('Download / Save'),
          ),
      ],
    );
  }
}

class ImportBackupDialog extends StatefulWidget {
  const ImportBackupDialog({super.key, required this.backupService});

  final AppBackupService backupService;

  static Future<void> show(
    BuildContext context, {
    required AppBackupService backupService,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => ImportBackupDialog(backupService: backupService),
    );
  }

  @override
  State<ImportBackupDialog> createState() => _ImportBackupDialogState();
}

class _ImportBackupDialogState extends State<ImportBackupDialog> {
  final TextEditingController _rawController = TextEditingController();

  AppBackupBundle? _parsedBundle;
  BackupFormat? _detectedFormat;
  String? _fileName;
  String? _parseError;
  final Set<BackupSection> _selectedSections = <BackupSection>{};
  BackupImportMode _mode = BackupImportMode.merge;
  bool _busy = false;

  @override
  void dispose() {
    _rawController.dispose();
    super.dispose();
  }

  void _parseText(String raw, {String? fileName}) {
    if (raw.trim().isEmpty) {
      setState(() {
        _parsedBundle = null;
        _detectedFormat = null;
        _parseError = null;
        _fileName = fileName;
        _selectedSections.clear();
      });
      return;
    }

    try {
      final parsed = widget.backupService.parseEncoded(raw);
      setState(() {
        _parsedBundle = parsed.bundle;
        _detectedFormat = parsed.format;
        _fileName = fileName;
        _parseError = null;
        _selectedSections
          ..clear()
          ..addAll(parsed.bundle.availableSections);
      });
    } catch (e) {
      setState(() {
        _parsedBundle = null;
        _detectedFormat = null;
        _fileName = fileName;
        _parseError = '$e';
        _selectedSections.clear();
      });
    }
  }

  Future<void> _uploadFile() async {
    setState(() {
      _busy = true;
      _parseError = null;
    });
    try {
      final picked = await pickBackupFile();
      if (!mounted || picked == null) return;
      _rawController.text = picked.content;
      _parseText(picked.content, fileName: picked.name);
    } catch (e) {
      if (mounted) {
        setState(() => _parseError = 'Unable to read file: $e');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (!mounted) return;
    if (text.trim().isEmpty) {
      setState(() => _parseError = 'Clipboard is empty.');
      return;
    }
    _rawController.text = text;
    _parseText(text);
  }

  Future<void> _importSelected() async {
    final bundle = _parsedBundle;
    if (bundle == null || _selectedSections.isEmpty) return;

    setState(() {
      _busy = true;
      _parseError = null;
    });
    try {
      final result = await widget.backupService.importBundle(
        bundle,
        sections: _selectedSections,
        mode: _mode,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      final count = result.appliedSections.length;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            'Imported $count ${count == 1 ? 'section' : 'sections'} '
            '(${_mode.label.toLowerCase()})',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _parseError = 'Import failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isCompact = MediaQuery.sizeOf(context).width < 600;
    final bundle = _parsedBundle;

    return AlertDialog(
      title: const Text('Import / Upload Backup'),
      content: SizedBox(
        width: isCompact ? double.maxFinite : 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (supportsFileUpload)
                    FilledButton.tonalIcon(
                      key: const Key('backup_import_upload'),
                      onPressed: _busy ? null : _uploadFile,
                      icon: const Icon(Icons.upload_file_outlined),
                      label: const Text('Upload JSON / YAML File'),
                    ),
                  OutlinedButton.icon(
                    key: const Key('backup_import_paste'),
                    onPressed: _busy ? null : _pasteFromClipboard,
                    icon: const Icon(Icons.content_paste_go_outlined),
                    label: const Text('Paste Clipboard'),
                  ),
                ],
              ),
              if (_fileName != null) ...[
                const SizedBox(height: 8),
                Text(
                  'Loaded file: $_fileName',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                key: const Key('backup_import_text'),
                controller: _rawController,
                enabled: !_busy,
                maxLines: 6,
                decoration: const InputDecoration(
                  labelText: 'Backup JSON or YAML',
                  hintText:
                      'Upload a .json/.yaml file or paste backup text here',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                ),
                onChanged: (value) => _parseText(value),
              ),
              if (_parseError != null) ...[
                const SizedBox(height: 10),
                Text(
                  _parseError!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ],
              if (bundle != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer.withValues(
                      alpha: 0.35,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_circle_outline,
                        color: theme.colorScheme.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Valid ${_detectedFormat?.label ?? ''} backup '
                          '(exported ${bundle.exportedAt.toLocal().toString().split('.').first})',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text('Sections to restore', style: theme.textTheme.labelLarge),
                for (final section in bundle.availableSections)
                  CheckboxListTile(
                    value: _selectedSections.contains(section),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(section.label),
                    subtitle: Text(bundle.summaryFor(section)),
                    onChanged: _busy
                        ? null
                        : (checked) {
                            setState(() {
                              if (checked == true) {
                                _selectedSections.add(section);
                              } else {
                                _selectedSections.remove(section);
                              }
                            });
                          },
                  ),
                const SizedBox(height: 8),
                Text('Import mode', style: theme.textTheme.labelLarge),
                const SizedBox(height: 6),
                SegmentedButton<BackupImportMode>(
                  key: const Key('backup_import_mode'),
                  segments: const [
                    ButtonSegment(
                      value: BackupImportMode.merge,
                      label: Text('Merge'),
                    ),
                    ButtonSegment(
                      value: BackupImportMode.replace,
                      label: Text('Replace'),
                    ),
                  ],
                  selected: {_mode},
                  onSelectionChanged: _busy
                      ? null
                      : (s) => setState(() => _mode = s.first),
                ),
                const SizedBox(height: 4),
                Text(
                  _mode.description,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          key: const Key('backup_import_apply'),
          onPressed: (_busy || bundle == null || _selectedSections.isEmpty)
              ? null
              : _importSelected,
          icon: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.restore),
          label: const Text('Import Selected'),
        ),
      ],
    );
  }
}
