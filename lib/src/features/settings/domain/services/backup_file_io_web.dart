import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:loan_ranger/src/features/settings/domain/services/backup_file_io_types.dart';

bool get supportsDirectFileSave => true;
bool get supportsFileUpload => true;
bool get supportsShareFile => false;

Future<BackupFileSaveOutcome> saveBackupFile({
  required String fileName,
  required String content,
  required String mimeType,
}) async {
  final document = globalContext['document'] as JSObject?;
  final urlApi = globalContext['URL'] as JSObject?;
  final blobCtor = globalContext['Blob'] as JSFunction?;
  if (document == null || urlApi == null || blobCtor == null) {
    return const BackupFileSaveOutcome(
      saved: false,
      message: 'Browser download API is unavailable.',
    );
  }

  final parts = <JSAny>[content.toJS].toJS;
  final options = JSObject()..['type'] = mimeType.toJS;
  final blob = blobCtor.callAsConstructor<JSObject>(parts, options);
  final objectUrl = urlApi.callMethod<JSString>('createObjectURL'.toJS, blob);

  final anchor = document.callMethod<JSObject>('createElement'.toJS, 'a'.toJS);
  anchor['href'] = objectUrl;
  anchor['download'] = fileName.toJS;
  anchor['style'] = 'display:none'.toJS;

  final body = document['body'] as JSObject?;
  body?.callMethod<JSAny?>('appendChild'.toJS, anchor);
  anchor.callMethod<JSAny?>('click'.toJS);
  anchor.callMethod<JSAny?>('remove'.toJS);
  urlApi.callMethod<JSAny?>('revokeObjectURL'.toJS, objectUrl);

  return BackupFileSaveOutcome(saved: true, message: 'Downloaded $fileName');
}

Future<void> shareBackupFile({
  required String fileName,
  required String content,
  required String mimeType,
  String? subject,
}) async {
  await saveBackupFile(
    fileName: fileName,
    content: content,
    mimeType: mimeType,
  );
}

Future<PickedBackupFile?> pickBackupFile() async {
  final document = globalContext['document'] as JSObject?;
  if (document == null) return null;

  final completer = Completer<PickedBackupFile?>();
  final input = document.callMethod<JSObject>(
    'createElement'.toJS,
    'input'.toJS,
  );
  input['type'] = 'file'.toJS;
  input['accept'] =
      '.json,.yaml,.yml,application/json,application/x-yaml,text/yaml,text/plain'
          .toJS;
  input['style'] = 'display:none'.toJS;

  void finish(PickedBackupFile? result) {
    input.callMethod<JSAny?>('remove'.toJS);
    if (!completer.isCompleted) {
      completer.complete(result);
    }
  }

  input.callMethod<JSAny?>(
    'addEventListener'.toJS,
    'change'.toJS,
    ((JSAny? _) {
      unawaited(() async {
        try {
          final files = input['files'] as JSObject?;
          final file = files?.callMethod<JSObject?>('item'.toJS, 0.toJS);
          if (file == null) {
            finish(null);
            return;
          }
          final name = (file['name'] as JSString?)?.toDart ?? 'backup.json';
          final text = await (file.callMethod<JSPromise<JSString>>(
            'text'.toJS,
          )).toDart;
          finish(PickedBackupFile(name: name, content: text.toDart));
        } catch (e) {
          input.callMethod<JSAny?>('remove'.toJS);
          if (!completer.isCompleted) {
            completer.completeError(e);
          }
        }
      }());
    }).toJS,
  );

  input.callMethod<JSAny?>(
    'addEventListener'.toJS,
    'cancel'.toJS,
    ((JSAny? _) => finish(null)).toJS,
  );

  final body = document['body'] as JSObject?;
  body?.callMethod<JSAny?>('appendChild'.toJS, input);
  input.callMethod<JSAny?>('click'.toJS);

  return completer.future;
}
