import 'package:benchvault/src/auth_callback_token.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('LabArchives callback path includes an unguessable path segment', () {
    final path = newLabArchivesCallbackPath();

    expect(path, startsWith('/labarchives_callback/'));
    expect(path.length, greaterThan('/labarchives_callback/'.length + 10));
    expect(path, isNot('/labarchives_callback'));
  });

  test('LabArchives callback validation requires exact path match', () {
    const expected = '/labarchives_callback/test-token';

    expect(
      isExpectedLabArchivesCallback(
        Uri.parse('http://127.0.0.1$expected'),
        expected,
      ),
      isTrue,
    );
    expect(
      isExpectedLabArchivesCallback(
        Uri.parse('http://127.0.0.1/labarchives_callback'),
        expected,
      ),
      isFalse,
    );
  });
}
