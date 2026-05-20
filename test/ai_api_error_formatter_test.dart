import 'package:benchvault/src/ai_api_error_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('summarizes JSON error bodies without leaking API keys', () {
    final summary = summarizeAiApiError(
      '{"error":{"message":"Model gpt-x is not available for sk-secret123",'
      '"code":"model_not_found","type":"invalid_request_error"}}',
    );

    expect(summary, contains('Model gpt-x is not available'));
    expect(summary, contains('code: model_not_found'));
    expect(summary, contains('type: invalid_request_error'));
    expect(summary, isNot(contains('sk-secret123')));
    expect(summary, contains('sk-...'));
  });

  test('redacts bearer tokens in raw error text', () {
    final summary = summarizeAiApiError(
      'Bad Authorization: Bearer abc.def/ghi+jkl=',
    );

    expect(summary, 'Bad Authorization: Bearer ...');
  });

  test('identifies default-model access errors as fallback candidates', () {
    final error = AiApiHttpException(
      400,
      '{"error":{"message":"The model gpt-5.5 does not exist or you do not have access to it."}}',
    );

    expect(isLikelyModelAvailabilityError(error), isTrue);
  });

  test('does not treat unrelated API errors as model fallback candidates', () {
    final error = AiApiHttpException(
      400,
      '{"error":{"message":"Unsupported parameter: temperature."}}',
    );

    expect(isLikelyModelAvailabilityError(error), isFalse);
  });

  test('sanitizes lone surrogate code units before JSON encoding', () {
    final sanitized = sanitizeAiApiText('valid \uD83D\uDC1F bad \uD800 tail');

    expect(sanitized, contains('valid'));
    expect(sanitized, contains('bad ? tail'));
    expect(sanitized.runes, isNot(contains(0xD800)));
  });
}
