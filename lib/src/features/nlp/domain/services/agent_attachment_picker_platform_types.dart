import 'package:flutter/foundation.dart';

/// Raw file payload returned by a platform attachment picker.
@immutable
class PickedAgentFile {
  const PickedAgentFile({
    required this.name,
    required this.bytes,
    this.mimeType,
  });

  final String name;
  final Uint8List bytes;
  final String? mimeType;
}
