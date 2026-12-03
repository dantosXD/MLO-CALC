import 'package:loan_ranger/src/features/nlp/domain/models/ai_agent_models.dart';
import 'package:loan_ranger/src/features/nlp/domain/services/agent_attachment_picker_platform_stub.dart'
    if (dart.library.js_interop) 'package:loan_ranger/src/features/nlp/domain/services/agent_attachment_picker_platform_web.dart'
    if (dart.library.io) 'package:loan_ranger/src/features/nlp/domain/services/agent_attachment_picker_platform_io.dart';
import 'package:uuid/uuid.dart';

/// Cross-platform picker for attaching loan program images, rate sheets,
/// logos, and PDFs to AI Agent messages without extra external plugins.
class AgentAttachmentPicker {
  static const int maxFileBytes = 15 * 1024 * 1024;
  static const int maxAttachmentsPerMessage = 5;
  static const Uuid _uuid = Uuid();

  /// Camera capture is available on Android devices.
  bool get supportsCamera => platformSupportsCamera;

  /// Opens the platform file/photo picker for images and PDF documents.
  Future<List<AiAgentAttachment>> pickImagesAndPdfs() async {
    final files = await platformPickFiles(
      maxBytes: maxFileBytes,
      maxCount: maxAttachmentsPerMessage,
    );
    return files
        .map(
          (file) => AiAgentAttachment(
            id: _uuid.v4(),
            name: file.name,
            mimeType: inferMimeType(file.name, file.mimeType),
            bytes: file.bytes,
            sizeBytes: file.bytes.length,
          ),
        )
        .toList(growable: false);
  }

  /// Captures a photo from the mobile camera (Android).
  Future<AiAgentAttachment?> capturePhoto() async {
    if (!supportsCamera) return null;
    final file = await platformCapturePhoto(maxBytes: maxFileBytes);
    if (file == null) return null;
    return AiAgentAttachment(
      id: _uuid.v4(),
      name: file.name,
      mimeType: inferMimeType(file.name, file.mimeType),
      bytes: file.bytes,
      sizeBytes: file.bytes.length,
    );
  }

  /// Infers an accurate Gemini-compatible MIME type from filename or platform type.
  static String inferMimeType(String filename, String? platformMimeType) {
    final normalizedPlatform = platformMimeType?.trim().toLowerCase() ?? '';
    if (normalizedPlatform.startsWith('image/') ||
        normalizedPlatform == 'application/pdf') {
      return normalizedPlatform == 'image/jpg'
          ? 'image/jpeg'
          : normalizedPlatform;
    }

    final lower = filename.trim().toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.heic') || lower.endsWith('.heif')) return 'image/heic';
    if (lower.endsWith('.pdf')) return 'application/pdf';
    return 'image/png';
  }
}
