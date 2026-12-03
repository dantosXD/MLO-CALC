import 'package:loan_ranger/src/features/settings/domain/services/backup_file_io_types.dart';

bool get supportsDirectFileSave => false;
bool get supportsFileUpload => false;
bool get supportsShareFile => false;

Future<BackupFileSaveOutcome> saveBackupFile({
  required String fileName,
  required String content,
  required String mimeType,
}) async {
  return const BackupFileSaveOutcome(
    saved: false,
    message: 'Direct file saving is not supported on this platform.',
  );
}

Future<void> shareBackupFile({
  required String fileName,
  required String content,
  required String mimeType,
  String? subject,
}) async {
  throw UnsupportedError('Sharing files is not supported on this platform.');
}

Future<PickedBackupFile?> pickBackupFile() async {
  return null;
}
