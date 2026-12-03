import 'package:loan_ranger/src/features/nlp/domain/services/agent_attachment_picker_platform_types.dart';

bool get platformSupportsCamera => false;

Future<List<PickedAgentFile>> platformPickFiles({
  required int maxBytes,
  required int maxCount,
}) async {
  return const <PickedAgentFile>[];
}

Future<PickedAgentFile?> platformCapturePhoto({required int maxBytes}) async {
  return null;
}
