import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:loan_ranger/src/features/nlp/domain/models/agui_events.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/nlp_calculator_service.dart';

/// HTTP + SSE client implementing the standard AG-UI `RunAgentInput` POST
/// stream protocol for connecting to external AG-UI-compliant agent backends.
class AgUiStreamClient {
  AgUiStreamClient({http.Client? httpClient})
    : _httpClient = httpClient ?? http.Client(),
      _ownsHttpClient = httpClient == null;

  final http.Client _httpClient;
  final bool _ownsHttpClient;

  Stream<AgUiEvent> runAgent({
    required String endpointUrl,
    required String threadId,
    required String runId,
    required List<Map<String, dynamic>> messages,
    required Map<String, dynamic> state,
    required List<Map<String, dynamic>> tools,
    Map<String, dynamic>? forwardedProps,
    Map<String, String>? extraHeaders,
  }) async* {
    final uri = Uri.parse(endpointUrl.trim());
    final request = http.Request('POST', uri)
      ..headers.addAll(<String, String>{
        'Content-Type': 'application/json',
        'Accept': 'text/event-stream',
        ...?extraHeaders,
      })
      ..body = jsonEncode(<String, dynamic>{
        'threadId': threadId,
        'runId': runId,
        'state': state,
        'messages': messages,
        'tools': tools,
        'context': const <Map<String, dynamic>>[],
        if (forwardedProps != null) 'forwardedProps': forwardedProps,
      });

    final streamed = await _httpClient
        .send(request)
        .timeout(const Duration(seconds: 60));

    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      final errBody = await streamed.stream.bytesToString();
      throw HttpExceptionMessage(
        'AG-UI endpoint error (${streamed.statusCode}): $errBody',
      );
    }

    yield* AgUiSseParser.parseByteStream(streamed.stream);
  }

  void dispose() {
    if (_ownsHttpClient) {
      _httpClient.close();
    }
  }
}
