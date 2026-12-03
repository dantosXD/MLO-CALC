import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:loan_ranger/src/features/settings/domain/services/backup_file_io_types.dart';
import 'package:share_plus/share_plus.dart';

const MethodChannel _backupFilesChannel = MethodChannel(
  'com.loanranger.calculator/backup_files',
);

bool get supportsDirectFileSave => Platform.isAndroid;
bool get supportsFileUpload => Platform.isAndroid;
bool get supportsShareFile => true;

Future<BackupFileSaveOutcome> saveBackupFile({
  required String fileName,
  required String content,
  required String mimeType,
}) async {
  if (Platform.isAndroid) {
    final saved = await _backupFilesChannel.invokeMethod<bool>(
      'saveTextFile',
      <String, dynamic>{
        'fileName': fileName,
        'mimeType': mimeType,
        'content': content,
      },
    );
    if (saved == true) {
      return BackupFileSaveOutcome(saved: true, message: 'Saved $fileName');
    }
    return const BackupFileSaveOutcome(saved: false, message: 'Save canceled.');
  }

  await shareBackupFile(
    fileName: fileName,
    content: content,
    mimeType: mimeType,
  );
  return BackupFileSaveOutcome(saved: true, message: 'Shared $fileName');
}

Future<void> shareBackupFile({
  required String fileName,
  required String content,
  required String mimeType,
  String? subject,
}) async {
  final bytes = Uint8List.fromList(utf8.encode(content));
  final file = XFile.fromData(bytes, mimeType: mimeType, name: fileName);
  await SharePlus.instance.share(
    ShareParams(
      files: <XFile>[file],
      subject: subject ?? 'MLO-Calc Backup ($fileName)',
    ),
  );
}

Future<PickedBackupFile?> pickBackupFile() async {
  if (!Platform.isAndroid) {
    return null;
  }

  final result = await _backupFilesChannel.invokeMapMethod<String, dynamic>(
    'pickTextFile',
  );
  if (result == null) return null;
  final content = result['content'];
  if (content is! String) return null;
  final name = (result['name'] as String?) ?? 'backup.json';
  return PickedBackupFile(name: name, content: content);
}
