class PickedBackupFile {
  const PickedBackupFile({required this.name, required this.content});

  final String name;
  final String content;
}

class BackupFileSaveOutcome {
  const BackupFileSaveOutcome({required this.saved, required this.message});

  final bool saved;
  final String message;
}
