import 'dart:convert';

class AiApiHttpException implements Exception {
  AiApiHttpException(this.statusCode, this.responseBody)
    : summary = summarizeAiApiError(responseBody);

  final int statusCode;
  final String responseBody;
  final String summary;

  @override
  String toString() => 'HTTP $statusCode: $summary';
}

String summarizeAiApiError(String responseBody) {
  final cleanBody = responseBody.trim();
  if (cleanBody.isEmpty) {
    return 'Empty response from AI service.';
  }
  try {
    final decoded = jsonDecode(cleanBody);
    final message = _messageFromDecodedJson(decoded);
    if (message != null && message.trim().isNotEmpty) {
      return redactAiApiSensitiveText(message.trim());
    }
  } catch (_) {
    // Fall through to the redacted raw response.
  }
  return redactAiApiSensitiveText(cleanBody);
}

bool isLikelyModelAvailabilityError(Object error) {
  if (error is! AiApiHttpException) {
    return false;
  }
  if (error.statusCode != 400 && error.statusCode != 404) {
    return false;
  }
  final lower = '${error.summary} ${error.responseBody}'.toLowerCase();
  return lower.contains('model') &&
      (lower.contains('not found') ||
          lower.contains('does not exist') ||
          lower.contains('not available') ||
          lower.contains('no access') ||
          lower.contains('access') ||
          lower.contains('unsupported'));
}

String redactAiApiSensitiveText(String value) {
  var redacted = value.replaceAll(RegExp(r'sk-[A-Za-z0-9_-]+'), 'sk-...');
  redacted = redacted.replaceAll(
    RegExp(r'Bearer\s+[A-Za-z0-9._~+/=-]+', caseSensitive: false),
    'Bearer ...',
  );
  return redacted;
}

String sanitizeAiApiText(String value) {
  final buffer = StringBuffer();
  for (var index = 0; index < value.length; index++) {
    final codeUnit = value.codeUnitAt(index);
    if (_isHighSurrogate(codeUnit)) {
      if (index + 1 < value.length) {
        final next = value.codeUnitAt(index + 1);
        if (_isLowSurrogate(next)) {
          final codePoint =
              0x10000 + ((codeUnit - 0xD800) << 10) + (next - 0xDC00);
          buffer.writeCharCode(codePoint);
          index++;
          continue;
        }
      }
      buffer.write('?');
      continue;
    }
    if (_isLowSurrogate(codeUnit)) {
      buffer.write('?');
      continue;
    }
    buffer.writeCharCode(codeUnit);
  }
  return buffer.toString();
}

bool _isHighSurrogate(int codeUnit) => codeUnit >= 0xD800 && codeUnit <= 0xDBFF;

bool _isLowSurrogate(int codeUnit) => codeUnit >= 0xDC00 && codeUnit <= 0xDFFF;

String? _messageFromDecodedJson(Object? decoded) {
  if (decoded is String) {
    return decoded;
  }
  if (decoded is List<Object?>) {
    for (final item in decoded) {
      final message = _messageFromDecodedJson(item);
      if (message != null && message.trim().isNotEmpty) {
        return message;
      }
    }
    return null;
  }
  if (decoded is! Map<String, Object?>) {
    return null;
  }
  final error = decoded['error'];
  if (error is Map<String, Object?>) {
    final message = error['message']?.toString();
    final code = error['code']?.toString();
    final type = error['type']?.toString();
    final pieces = <String>[
      if (message != null && message.trim().isNotEmpty) message.trim(),
      if (code != null && code.trim().isNotEmpty) 'code: ${code.trim()}',
      if (type != null && type.trim().isNotEmpty) 'type: ${type.trim()}',
    ];
    if (pieces.isNotEmpty) {
      return pieces.join(' ');
    }
  }
  final directMessage = decoded['message']?.toString();
  if (directMessage != null && directMessage.trim().isNotEmpty) {
    return directMessage.trim();
  }
  for (final value in decoded.values) {
    final message = _messageFromDecodedJson(value);
    if (message != null && message.trim().isNotEmpty) {
      return message;
    }
  }
  return null;
}
