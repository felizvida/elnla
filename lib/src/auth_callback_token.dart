import 'dart:convert';
import 'dart:math';

String newLabArchivesCallbackPath({Random? random}) {
  final rng = random ?? Random.secure();
  final bytes = List<int>.generate(18, (_) => rng.nextInt(256));
  final token = base64UrlEncode(bytes).replaceAll('=', '');
  return '/labarchives_callback/$token';
}

bool isExpectedLabArchivesCallback(Uri uri, String expectedPath) {
  return uri.path == expectedPath;
}
