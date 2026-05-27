import 'dart:convert';
import 'dart:io';

import 'package:benchvault/src/backup_models.dart';
import 'package:benchvault/src/backup_service.dart';
import 'package:benchvault/src/setup_models.dart';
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

  test(
    'loadBackups scans only notebook records in configured backup roots',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'benchvault_scoped_record_test_',
      );
      final backupRoot = await Directory.systemTemp.createTemp(
        'benchvault_scoped_record_root_',
      );
      addTearDown(() async {
        if (await root.exists()) {
          await root.delete(recursive: true);
        }
        if (await backupRoot.exists()) {
          await backupRoot.delete(recursive: true);
        }
      });

      final service = BackupService(root: root);
      await service.saveBackupSettings(
        BackupSettings.defaults(backupRoot.path),
      );

      Future<void> writeRecord(Directory directory, BackupRecord record) async {
        await directory.create(recursive: true);
        await File('${directory.path}/backup_record.json').writeAsString(
          const JsonEncoder.withIndent('  ').convert(record.toJson()),
        );
      }

      await writeRecord(
        Directory('${backupRoot.path}/notebooks/demo/run_001'),
        BackupRecord(
          id: 'run_001_demo_lab',
          notebookName: 'Demo Lab Notebook',
          createdAt: DateTime.utc(2026, 5, 14),
          archivePath: 'notebooks/demo/run_001/notebook.7z',
          renderPath: 'notebooks/demo/run_001/render_notebook.json',
          pageCount: 1,
        ),
      );
      await writeRecord(
        Directory('${backupRoot.path}/loose/run_002'),
        BackupRecord(
          id: 'run_002_loose',
          notebookName: 'Loose Record',
          createdAt: DateTime.utc(2026, 5, 15),
          archivePath: 'loose/run_002/notebook.7z',
          renderPath: 'loose/run_002/render_notebook.json',
          pageCount: 1,
        ),
      );
      await writeRecord(
        Directory('${root.path}/backups/legacy/run_003'),
        BackupRecord(
          id: 'run_003_legacy',
          notebookName: 'Legacy Record',
          createdAt: DateTime.utc(2026, 5, 16),
          archivePath: 'legacy/run_003/notebook.7z',
          renderPath: 'legacy/run_003/render_notebook.json',
          pageCount: 1,
        ),
      );

      final records = await service.loadBackups();

      expect(records.map((record) => record.id), [
        'run_003_legacy',
        'run_001_demo_lab',
      ]);
    },
  );

  test('render notebooks reject missing or invalid createdAt', () {
    final valid = <String, Object?>{
      'name': 'Demo Lab Notebook',
      'createdAt': '2026-05-14T12:00:00.000Z',
      'archivePath': 'notebooks/demo_lab/2026/05/14/run_001/notebook.7z',
      'nodes': const <Object?>[],
    };

    final missingCreatedAt = Map<String, Object?>.of(valid)
      ..remove('createdAt');
    final invalidCreatedAt = Map<String, Object?>.of(valid)
      ..['createdAt'] = 'not-a-date';

    expect(
      () => RenderNotebook.fromJson(missingCreatedAt),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => RenderNotebook.fromJson(invalidCreatedAt),
      throwsA(isA<FormatException>()),
    );
  });

  test('render nodes and parts reject missing structural IDs', () {
    final validNode = <String, Object?>{
      'id': 42,
      'parentId': 0,
      'title': 'Zebrafish hypoxia assay',
      'isPage': true,
      'position': 1,
      'parts': const <Object?>[],
    };
    final validPart = <String, Object?>{
      'id': 7,
      'kindCode': 2,
      'kindLabel': 'Attachment',
      'renderText': 'Raw imaging export',
      'position': 1,
      'comments': const <Object?>[],
    };

    final missingNodeId = Map<String, Object?>.of(validNode)..remove('id');
    final missingPartId = Map<String, Object?>.of(validPart)..remove('id');

    expect(
      () => RenderNode.fromJson(missingNodeId),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => RenderPart.fromJson(missingPartId),
      throwsA(isA<FormatException>()),
    );
  });
}
