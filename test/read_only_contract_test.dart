import 'dart:io';

import 'package:benchvault/src/labarchives_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('LabArchives production endpoints are explicitly read-only', () {
    expect(
      LabArchivesClient.isReadOnlyElnOperation('notebooks', 'notebook_backup'),
      isTrue,
    );
    expect(
      LabArchivesClient.isReadOnlyElnOperation('users', 'user_access_info'),
      isTrue,
    );

    for (final endpoint in const [
      ('entries', 'add_entry'),
      ('entries', 'add_attachment'),
      ('entries', 'add_comment'),
      ('tree_tools', 'insert_node'),
      ('notebooks', 'create_notebook'),
      ('entries', 'update_entry'),
      ('entries', 'delete_entry'),
    ]) {
      expect(
        LabArchivesClient.isReadOnlyElnOperation(endpoint.$1, endpoint.$2),
        isFalse,
      );
      expect(
        () => LabArchivesClient.assertReadOnlyElnOperation(
          apiClass: endpoint.$1,
          method: endpoint.$2,
        ),
        throwsA(isA<LabArchivesException>()),
      );
    }
  });

  test('backup endpoint refuses parameters that weaken preservation', () {
    expect(
      () => LabArchivesClient.assertReadOnlyElnOperation(
        apiClass: 'notebooks',
        method: 'notebook_backup',
        paramKeys: const ['uid', 'nbid', 'json'],
      ),
      returnsNormally,
    );

    expect(
      () => LabArchivesClient.assertReadOnlyElnOperation(
        apiClass: 'notebooks',
        method: 'notebook_backup',
        paramKeys: const ['uid', 'nbid', 'json', 'no_attachments'],
      ),
      throwsA(isA<LabArchivesException>()),
    );
  });

  test('LabArchives error text redacts signed request details', () {
    final redacted = redactLabArchivesSensitiveText(
      'GET https://api.labarchives-gov.com/api/notebooks/notebook_backup'
      '?uid=42&nbid=99&akid=visible-login-id&sig=very-secret-signature'
      '&password=auth-code-value&token=abcdefghijklmnopqrstuvwxyz1234567890',
    );

    expect(redacted, contains('uid=42'));
    expect(redacted, contains('nbid=99'));
    expect(redacted, contains('akid=...'));
    expect(redacted, contains('sig=...'));
    expect(redacted, contains('password=...'));
    expect(redacted, contains('token=...'));
    expect(redacted, isNot(contains('visible-login-id')));
    expect(redacted, isNot(contains('very-secret-signature')));
    expect(redacted, isNot(contains('auth-code-value')));
    expect(redacted, isNot(contains('abcdefghijklmnopqrstuvwxyz1234567890')));
  });

  test('LabArchives downloads have connection and idle timeouts', () {
    final text = File('lib/src/labarchives_client.dart').readAsStringSync();

    expect(text, contains('connectionTimeout'));
    expect(text, contains('responseTimeout'));
    expect(text, contains('backupPreparationTimeout'));
    expect(text, contains('downloadIdleTimeout'));
    expect(text, contains('Duration(minutes: 10)'));
    expect(text, contains('timeout(_backupPreparationTimeout)'));
    expect(text, contains('response.timeout(_downloadIdleTimeout)'));
  });

  test('desktop backup preflight is platform-specific and iPad-safe', () {
    final serviceText = File('lib/src/backup_service.dart').readAsStringSync();
    final extractorText = File(
      'lib/src/archive_extractor.dart',
    ).readAsStringSync();
    final parserText = File('lib/src/backup_parser.dart').readAsStringSync();

    expect(serviceText, contains('powershell.exe'));
    expect(serviceText, contains('Get-PSDrive'));
    expect(
      serviceText,
      isNot(contains('Disk-space preflight is not implemented on Windows')),
    );
    expect(serviceText, isNot(contains('this Mac account can write')));
    expect(serviceText, contains('Platform.isIOS'));
    expect(extractorText, contains('supportsExternalExtractors'));
    expect(
      extractorText,
      contains('Archive extraction is not available on iPadOS'),
    );
    expect(
      parserText,
      contains('SQLite backup parsing is not available on iPadOS'),
    );
  });

  test(
    'production LabArchives client has no mutable HTTP verbs or endpoints',
    () {
      final files = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
          .toList();
      final labArchivesNetworkText = files
          .where(
            (file) =>
                file.path.endsWith('labarchives_client.dart') ||
                file.readAsStringSync().contains('api.labarchives-gov.com'),
          )
          .map((file) => file.readAsStringSync())
          .join('\n');

      for (final forbidden in const [
        '.postUrl(',
        '.putUrl(',
        '.patchUrl(',
        '.deleteUrl(',
        'openUrl(',
        '/api/entries/',
      ]) {
        expect(
          labArchivesNetworkText,
          isNot(contains(forbidden)),
          reason: forbidden,
        );
      }
    },
  );

  test('synthetic notebook seeder is locked behind a double opt-in', () {
    final text = File(
      'scripts/labarchives_seed_bio_test_notebook.py',
    ).readAsStringSync();

    expect(text, contains('BENCHVAULT_ALLOW_LABARCHIVES_TEST_WRITES'));
    expect(text, contains('YES_WRITE_SYNTHETIC_TEST_NOTEBOOK'));
    expect(
      text,
      contains('--i-understand-this-writes-to-labarchives-test-notebook'),
    );
    expect(text, contains('require_seed_write_enabled'));
    expect(text, contains('MUTATING_ELN_ENDPOINTS'));
  });

  test('macOS secrets are not written through command-line password args', () {
    final text = File('lib/src/secure_secret_store.dart').readAsStringSync();

    expect(text, isNot(contains('add-generic-password')));
    expect(text, isNot(contains("'-w',\n      value")));
  });

  test('app launch secure stores are wired for macOS Windows and iPadOS', () {
    final dartText = File(
      'lib/src/native_secret_store.dart',
    ).readAsStringSync();
    final iosText = File('ios/Runner/AppDelegate.swift').readAsStringSync();
    final windowsText = File(
      'windows/runner/flutter_window.cpp',
    ).readAsStringSync();
    final windowsBuild = File(
      'windows/runner/CMakeLists.txt',
    ).readAsStringSync();

    expect(dartText, contains('Platform.isMacOS'));
    expect(dartText, contains('Platform.isIOS'));
    expect(dartText, contains('Platform.isWindows'));
    expect(iosText, contains('benchvault/native_secrets'));
    expect(iosText, contains('SecItemAdd'));
    expect(windowsText, contains('benchvault/native_secrets'));
    expect(windowsText, contains('CredWriteW'));
    expect(windowsText, contains('CredReadW'));
    expect(windowsBuild, contains('Advapi32.lib'));
  });

  test('browser auth helpers use nonce-like callback paths', () {
    final dartText = File('lib/src/backup_service.dart').readAsStringSync();
    final pythonText = File(
      'scripts/labarchives_auth_flow.py',
    ).readAsStringSync();

    expect(dartText, contains('newLabArchivesCallbackPath'));
    expect(dartText, contains('expectedPath'));
    expect(pythonText, contains('secrets.token_urlsafe'));
    expect(pythonText, contains('callback_path'));
  });
}
