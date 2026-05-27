import 'dart:io';

import 'package:benchvault/src/path_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('backup root policy accepts platform and Windows absolute paths', () {
    expect(isAbsoluteBackupRootPath(Directory.systemTemp.path), isTrue);
    expect(isAbsoluteBackupRootPath(r'C:\BenchVault\Backups'), isTrue);
    expect(isAbsoluteBackupRootPath(r'\\server\share\BenchVault'), isTrue);
  });

  test('backup root policy rejects relative paths', () {
    expect(isAbsoluteBackupRootPath('BenchVault_Demo_Backups'), isFalse);
    expect(
      backupRootPathValidationError('BenchVault_Demo_Backups'),
      contains('full folder path'),
    );
    expect(
      () => requireAbsoluteBackupRootPath('BenchVault_Demo_Backups'),
      throwsStateError,
    );
  });

  test('backup root policy rejects filesystem roots', () {
    for (final path in ['/', r'C:\', r'\\server\share']) {
      expect(isAbsoluteBackupRootPath(path), isTrue);
      expect(
        backupRootPathValidationError(path),
        contains('dedicated backup folder'),
      );
      expect(() => requireAbsoluteBackupRootPath(path), throwsStateError);
    }

    expect(backupRootPathValidationError(r'\\server\share\BenchVault'), isNull);
  });
}
