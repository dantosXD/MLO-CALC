import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:loan_ranger/src/features/nlp/domain/services/agent_attachment_picker_platform_types.dart';

bool get platformSupportsCamera => false;

Future<List<PickedAgentFile>> platformPickFiles({
  required int maxBytes,
  required int maxCount,
}) async {
  final document = globalContext['document'] as JSObject?;
  if (document == null) return const <PickedAgentFile>[];

  final completer = Completer<List<PickedAgentFile>>();
  final input = document.callMethod<JSObject>(
    'createElement'.toJS,
    'input'.toJS,
  );
  input['type'] = 'file'.toJS;
  input['multiple'] = true.toJS;
  input['accept'] =
      'image/png,image/jpeg,image/webp,image/gif,image/heic,application/pdf,.png,.jpg,.jpeg,.webp,.gif,.heic,.pdf'
          .toJS;
  input['style'] = 'display:none'.toJS;

  void finish(List<PickedAgentFile> result) {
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
          final length = (files?['length'] as JSNumber?)?.toDartInt ?? 0;
          if (files == null || length == 0) {
            finish(const <PickedAgentFile>[]);
            return;
          }

          final picked = <PickedAgentFile>[];
          final limit = length < maxCount ? length : maxCount;
          for (var i = 0; i < limit; i++) {
            final file = files.callMethod<JSObject?>('item'.toJS, i.toJS);
            if (file == null) continue;
            final size = (file['size'] as JSNumber?)?.toDartInt ?? 0;
            if (size <= 0 || size > maxBytes) continue;

            final name = (file['name'] as JSString?)?.toDart ?? 'attachment';
            final mime = (file['type'] as JSString?)?.toDart;
            final buffer = await (file.callMethod<JSPromise<JSArrayBuffer>>(
              'arrayBuffer'.toJS,
            )).toDart;
            final bytes = buffer.toDart.asUint8List();
            if (bytes.isEmpty || bytes.length > maxBytes) continue;

            picked.add(
              PickedAgentFile(
                name: name,
                bytes: Uint8List.fromList(bytes),
                mimeType: mime,
              ),
            );
          }
          finish(picked);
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
    ((JSAny? _) => finish(const <PickedAgentFile>[])).toJS,
  );

  final body = document['body'] as JSObject?;
  body?.callMethod<JSAny?>('appendChild'.toJS, input);
  input.callMethod<JSAny?>('click'.toJS);

  return completer.future;
}

Future<PickedAgentFile?> platformCapturePhoto({required int maxBytes}) async {
  return null;
}
