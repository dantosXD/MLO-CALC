import 'dart:io';

import 'package:flutter/services.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/agent_attachment_picker_platform_types.dart';

const MethodChannel _agentAttachmentsChannel = MethodChannel(
  'com.loanranger.calculator/agent_attachments',
);

bool get platformSupportsCamera => Platform.isAndroid;

Future<List<PickedAgentFile>> platformPickFiles({
  required int maxBytes,
  required int maxCount,
}) async {
  if (Platform.isAndroid) {
    final rawList = await _agentAttachmentsChannel.invokeListMethod<dynamic>(
      'pickFiles',
      <String, dynamic>{'maxBytes': maxBytes, 'maxCount': maxCount},
    );
    if (rawList == null) return const <PickedAgentFile>[];
    final out = <PickedAgentFile>[];
    for (final item in rawList.take(maxCount)) {
      final parsed = _parseChannelFile(item, maxBytes: maxBytes);
      if (parsed != null) out.add(parsed);
    }
    return out;
  }

  if (Platform.isWindows) {
    return _pickWindowsFiles(maxBytes: maxBytes, maxCount: maxCount);
  }
  if (Platform.isMacOS) {
    return _pickMacOsFiles(maxBytes: maxBytes, maxCount: maxCount);
  }
  if (Platform.isLinux) {
    return _pickLinuxFiles(maxBytes: maxBytes, maxCount: maxCount);
  }
  return const <PickedAgentFile>[];
}

Future<PickedAgentFile?> platformCapturePhoto({required int maxBytes}) async {
  if (!Platform.isAndroid) return null;
  final raw = await _agentAttachmentsChannel.invokeMapMethod<String, dynamic>(
    'capturePhoto',
    <String, dynamic>{'maxBytes': maxBytes},
  );
  if (raw == null) return null;
  return _parseChannelFile(raw, maxBytes: maxBytes);
}

PickedAgentFile? _parseChannelFile(dynamic raw, {required int maxBytes}) {
  if (raw is! Map) return null;
  final bytesRaw = raw['bytes'];
  if (bytesRaw is! Uint8List ||
      bytesRaw.isEmpty ||
      bytesRaw.length > maxBytes) {
    return null;
  }
  final name = (raw['name'] as String?)?.trim();
  final mime = (raw['mimeType'] as String?)?.trim();
  return PickedAgentFile(
    name: (name == null || name.isEmpty) ? 'attachment' : name,
    bytes: bytesRaw,
    mimeType: mime,
  );
}

Future<List<PickedAgentFile>> _pickWindowsFiles({
  required int maxBytes,
  required int maxCount,
}) async {
  const script = r'''
Add-Type -AssemblyName System.Windows.Forms
$dlg = New-Object System.Windows.Forms.OpenFileDialog
$dlg.Title = "Select Loan Program Images or PDFs"
$dlg.Filter = "Images & PDFs (*.png;*.jpg;*.jpeg;*.webp;*.gif;*.heic;*.pdf)|*.png;*.jpg;*.jpeg;*.webp;*.gif;*.heic;*.pdf|All files (*.*)|*.*"
$dlg.Multiselect = $true
if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
  $dlg.FileNames | ForEach-Object { Write-Output $_ }
}
''';

  final result = await Process.run('powershell', <String>[
    '-NoProfile',
    '-STA',
    '-Command',
    script,
  ]);
  if (result.exitCode != 0) return const <PickedAgentFile>[];
  return _readSelectedPaths(
    (result.stdout as String).split(RegExp(r'\r?\n')),
    maxBytes: maxBytes,
    maxCount: maxCount,
  );
}

Future<List<PickedAgentFile>> _pickMacOsFiles({
  required int maxBytes,
  required int maxCount,
}) async {
  const script = '''
set chosenFiles to choose file with prompt "Select Loan Program Images or PDFs" of type {"public.image", "com.adobe.pdf"} with multiple selections allowed
set outPaths to ""
repeat with f in chosenFiles
  set outPaths to outPaths & POSIX path of f & linefeed
end repeat
return outPaths
''';
  final result = await Process.run('osascript', <String>['-e', script]);
  if (result.exitCode != 0) return const <PickedAgentFile>[];
  return _readSelectedPaths(
    (result.stdout as String).split(RegExp(r'\r?\n')),
    maxBytes: maxBytes,
    maxCount: maxCount,
  );
}

Future<List<PickedAgentFile>> _pickLinuxFiles({
  required int maxBytes,
  required int maxCount,
}) async {
  final result = await Process.run('zenity', <String>[
    '--file-selection',
    '--multiple',
    '--separator=\n',
    '--title=Select Loan Program Images or PDFs',
    '--file-filter=Images & PDFs | *.png *.jpg *.jpeg *.webp *.gif *.heic *.pdf',
  ]);
  if (result.exitCode != 0) return const <PickedAgentFile>[];
  return _readSelectedPaths(
    (result.stdout as String).split(RegExp(r'\r?\n')),
    maxBytes: maxBytes,
    maxCount: maxCount,
  );
}

Future<List<PickedAgentFile>> _readSelectedPaths(
  List<String> rawPaths, {
  required int maxBytes,
  required int maxCount,
}) async {
  final out = <PickedAgentFile>[];
  for (final rawPath in rawPaths) {
    if (out.length >= maxCount) break;
    final trimmed = rawPath.trim();
    if (trimmed.isEmpty) continue;
    final file = File(trimmed);
    if (!await file.exists()) continue;
    final length = await file.length();
    if (length <= 0 || length > maxBytes) continue;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty || bytes.length > maxBytes) continue;
    final name = file.uri.pathSegments.isNotEmpty
        ? file.uri.pathSegments.last
        : trimmed;
    out.add(PickedAgentFile(name: name, bytes: bytes));
  }
  return out;
}
