import 'dart:convert';
import 'dart:typed_data';

Uint8List? decodeProfileImage(Object? content) {
  if (content is! String || content.trim().isEmpty) return null;
  try {
    return base64Decode(content.trim());
  } on FormatException {
    return null;
  }
}
