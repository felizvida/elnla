import 'dart:convert';
import 'dart:io';

import 'package:benchvault/src/backup_models.dart';
import 'package:benchvault/src/backup_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('backup records reject missing required fields', () {
    final valid = <String, Object?>{
      'id': 'run_001_demo_lab',
      'notebookName': 'Demo Lab Notebook',
      'createdAt': '2026-05-14T12:00:00.000Z',
      'archivePath': 'notebooks/demo_lab/2026/05/14/run_001/notebook.7z',
      'renderPath':
          'notebooks/demo_lab/2026/05/14/run_001/render_notebook.json',
      'pageCount': 3,
    };

    for (final key in [
      'id',
      'notebookName',
      'createdAt',
      'archivePath',
      'renderPath',
      'pageCount',
    ]) {
      final malformed = Map<String, Object?>.of(valid)..remove(key);

      expect(
        () => BackupRecord.fromJson(malformed),
        throwsA(isA<FormatException>()),
        reason: 'missing $key should not be accepted as a blank/default value',
      );
    }
  });

  test('loadBackups skips malformed backup records', () async {
    final root = await Directory.systemTemp.createTemp(
      'benchvault_bad_record_test_',
    );
    addTearDown(() => root.delete(recursive: true));

    final service = BackupService(root: root);
    final goodRun = Directory('${root.path}/backups/good');
    final badRun = Directory('${root.path}/backups/bad');
    await goodRun.create(recursive: true);
    await badRun.create(recursive: true);

    final record = BackupRecord(
      id: 'run_001_demo_lab',
      notebookName: 'Demo Lab Notebook',
      createdAt: DateTime.utc(2026, 5, 14),
      archivePath: 'good/notebook.7z',
      renderPath: 'good/render_notebook.json',
      pageCount: 1,
    );
    await File('${goodRun.path}/backup_record.json').writeAsString(
      const JsonEncoder.withIndent('  ').convert(record.toJson()),
    );
    await File('${badRun.path}/backup_record.json').writeAsString(
      jsonEncode({
        'id': 'run_002_corrupt',
        'notebookName': 'Corrupt record',
        'createdAt': '2026-05-14T12:00:00.000Z',
        'archivePath': 'bad/notebook.7z',
        'pageCount': 1,
      }),
    );

    final records = await service.loadBackups();

    expect(records, hasLength(1));
    expect(records.single.id, 'run_001_demo_lab');
  });
}
