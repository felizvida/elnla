import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:benchvault/src/backup_models.dart';
import 'package:benchvault/src/backup_service.dart';
import 'package:benchvault/src/evidence_witness_models.dart';
import 'package:benchvault/src/notebook_search_service.dart';
import 'package:benchvault/src/preflight_models.dart';
import 'package:benchvault/src/search_models.dart';
import 'package:benchvault/src/secure_secret_store.dart';
import 'package:benchvault/src/setup_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('future evidence witness plan documents external route options', () {
    final plan = EvidenceWitnessPlan.futureImplementationPlan();
    final routeIds = plan.routes.map((route) => route.route.id).toSet();

    expect(plan.status, 'manual_email_available');
    expect(routeIds, contains('manual_email_witness'));
    expect(routeIds, contains('institution_mailbox'));
    expect(routeIds, contains('trusted_timestamp_authority'));
    expect(routeIds, contains('immutable_file_server_drop'));
    expect(routeIds, contains('object_lock_storage'));
    expect(routeIds, contains('retention_library'));
    expect(routeIds, contains('transparency_log'));
    expect(
      plan.routes
          .where((route) => route.payload.includesNotebookContent)
          .map((route) => route.route.id),
      contains('object_lock_storage'),
    );
  });

  test('backup settings persist schedule and selected backup root', () async {
    final root = await Directory.systemTemp.createTemp(
      'benchvault_settings_test_',
    );
    addTearDown(() => root.delete(recursive: true));

    final service = BackupService(root: root);
    final backupRoot = Directory('${root.path}/routine_copies');
    final settings = BackupSettings(
      backupRootPath: backupRoot.path,
      schedule: const BackupSchedule(
        enabled: true,
        frequency: BackupFrequency.weekly,
        minutesAfterMidnight: 7 * 60 + 15,
        weekday: DateTime.thursday,
      ),
      selectedNotebookNbids: const ['nbid_2', 'nbid_1', 'nbid_2'],
    );

    await service.saveBackupSettings(settings);
    final loaded = await service.loadBackupSettings();

    expect(loaded.backupRootPath, backupRoot.path);
    expect(loaded.schedule.enabled, isTrue);
    expect(loaded.schedule.frequency, BackupFrequency.weekly);
    expect(loaded.schedule.minutesAfterMidnight, 7 * 60 + 15);
    expect(loaded.schedule.weekday, DateTime.thursday);
    expect(loaded.selectedNotebookNbids, ['nbid_2', 'nbid_1']);
  });

  test('backup notebook slugs include nbid to avoid name collisions', () {
    final first = BackupService.backupNotebookSlug(
      const NotebookSummary(
        name: 'Shared Display Name',
        nbid: 'nbid_A',
        isDefault: true,
      ),
    );
    final second = BackupService.backupNotebookSlug(
      const NotebookSummary(
        name: 'Shared Display Name',
        nbid: 'nbid_B',
        isDefault: false,
      ),
    );

    expect(first, isNot(second));
    expect(first, contains('shared_display_name'));
    expect(first, contains('nbid_a'));
    expect(second, contains('nbid_b'));
  });

  test('backup settings reject and repair relative backup roots', () async {
    final root = await Directory.systemTemp.createTemp(
      'benchvault_relative_settings_test_',
    );
    addTearDown(() => root.delete(recursive: true));

    final service = BackupService(root: root);
    expect(
      () => service.saveBackupSettings(
        BackupSettings(
          backupRootPath: 'BenchVault_Demo_Backups',
          schedule: BackupSchedule.disabled(),
        ),
      ),
      throwsStateError,
    );

    final local = Directory('${root.path}/local_credentials');
    await local.create(recursive: true);
    await File('${local.path}/benchvault_settings.json').writeAsString(
      jsonEncode({
        'schedule': BackupSchedule.disabled().toJson(),
        'backupRootPath': 'BenchVault_Demo_Backups',
      }),
    );

    final loaded = await service.loadBackupSettings();
    expect(loaded.backupRootPath, service.defaultBackupRootPath);
  });

  test('preflight blocks backup when setup files are missing', () async {
    final root = await Directory.systemTemp.createTemp(
      'benchvault_preflight_missing_test_',
    );
    addTearDown(() => root.delete(recursive: true));

    final report = await BackupService(root: root).runPreflight();
    final credentials = report.checks.firstWhere(
      (check) => check.id == 'credentials',
    );
    final notebookIndex = report.checks.firstWhere(
      (check) => check.id == 'notebook_index',
    );

    expect(report.canRunBackup, isFalse);
    expect(credentials.status, PreflightStatus.fail);
    expect(notebookIndex.status, PreflightStatus.fail);
  });

  test('preflight reports ready local setup and read-only contract', () async {
    final root = await Directory.systemTemp.createTemp(
      'benchvault_preflight_ready_test_',
    );
    addTearDown(() => root.delete(recursive: true));

    final local = Directory('${root.path}/local_credentials');
    await local.create(recursive: true);
    await File('${local.path}/labarchives.env').writeAsString(
      'LABARCHIVES_GOV_LOGIN_ID=fake\nLABARCHIVES_GOV_ACCESS_KEY=fake\n',
    );
    await File(
      '${local.path}/labarchives_user.env',
    ).writeAsString('LABARCHIVES_GOV_UID=fake_uid\n');
    await File(
      '${local.path}/notebooks.tsv',
    ).writeAsString('name\tnbid\tis_default\nDemo\tfake_nbid\ttrue\n');

    final service = BackupService(root: root);
    await service.saveBackupSettings(
      BackupSettings.defaults('${root.path}/routine_backups'),
    );

    final report = await service.runPreflight();
    final credentials = report.checks.firstWhere(
      (check) => check.id == 'credentials',
    );
    final notebookIndex = report.checks.firstWhere(
      (check) => check.id == 'notebook_index',
    );
    final readOnly = report.checks.firstWhere(
      (check) => check.id == 'read_only_contract',
    );
    final backupFolder = report.checks.firstWhere(
      (check) => check.id == 'backup_folder',
    );

    expect(credentials.status, PreflightStatus.pass);
    expect(notebookIndex.status, PreflightStatus.pass);
    expect(readOnly.status, PreflightStatus.pass);
    expect(backupFolder.status, PreflightStatus.pass);
    expect(
      report.blockingChecks.map((check) => check.id),
      isNot(contains('credentials')),
    );
    expect(
      report.blockingChecks.map((check) => check.id),
      isNot(contains('notebook_index')),
    );
  });

  test(
    'preflight accepts writable backup folder outside app data root',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'benchvault_external_root_test_',
      );
      final backupRoot = await Directory.systemTemp.createTemp(
        'benchvault_external_backup_test_',
      );
      addTearDown(() async {
        if (await root.exists()) {
          await root.delete(recursive: true);
        }
        if (await backupRoot.exists()) {
          await backupRoot.delete(recursive: true);
        }
      });

      final local = Directory('${root.path}/local_credentials');
      await local.create(recursive: true);
      await File('${local.path}/labarchives.env').writeAsString(
        'LABARCHIVES_GOV_LOGIN_ID=fake\nLABARCHIVES_GOV_ACCESS_KEY=fake\n',
      );
      await File(
        '${local.path}/labarchives_user.env',
      ).writeAsString('LABARCHIVES_GOV_UID=fake_uid\n');
      await File(
        '${local.path}/notebooks.tsv',
      ).writeAsString('name\tnbid\tis_default\nDemo\tfake_nbid\ttrue\n');

      final service = BackupService(root: root);
      await service.saveBackupSettings(
        BackupSettings.defaults(backupRoot.path),
      );
      final userFile = File('${backupRoot.path}/.benchvault_preflight.tmp');
      await userFile.writeAsString('user content');

      final report = await service.runPreflight();
      final backupFolder = report.checks.firstWhere(
        (check) => check.id == 'backup_folder',
      );

      expect(backupFolder.status, PreflightStatus.pass);
      expect(backupFolder.detail, contains('Writable:'));
      expect(
        report.blockingChecks.map((check) => check.id),
        isNot(contains('backup_folder')),
      );
      expect(await userFile.readAsString(), 'user content');
    },
  );

  test('preflight blocks backup when no notebooks are selected', () async {
    final root = await Directory.systemTemp.createTemp(
      'benchvault_empty_selection_test_',
    );
    addTearDown(() => root.delete(recursive: true));

    final local = Directory('${root.path}/local_credentials');
    await local.create(recursive: true);
    await File('${local.path}/labarchives.env').writeAsString(
      'LABARCHIVES_GOV_LOGIN_ID=fake\nLABARCHIVES_GOV_ACCESS_KEY=fake\n',
    );
    await File(
      '${local.path}/labarchives_user.env',
    ).writeAsString('LABARCHIVES_GOV_UID=fake_uid\n');
    await File('${local.path}/notebooks.tsv').writeAsString(
      'name\tnbid\tis_default\nDemo A\tnbid_a\ttrue\nDemo B\tnbid_b\tfalse\n',
    );

    final service = BackupService(root: root);
    await service.saveBackupSettings(
      BackupSettings(
        schedule: BackupSchedule.disabled(),
        backupRootPath: '${root.path}/routine_backups',
        selectedNotebookNbids: const [],
      ),
    );

    final report = await service.runPreflight();
    final selection = report.checks.firstWhere(
      (check) => check.id == 'notebook_selection',
    );

    expect(selection.status, PreflightStatus.fail);
    expect(
      report.blockingChecks.map((check) => check.id),
      contains('notebook_selection'),
    );
  });

  test('latest backup run manifest preserves outcomes and log', () async {
    final root = await Directory.systemTemp.createTemp(
      'benchvault_run_manifest_test_',
    );
    addTearDown(() => root.delete(recursive: true));

    final runDir = Directory('${root.path}/backups/runs/2026/05/14');
    await runDir.create(recursive: true);
    final record = BackupRecord(
      id: 'run_001_demo',
      notebookName: 'Demo',
      createdAt: DateTime.utc(2026, 5, 14, 12),
      archivePath: 'notebooks/demo/2026/05/14/run_001/notebook.7z',
      renderPath: 'notebooks/demo/2026/05/14/run_001/render_notebook.json',
      pageCount: 3,
      contentVerification: const BackupContentVerification(
        archiveBytes: 900,
        expectedOriginalAttachmentCount: 2,
        verifiedOriginalAttachmentCount: 2,
        expectedOriginalAttachmentBytes: 700,
        verifiedOriginalAttachmentBytes: 700,
        manifestPath:
            'notebooks/demo/2026/05/14/run_001/original_files_manifest.json',
        missingOriginals: [],
        sizeMismatches: [],
      ),
    );
    final manifest = BackupRunManifest(
      id: 'run_001',
      createdAt: DateTime.utc(2026, 5, 14, 12),
      completedAt: DateTime.utc(2026, 5, 14, 12, 2),
      totalNotebookCount: 3,
      records: [record],
      outcomes: [
        BackupNotebookOutcome(
          notebookName: 'Demo',
          notebookNbid: 'fake-demo-nbid',
          status: BackupOutcomeStatus.success,
          category: BackupFailureCategory.none,
          message: 'Backed up successfully.',
          backupRecordId: record.id,
          pageCount: record.pageCount,
          archiveBytes: 900,
          verifiedOriginalAttachmentCount: 2,
          expectedOriginalAttachmentCount: 2,
        ),
        const BackupNotebookOutcome(
          notebookName: 'Visible but not owned',
          status: BackupOutcomeStatus.skipped,
          category: BackupFailureCategory.notOwner,
          message: 'Full-size backup is owner-only for this notebook.',
          nextAction: 'Ask the PI owner to run the backup.',
        ),
        const BackupNotebookOutcome(
          notebookName: 'Transient network skip',
          notebookNbid: 'fake-network-nbid',
          status: BackupOutcomeStatus.skipped,
          category: BackupFailureCategory.network,
          message: 'Connection interrupted.',
          nextAction: 'Check the network connection and try again.',
        ),
      ],
      log: const ['Finished Demo', 'Skipped Visible but not owned'],
    );
    await File('${runDir.path}/run_001.json').writeAsString(
      const JsonEncoder.withIndent('  ').convert(manifest.toJson()),
    );

    final loaded = await BackupService(root: root).loadLatestBackupRun();

    expect(loaded, isNotNull);
    expect(loaded!.successCount, 1);
    expect(loaded.skippedCount, 2);
    expect(loaded.totalNotebookCount, 3);
    expect(loaded.outcomes.first.notebookNbid, 'fake-demo-nbid');
    expect(loaded.outcomes[1].category, BackupFailureCategory.notOwner);
    expect(loaded.outcomes[1].isRetryable, isFalse);
    expect(loaded.outcomes.last.category, BackupFailureCategory.network);
    expect(loaded.outcomes.last.isRetryable, isTrue);
    expect(loaded.retryableFailureCount, 1);
    expect(loaded.log, contains('Finished Demo'));

    final ownerOnlyRun = BackupRunManifest(
      id: 'owner_only',
      createdAt: DateTime.utc(2026, 5, 14),
      completedAt: DateTime.utc(2026, 5, 14, 0, 1),
      totalNotebookCount: 1,
      records: const [],
      outcomes: const [
        BackupNotebookOutcome(
          notebookName: 'PI notebook',
          status: BackupOutcomeStatus.skipped,
          category: BackupFailureCategory.notOwner,
          message: 'Full-size backup is owner-only for this notebook.',
        ),
      ],
      log: const [],
    );
    expect(ownerOnlyRun.noSuccessfulBackupsMessage, contains('lab chiefs/PIs'));

    final networkOnlyRun = BackupRunManifest(
      id: 'network_only',
      createdAt: DateTime.utc(2026, 5, 14),
      completedAt: DateTime.utc(2026, 5, 14, 0, 1),
      totalNotebookCount: 1,
      records: const [],
      outcomes: const [
        BackupNotebookOutcome(
          notebookName: 'Network notebook',
          status: BackupOutcomeStatus.skipped,
          category: BackupFailureCategory.network,
          message: 'Connection interrupted.',
        ),
      ],
      log: const [],
    );
    expect(networkOnlyRun.noSuccessfulBackupsMessage, contains('network'));
    expect(
      networkOnlyRun.noSuccessfulBackupsMessage,
      isNot(contains('lab chiefs/PIs')),
    );
  });

  test('latest backup run scan ignores symlinked manifests', () async {
    if (Platform.isWindows) {
      return;
    }

    final root = await Directory.systemTemp.createTemp(
      'benchvault_run_symlink_test_',
    );
    final outside = await Directory.systemTemp.createTemp(
      'benchvault_run_symlink_outside_',
    );
    addTearDown(() async {
      if (await root.exists()) {
        await root.delete(recursive: true);
      }
      if (await outside.exists()) {
        await outside.delete(recursive: true);
      }
    });

    final runsDir = Directory('${root.path}/backups/runs/2026/05/14');
    await runsDir.create(recursive: true);
    final realRun = BackupRunManifest(
      id: 'real_run',
      createdAt: DateTime.utc(2026, 5, 14),
      completedAt: DateTime.utc(2026, 5, 14, 0, 1),
      totalNotebookCount: 0,
      records: const [],
      outcomes: const [],
      log: const [],
    );
    await File('${runsDir.path}/real_run.json').writeAsString(
      const JsonEncoder.withIndent('  ').convert(realRun.toJson()),
    );

    final outsideRun = BackupRunManifest(
      id: 'outside_run',
      createdAt: DateTime.utc(2026, 5, 15),
      completedAt: DateTime.utc(2026, 5, 15, 0, 1),
      totalNotebookCount: 0,
      records: const [],
      outcomes: const [],
      log: const [],
    );
    await File('${outside.path}/outside_run.json').writeAsString(
      const JsonEncoder.withIndent('  ').convert(outsideRun.toJson()),
    );
    await Link('${runsDir.path}/outside_link').create(outside.path);

    final latest = await BackupService(root: root).loadLatestBackupRun();

    expect(latest?.id, 'real_run');
  });

  test(
    'restoreAttachment copies backed-up original without overwriting',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'benchvault_restore_test_',
      );
      addTearDown(() => root.delete(recursive: true));

      final service = BackupService(root: root);
      final runDir = Directory(
        '${root.path}/backups/notebooks/demo/2026/05/14/run_001',
      );
      final originalDir = Directory(
        '${runDir.path}/extracted/notebook/attachments/3/1/original',
      );
      await originalDir.create(recursive: true);
      final original = File('${originalDir.path}/raw/image.tif');
      await Directory('${originalDir.path}/raw').create(recursive: true);
      await original.writeAsBytes([1, 2, 3, 4]);

      final render = File('${runDir.path}/render_notebook.json');
      await render.writeAsString('{}');
      final record = BackupRecord(
        id: 'run_001_demo',
        notebookName: 'Demo',
        createdAt: DateTime.utc(2026, 5, 14),
        archivePath: 'notebooks/demo/2026/05/14/run_001/notebook.7z',
        renderPath: 'notebooks/demo/2026/05/14/run_001/render_notebook.json',
        pageCount: 1,
      );
      final part = RenderPart(
        id: 3,
        kindCode: 2,
        kindLabel: 'Attachment',
        renderText: 'caption',
        position: 1,
        attachmentName: 'raw/image.tif',
        attachmentSize: 4,
        attachmentOriginalPath:
            'notebooks/demo/2026/05/14/run_001/extracted/notebook/attachments/3/1/original/raw/image.tif',
      );
      final destination = Directory('${root.path}/restored');
      await destination.create();
      await File('${destination.path}/raw_image.tif').writeAsBytes([9]);

      final restored = await service.restoreAttachment(
        record: record,
        part: part,
        destination: destination,
      );

      expect(restored.path.endsWith('raw_image (1).tif'), isTrue);
      expect(await restored.readAsBytes(), [1, 2, 3, 4]);
    },
  );

  test('backup metadata paths cannot escape backup roots', () async {
    final root = await Directory.systemTemp.createTemp(
      'benchvault_path_confinement_test_',
    );
    addTearDown(() => root.delete(recursive: true));

    final service = BackupService(root: root);
    final outside = File('${root.path}/outside_secret.txt');
    await outside.writeAsString('not a backed-up attachment');
    final destination = Directory('${root.path}/restored');
    final record = BackupRecord(
      id: 'run_escape_demo',
      notebookName: 'Escape Demo',
      createdAt: DateTime.utc(2026, 5, 14),
      archivePath: 'notebooks/demo/2026/05/14/run_escape/notebook.7z',
      renderPath: outside.path,
      pageCount: 1,
    );

    await expectLater(
      service.loadRenderNotebook(record),
      throwsA(isA<StateError>()),
    );

    await expectLater(
      service.restoreAttachment(
        record: record.copyWith(
          renderPath: 'notebooks/demo/2026/05/14/run_escape/render.json',
        ),
        part: RenderPart(
          id: 3,
          kindCode: 2,
          kindLabel: 'Attachment',
          renderText: 'caption',
          position: 1,
          attachmentName: 'outside_secret.txt',
          attachmentOriginalPath: outside.path,
        ),
        destination: destination,
      ),
      throwsA(isA<StateError>()),
    );

    await expectLater(
      service.restoreAttachment(
        record: record.copyWith(
          renderPath: 'notebooks/demo/2026/05/14/run_escape/render.json',
        ),
        part: const RenderPart(
          id: 4,
          kindCode: 2,
          kindLabel: 'Attachment',
          renderText: 'caption',
          position: 1,
          attachmentName: 'outside_secret.txt',
          attachmentOriginalPath: '../outside_secret.txt',
        ),
        destination: destination,
      ),
      throwsA(isA<StateError>()),
    );

    await expectLater(
      service.restoreAttachment(
        record: record.copyWith(
          renderPath: 'notebooks/demo/2026/05/14/run_escape/render.json',
        ),
        part: const RenderPart(
          id: 5,
          kindCode: 2,
          kindLabel: 'Attachment',
          renderText: 'caption',
          position: 1,
          attachmentName: '../outside_secret.txt',
        ),
        destination: destination,
      ),
      throwsA(isA<StateError>()),
    );

    final sibling = File('${root.path}/backups_evil/render_notebook.json');
    await sibling.parent.create(recursive: true);
    await sibling.writeAsString(
      jsonEncode({
        'name': 'Sibling',
        'createdAt': DateTime.utc(2026, 5, 14).toIso8601String(),
        'archivePath': 'backups_evil/notebook.7z',
        'nodes': <Object?>[],
      }),
    );
    await expectLater(
      service.loadRenderNotebook(
        record.copyWith(renderPath: 'backups_evil/render_notebook.json'),
      ),
      throwsA(isA<FileSystemException>()),
    );
  });

  test('loadAttachmentTextPreview reads safe bounded text only', () async {
    final root = await Directory.systemTemp.createTemp(
      'benchvault_preview_test_',
    );
    addTearDown(() => root.delete(recursive: true));

    final service = BackupService(root: root);
    final originalDir = Directory(
      '${root.path}/backups/notebooks/demo/2026/05/14/run_004/extracted/notebook/attachments/4/1/original',
    );
    await originalDir.create(recursive: true);
    await File(
      '${originalDir.path}/amplicon.fasta',
    ).writeAsString('>amplicon\nACGTACGTACGT\n');
    await File('${originalDir.path}/trace.ab1').writeAsBytes([65, 0, 66]);
    final record = BackupRecord(
      id: 'run_004_demo',
      notebookName: 'Demo',
      createdAt: DateTime.utc(2026, 5, 14),
      archivePath: 'notebooks/demo/2026/05/14/run_004/notebook.7z',
      renderPath: 'notebooks/demo/2026/05/14/run_004/render_notebook.json',
      pageCount: 1,
    );

    final preview = await service.loadAttachmentTextPreview(
      record: record,
      part: const RenderPart(
        id: 4,
        kindCode: 2,
        kindLabel: 'Attachment',
        renderText: '',
        position: 1,
        attachmentName: 'amplicon.fasta',
        attachmentOriginalPath:
            'notebooks/demo/2026/05/14/run_004/extracted/notebook/attachments/4/1/original/amplicon.fasta',
      ),
      maxBytes: 12,
    );
    expect(preview, startsWith('>amplicon'));
    expect(preview, contains('[Preview truncated]'));

    final binaryPreview = await service.loadAttachmentTextPreview(
      record: record,
      part: const RenderPart(
        id: 4,
        kindCode: 2,
        kindLabel: 'Attachment',
        renderText: '',
        position: 1,
        attachmentName: 'trace.ab1',
        attachmentOriginalPath:
            'notebooks/demo/2026/05/14/run_004/extracted/notebook/attachments/4/1/original/trace.ab1',
      ),
    );
    expect(binaryPreview, isNull);
  });

  test('loadAttachmentStructuredPreview summarizes visual attachment families', () async {
    final root = await Directory.systemTemp.createTemp(
      'benchvault_structured_preview_test_',
    );
    addTearDown(() => root.delete(recursive: true));

    final service = BackupService(root: root);
    final originalDir = Directory(
      '${root.path}/backups/notebooks/demo/2026/05/14/run_005/extracted/notebook/attachments/5/1/original',
    );
    await originalDir.create(recursive: true);
    await File('${originalDir.path}/report.pdf').writeAsString('''
%PDF-1.7
1 0 obj << /Type /Catalog /Title (qPCR Report) >>
2 0 obj << /Type /Pages /Kids [3 0 R] /Count 1 >>
3 0 obj << /Type /Page /Parent 2 0 R >>
%%EOF
''');
    await File('${originalDir.path}/package.zip').writeAsBytes(
      _centralDirectoryOnlyZip([
        'word/document.xml',
        'word/media/image1.png',
        'docProps/core.xml',
      ]),
    );
    await File('${originalDir.path}/plate_reader.xlsx').writeAsBytes(
      _centralDirectoryOnlyZip([
        '[Content_Types].xml',
        'xl/workbook.xml',
        'xl/worksheets/sheet1.xml',
        'docProps/core.xml',
      ]),
    );
    await File(
      '${originalDir.path}/confocal_stack.tiff',
    ).writeAsBytes(_tinyTiffBytes(width: 1024, height: 768));
    await File('${originalDir.path}/movie.mp4').writeAsBytes([
      0x00,
      0x00,
      0x00,
      0x18,
      ...latin1.encode('ftypmp42'),
      0x00,
      0x00,
      0x00,
      0x00,
      ...latin1.encode('mp42isom'),
    ]);
    final record = BackupRecord(
      id: 'run_005_demo',
      notebookName: 'Demo',
      createdAt: DateTime.utc(2026, 5, 14),
      archivePath: 'notebooks/demo/2026/05/14/run_005/notebook.7z',
      renderPath: 'notebooks/demo/2026/05/14/run_005/render_notebook.json',
      pageCount: 1,
    );

    final pdfPreview = await service.loadAttachmentStructuredPreview(
      record: record,
      part: const RenderPart(
        id: 5,
        kindCode: 2,
        kindLabel: 'Attachment',
        renderText: '',
        position: 1,
        attachmentName: 'report.pdf',
        attachmentOriginalPath:
            'notebooks/demo/2026/05/14/run_005/extracted/notebook/attachments/5/1/original/report.pdf',
      ),
    );
    expect(pdfPreview, contains('Preview: PDF document'));
    expect(pdfPreview, contains('Estimated pages found locally: 1'));

    final zipPreview = await service.loadAttachmentStructuredPreview(
      record: record,
      part: const RenderPart(
        id: 5,
        kindCode: 2,
        kindLabel: 'Attachment',
        renderText: '',
        position: 1,
        attachmentName: 'package.zip',
        attachmentOriginalPath:
            'notebooks/demo/2026/05/14/run_005/extracted/notebook/attachments/5/1/original/package.zip',
      ),
    );
    expect(zipPreview, contains('Preview: ZIP archive'));
    expect(zipPreview, contains('word/document.xml'));
    expect(zipPreview, contains('Files listed locally: 3'));

    final officePreview = await service.loadAttachmentStructuredPreview(
      record: record,
      part: const RenderPart(
        id: 5,
        kindCode: 2,
        kindLabel: 'Attachment',
        renderText: '',
        position: 1,
        attachmentName: 'plate_reader.xlsx',
        attachmentOriginalPath:
            'notebooks/demo/2026/05/14/run_005/extracted/notebook/attachments/5/1/original/plate_reader.xlsx',
      ),
    );
    expect(officePreview, contains('Preview: Office Open XML package'));
    expect(officePreview, contains('Worksheets: 1'));

    final tiffPreview = await service.loadAttachmentStructuredPreview(
      record: record,
      part: const RenderPart(
        id: 5,
        kindCode: 2,
        kindLabel: 'Attachment',
        renderText: '',
        position: 1,
        attachmentName: 'confocal_stack.tiff',
        attachmentOriginalPath:
            'notebooks/demo/2026/05/14/run_005/extracted/notebook/attachments/5/1/original/confocal_stack.tiff',
      ),
    );
    expect(tiffPreview, contains('Preview: TIFF image'));
    expect(tiffPreview, contains('Image size: 1024 x 768'));

    final mediaPreview = await service.loadAttachmentStructuredPreview(
      record: record,
      part: const RenderPart(
        id: 5,
        kindCode: 2,
        kindLabel: 'Attachment',
        renderText: '',
        position: 1,
        attachmentName: 'movie.mp4',
        attachmentContentType: 'video/mp4',
        attachmentOriginalPath:
            'notebooks/demo/2026/05/14/run_005/extracted/notebook/attachments/5/1/original/movie.mp4',
      ),
    );
    expect(mediaPreview, contains('Preview: MP4/QuickTime-family media'));
  });

  test('AI search settings stay in local credentials', () async {
    final root = await Directory.systemTemp.createTemp(
      'benchvault_ai_search_test_',
    );
    addTearDown(() => root.delete(recursive: true));

    final service = BackupService(root: root);
    await service.saveOpenAiSearchSettings(
      const OpenAiSearchSettings(
        apiKey: 'test-ai-local-only',
        model: 'gpt-5.5',
      ),
    );

    final loaded = await service.loadOpenAiSearchSettings();
    expect(loaded?.apiKey, 'test-ai-local-only');
    expect(loaded?.model, 'gpt-5.5');
    expect(
      await File('${root.path}/local_credentials/ai_search.env').exists(),
      isTrue,
    );

    await service.saveOpenAiSearchSettings(
      const OpenAiSearchSettings(apiKey: ''),
    );
    expect(await service.loadOpenAiSearchSettings(), isNull);
  });

  test(
    'legacy AI credential file migrates to neutral local filename',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'benchvault_ai_search_migration_test_',
      );
      addTearDown(() => root.delete(recursive: true));

      final credentialsDir = Directory('${root.path}/local_credentials');
      await credentialsDir.create(recursive: true);
      final legacyFile = File('${credentialsDir.path}/openai.env');
      await legacyFile.writeAsString(
        [
          'OPENAI_API_KEY=test-legacy-ai-key',
          'OPENAI_MODEL=gpt-legacy',
          '',
        ].join('\n'),
      );

      final service = BackupService(root: root);
      final loaded = await service.loadOpenAiSearchSettings();

      expect(loaded?.apiKey, 'test-legacy-ai-key');
      expect(loaded?.model, 'gpt-legacy');
      expect(await legacyFile.exists(), isFalse);
      expect(
        await File('${credentialsDir.path}/ai_search.env').exists(),
        isTrue,
      );
    },
  );

  test('secure secret store keeps AI key out of local metadata', () async {
    final root = await Directory.systemTemp.createTemp(
      'benchvault_secure_ai_search_test_',
    );
    addTearDown(() => root.delete(recursive: true));

    final secretStore = InMemorySecureSecretStore();
    final service = BackupService(root: root, secretStore: secretStore);

    await service.saveOpenAiSearchSettings(
      const OpenAiSearchSettings(
        apiKey: 'test-ai-secret-store-only',
        model: 'gpt-test',
      ),
    );

    final loaded = await service.loadOpenAiSearchSettings();
    expect(loaded?.apiKey, 'test-ai-secret-store-only');
    expect(loaded?.model, 'gpt-test');

    final metadata = await File(
      '${root.path}/local_credentials/ai_search.env',
    ).readAsString();
    expect(metadata, contains('AI_KEY_STORAGE=test secure store'));
    expect(metadata, contains('AI_MODEL=gpt-test'));
    expect(metadata, isNot(contains('test-ai-secret-store-only')));
  });

  test(
    'secure LabArchives credentials satisfy setup without file secrets',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'benchvault_secure_labarchives_test_',
      );
      addTearDown(() => root.delete(recursive: true));

      final secretStore = InMemorySecureSecretStore();
      await secretStore.write(
        service: BenchVaultSecretServices.labArchives,
        account: BenchVaultSecretAccounts.labArchivesAccessId,
        value: 'secure-login-id',
      );
      await secretStore.write(
        service: BenchVaultSecretServices.labArchives,
        account: BenchVaultSecretAccounts.labArchivesAccessKey,
        value: 'secure-access-key',
      );
      final local = Directory('${root.path}/local_credentials');
      await local.create(recursive: true);
      await File(
        '${local.path}/labarchives_user.env',
      ).writeAsString('LABARCHIVES_GOV_UID=fake_uid\n');

      final service = BackupService(root: root, secretStore: secretStore);
      final status = await service.loadSetupStatus();

      expect(status.hasCredentials, isTrue);
      expect(status.hasUserAccess, isTrue);
      final report = await service.runPreflight();
      final credentials = report.checks.firstWhere(
        (check) => check.id == 'credentials',
      );
      expect(credentials.status, PreflightStatus.pass);
      expect(credentials.detail, contains('test secure store'));
    },
  );

  test('legacy LabArchives Keychain label migrates to short label', () async {
    final root = await Directory.systemTemp.createTemp(
      'benchvault_labarchives_keychain_migration_test_',
    );
    addTearDown(() => root.delete(recursive: true));

    final secretStore = InMemorySecureSecretStore();
    await secretStore.write(
      service: BenchVaultSecretServices.legacyLabArchives,
      account: BenchVaultSecretAccounts.legacyLabArchivesAccessId,
      value: 'legacy-login-id',
    );
    await secretStore.write(
      service: BenchVaultSecretServices.legacyLabArchives,
      account: BenchVaultSecretAccounts.legacyLabArchivesAccessKey,
      value: 'legacy-access-key',
    );
    final local = Directory('${root.path}/local_credentials');
    await local.create(recursive: true);
    await File(
      '${local.path}/labarchives_user.env',
    ).writeAsString('LABARCHIVES_GOV_UID=fake_uid\n');

    final service = BackupService(root: root, secretStore: secretStore);
    final status = await service.loadSetupStatus();

    expect(status.hasCredentials, isTrue);
    expect(
      await secretStore.read(
        service: BenchVaultSecretServices.labArchives,
        account: BenchVaultSecretAccounts.labArchivesAccessId,
      ),
      'legacy-login-id',
    );
    expect(
      await secretStore.read(
        service: BenchVaultSecretServices.labArchives,
        account: BenchVaultSecretAccounts.labArchivesAccessKey,
      ),
      'legacy-access-key',
    );
    expect(
      await secretStore.read(
        service: BenchVaultSecretServices.legacyLabArchives,
        account: BenchVaultSecretAccounts.legacyLabArchivesAccessId,
      ),
      isNull,
    );
  });

  test(
    'legacy LabArchives secrets remain usable if secure store cannot migrate',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'benchvault_labarchives_readonly_keychain_test_',
      );
      addTearDown(() => root.delete(recursive: true));

      final secretStore = _ReadOnlySecureSecretStore({
        '${BenchVaultSecretServices.legacyLabArchives}::${BenchVaultSecretAccounts.legacyLabArchivesAccessId}':
            'legacy-login-id',
        '${BenchVaultSecretServices.legacyLabArchives}::${BenchVaultSecretAccounts.legacyLabArchivesAccessKey}':
            'legacy-access-key',
      });
      final local = Directory('${root.path}/local_credentials');
      await local.create(recursive: true);
      await File(
        '${local.path}/labarchives_user.env',
      ).writeAsString('LABARCHIVES_GOV_UID=fake_uid\n');

      final service = BackupService(root: root, secretStore: secretStore);
      final status = await service.loadSetupStatus();

      expect(status.hasCredentials, isTrue);
      expect(secretStore.writeAttempts, 2);
      final report = await service.runPreflight();
      final credentials = report.checks.firstWhere(
        (check) => check.id == 'credentials',
      );
      expect(credentials.status, PreflightStatus.pass);
    },
  );

  test('readable copy and local search are generated from render JSON', () async {
    final root = await Directory.systemTemp.createTemp(
      'benchvault_readable_test_',
    );
    addTearDown(() => root.delete(recursive: true));

    final service = BackupService(root: root);
    final runDir = Directory(
      '${root.path}/backups/notebooks/demo_lab/2026/05/14/run_002',
    );
    await runDir.create(recursive: true);
    final notebook = RenderNotebook(
      name: 'Demo Lab Notebook',
      createdAt: DateTime.utc(2026, 5, 14),
      archivePath: 'notebooks/demo_lab/2026/05/14/run_002/notebook.7z',
      nodes: const [
        RenderNode(
          id: 1,
          parentId: 0,
          title: 'NICHD Storyline',
          isPage: false,
          position: 1,
          parts: [],
        ),
        RenderNode(
          id: 2,
          parentId: 1,
          title: 'Zebrafish hypoxia assay',
          isPage: true,
          position: 1,
          parts: [
            RenderPart(
              id: 10,
              kindCode: 1,
              kindLabel: 'Rich text',
              renderText:
                  'Zebrafish embryos were exposed to hypoxia and imaged for developmental stress markers.',
              position: 1,
              comments: [
                RenderComment(
                  id: 99,
                  text: 'PI requested repeat imaging on the Zeiss microscope.',
                  createdAt: '2026-05-14T12:00:00Z',
                  author: 'QA reviewer',
                ),
              ],
            ),
            RenderPart(
              id: 11,
              kindCode: 2,
              kindLabel: 'Attachment',
              renderText: 'Raw imaging export',
              position: 2,
              attachmentName: 'zebrafish_image.czi',
              attachmentContentType: 'application/octet-stream',
              attachmentSize: 12,
              attachmentOriginalPath:
                  'notebooks/demo_lab/2026/05/14/run_002/extracted/notebook/attachments/11/1/original/zebrafish_image.czi',
            ),
          ],
        ),
      ],
    );
    await File(
      '${runDir.path}/render_notebook.json',
    ).writeAsString(notebook.toPrettyJson());
    final record = BackupRecord(
      id: 'run_002_demo_lab',
      notebookName: 'Demo Lab Notebook',
      createdAt: DateTime.utc(2026, 5, 14),
      archivePath: 'notebooks/demo_lab/2026/05/14/run_002/notebook.7z',
      renderPath: 'notebooks/demo_lab/2026/05/14/run_002/render_notebook.json',
      pageCount: 1,
    );
    await File('${runDir.path}/backup_record.json').writeAsString(
      const JsonEncoder.withIndent('  ').convert(record.toJson()),
    );

    final updated = await service.ensureReadableCopy(record);
    expect(updated.readablePath, isNot(startsWith(root.path)));
    expect(updated.searchIndexPath, isNot(startsWith(root.path)));

    if (!Platform.isWindows) {
      int permissionBits(FileSystemEntity entity) =>
          entity.statSync().mode & 0x1ff;

      expect(permissionBits(File('${runDir.path}/backup_record.json')), 0x180);
      expect(permissionBits(Directory('${runDir.path}/readable')), 0x1c0);
      expect(
        permissionBits(File('${runDir.path}/readable/notebook.md')),
        0x180,
      );
      expect(
        permissionBits(File('${runDir.path}/readable/search_chunks.jsonl')),
        0x180,
      );
    }

    final markdown = await File(
      '${root.path}/backups/${updated.readablePath}',
    ).readAsString();
    expect(markdown, contains('Zebrafish hypoxia assay'));
    expect(markdown, contains('zebrafish_image.czi'));

    final chunks = await service.loadSearchChunks(updated);
    expect(chunks, hasLength(1));
    expect(chunks.single.text, contains('hypoxia'));
    expect(chunks.single.attachments.single, contains('zebrafish_image.czi'));

    final result = await NotebookSearchService(
      service,
    ).search('Where is zebrafish hypoxia imaging described?');
    expect(result.usedOpenAi, isFalse);
    expect(result.hits.single.chunk.pageTitle, 'Zebrafish hypoxia assay');

    final fuzzyResult = await NotebookSearchService(
      service,
    ).search('zebrafsh Zeis microscop raw imgng');
    expect(fuzzyResult.usedOpenAi, isFalse);
    expect(fuzzyResult.hits.single.chunk.pageTitle, 'Zebrafish hypoxia assay');
    expect(fuzzyResult.answer, contains('Local search'));

    final attachmentResult = await NotebookSearchService(service).search(
      'zebrafish_image.czi',
      filters: const NotebookSearchFilters(
        scope: NotebookSearchScope.attachments,
        exactPhrase: true,
      ),
    );
    expect(
      attachmentResult.hits.single.chunk.attachments.single,
      contains('.czi'),
    );
    expect(attachmentResult.filters.scope, NotebookSearchScope.attachments);

    final verifiedOnlyResult = await NotebookSearchService(service).search(
      'zebrafish',
      filters: const NotebookSearchFilters(verifiedOnly: true),
    );
    expect(verifiedOnlyResult.hits, isEmpty);
    expect(verifiedOnlyResult.answer, contains('selected search filters'));

    await service.saveOpenAiSearchSettings(
      const OpenAiSearchSettings(apiKey: 'test-ai-key', model: 'test-model'),
    );
    final noMatchWithAi = await NotebookSearchService(
      service,
    ).search('xqzvunmatchedtoken98765');
    expect(noMatchWithAi.usedOpenAi, isFalse);
    expect(noMatchWithAi.hits, isEmpty);
    expect(noMatchWithAi.answer, 'No local matches found.');
  });

  test('integrity seal detects byte-level backup changes', () async {
    final root = await Directory.systemTemp.createTemp(
      'benchvault_integrity_test_',
    );
    addTearDown(() => root.delete(recursive: true));

    final service = BackupService(root: root);
    final runDir = Directory(
      '${root.path}/backups/notebooks/demo/2026/05/14/run_003',
    );
    await runDir.create(recursive: true);
    await File('${runDir.path}/notebook.7z').writeAsBytes([1, 2, 3]);
    await File('${runDir.path}/render_notebook.json').writeAsString(
      jsonEncode({
        'name': 'Integrity Demo',
        'createdAt': DateTime.utc(2026, 5, 14).toIso8601String(),
        'archivePath': 'notebooks/demo/2026/05/14/run_003/notebook.7z',
        'nodes': <Object?>[],
      }),
    );
    await Directory('${runDir.path}/readable').create();
    await File(
      '${runDir.path}/readable/notebook.md',
    ).writeAsString('# Integrity Demo\n');

    final record = BackupRecord(
      id: 'run_003_demo',
      notebookName: 'Integrity Demo',
      createdAt: DateTime.utc(2026, 5, 14),
      archivePath: 'notebooks/demo/2026/05/14/run_003/notebook.7z',
      renderPath: 'notebooks/demo/2026/05/14/run_003/render_notebook.json',
      readablePath: 'notebooks/demo/2026/05/14/run_003/readable/notebook.md',
      pageCount: 0,
    );

    final sealed = await service.sealBackupIntegrity(record);
    final verified = await service.verifyBackupIntegrity(sealed);
    expect(sealed.integrityManifestPath, isNotNull);
    expect(verified.isVerified, isTrue);
    expect(verified.checkedFileCount, greaterThanOrEqualTo(3));

    await File('${runDir.path}/notebook.7z').writeAsBytes([1, 2, 4]);
    final tampered = await service.verifyBackupIntegrity(sealed);
    expect(tampered.isVerified, isFalse);
    expect(tampered.changedFiles, contains(sealed.archivePath));
    expect(tampered.statusTitle, 'Backup contents changed');
    await expectLater(
      service.createCertificationEmailDraft(sealed),
      throwsA(isA<StateError>()),
    );
  });

  test('integrity seal protects files in non-generated audit folders', () async {
    final root = await Directory.systemTemp.createTemp(
      'benchvault_integrity_audit_name_test_',
    );
    addTearDown(() => root.delete(recursive: true));

    final service = BackupService(root: root);
    final runDir = Directory(
      '${root.path}/backups/notebooks/demo/2026/05/14/run_audit_name',
    );
    final attachmentDir = Directory(
      '${runDir.path}/extracted/notebook/attachments/3/1/original/audit',
    );
    await attachmentDir.create(recursive: true);
    await File('${runDir.path}/notebook.7z').writeAsBytes([1, 2, 3]);
    await File('${runDir.path}/render_notebook.json').writeAsString(
      jsonEncode({
        'name': 'Audit Folder Demo',
        'createdAt': DateTime.utc(2026, 5, 14).toIso8601String(),
        'archivePath': 'notebooks/demo/2026/05/14/run_audit_name/notebook.7z',
        'nodes': <Object?>[],
      }),
    );
    final attachment = File('${attachmentDir.path}/raw.csv');
    await attachment.writeAsString('sample,value\nA,1\n');
    await Directory('${runDir.path}/audit').create();
    await File(
      '${runDir.path}/audit/backup_audit_summary.md',
    ).writeAsString('generated later\n');

    final record = BackupRecord(
      id: 'run_audit_name_demo',
      notebookName: 'Audit Folder Demo',
      createdAt: DateTime.utc(2026, 5, 14),
      archivePath: 'notebooks/demo/2026/05/14/run_audit_name/notebook.7z',
      renderPath:
          'notebooks/demo/2026/05/14/run_audit_name/render_notebook.json',
      pageCount: 0,
    );

    final sealed = await service.sealBackupIntegrity(record);
    await attachment.writeAsString('sample,value\nA,2\n');
    final tampered = await service.verifyBackupIntegrity(sealed);

    expect(tampered.isVerified, isFalse);
    expect(
      tampered.changedFiles,
      contains(
        'notebooks/demo/2026/05/14/run_audit_name/extracted/notebook/attachments/3/1/original/audit/raw.csv',
      ),
    );
    expect(
      tampered.extraFiles,
      isNot(
        contains(
          'notebooks/demo/2026/05/14/run_audit_name/audit/backup_audit_summary.md',
        ),
      ),
    );
  });

  test('integrity seal rejects broken local ledger chain', () async {
    final root = await Directory.systemTemp.createTemp(
      'benchvault_integrity_chain_test_',
    );
    addTearDown(() => root.delete(recursive: true));

    final service = BackupService(root: root);

    Future<BackupRecord> createSealedRecord(String runId, int byteValue) async {
      final runDir = Directory(
        '${root.path}/backups/notebooks/demo/2026/05/14/$runId',
      );
      await runDir.create(recursive: true);
      await File('${runDir.path}/notebook.7z').writeAsBytes([byteValue]);
      await File('${runDir.path}/render_notebook.json').writeAsString(
        jsonEncode({
          'name': 'Integrity Demo $runId',
          'createdAt': DateTime.utc(2026, 5, 14).toIso8601String(),
          'archivePath': 'notebooks/demo/2026/05/14/$runId/notebook.7z',
          'nodes': <Object?>[],
        }),
      );
      final record = BackupRecord(
        id: '${runId}_demo',
        notebookName: 'Integrity Demo $runId',
        createdAt: DateTime.utc(2026, 5, 14),
        archivePath: 'notebooks/demo/2026/05/14/$runId/notebook.7z',
        renderPath: 'notebooks/demo/2026/05/14/$runId/render_notebook.json',
        pageCount: 0,
      );
      return service.sealBackupIntegrity(record);
    }

    final first = await createSealedRecord('run_chain_001', 1);
    final second = await createSealedRecord('run_chain_002', 2);
    expect((await service.verifyBackupIntegrity(first)).isVerified, isTrue);
    expect((await service.verifyBackupIntegrity(second)).isVerified, isTrue);

    final ledger = File(
      '${root.path}/local_credentials/integrity_ledger.jsonl',
    );
    final lines = await ledger.readAsLines();
    expect(lines, hasLength(2));
    await ledger.writeAsString('${lines.last}\n');

    final brokenChain = await service.verifyBackupIntegrity(second);
    expect(brokenChain.isVerified, isFalse);
    expect(brokenChain.hasLocalSeal, isFalse);
    expect(brokenChain.statusTitle, 'Local integrity seal missing');
  });

  test('audit export writes markdown json and csv with relative paths', () async {
    final root = await Directory.systemTemp.createTemp(
      'benchvault_audit_export_test_',
    );
    addTearDown(() => root.delete(recursive: true));

    final service = BackupService(root: root);
    final runDir = Directory(
      '${root.path}/backups/notebooks/demo/2026/05/14/run_004',
    );
    await runDir.create(recursive: true);
    await File('${runDir.path}/notebook.7z').writeAsBytes([4, 5, 6]);
    await File('${runDir.path}/render_notebook.json').writeAsString(
      jsonEncode({
        'name': 'Audit Demo',
        'createdAt': DateTime.utc(2026, 5, 14).toIso8601String(),
        'archivePath': 'notebooks/demo/2026/05/14/run_004/notebook.7z',
        'sourceLayout': 'sqlite',
        'nodes': [
          {
            'id': 1,
            'parentId': 0,
            'title': 'Attachment review',
            'isPage': true,
            'position': 1,
            'parts': [
              {
                'id': 8,
                'kindCode': 2,
                'kindLabel': 'Attachment',
                'renderText': 'Microscopy export',
                'position': 1,
                'attachmentName': 'image.czi',
                'attachmentOriginalPath':
                    'notebooks/demo/2026/05/14/run_004/extracted/notebook/attachments/8/2/original/image.czi',
                'attachmentThumbnailPath':
                    'notebooks/demo/2026/05/14/run_004/extracted/notebook/attachments/8/2/thumb/image.png',
                'attachmentVersion': 2,
                'attachmentOriginalVersion': 2,
                'comments': [
                  {
                    'id': 9,
                    'text': 'QA checked image attachment.',
                    'createdAt': '2026-05-14T13:00:00Z',
                    'author': 'QA',
                  },
                ],
              },
            ],
          },
        ],
      }),
    );
    final record = BackupRecord(
      id: 'run_004_demo',
      notebookName: 'Audit Demo',
      createdAt: DateTime.utc(2026, 5, 14),
      archivePath: 'notebooks/demo/2026/05/14/run_004/notebook.7z',
      renderPath: 'notebooks/demo/2026/05/14/run_004/render_notebook.json',
      pageCount: 0,
      contentVerification: const BackupContentVerification(
        archiveBytes: 3,
        expectedOriginalAttachmentCount: 0,
        verifiedOriginalAttachmentCount: 0,
        expectedOriginalAttachmentBytes: 0,
        verifiedOriginalAttachmentBytes: 0,
        manifestPath:
            'notebooks/demo/2026/05/14/run_004/original_files_manifest.json',
        missingOriginals: [],
        sizeMismatches: [],
      ),
    );

    final sealed = await service.sealBackupIntegrity(record);
    final integrityManifest =
        jsonDecode(
              await File(
                '${root.path}/backups/${sealed.integrityManifestPath}',
              ).readAsString(),
            )
            as Map<String, Object?>;
    expect(
      (integrityManifest['evidenceWitnessPlan']
          as Map<String, Object?>)['status'],
      'manual_email_available',
    );

    final audit = await service.exportAuditSummary(sealed);
    final certificationDraft = await service.createCertificationEmailDraft(
      sealed,
    );

    expect(audit.markdownPath, isNot(startsWith(root.path)));
    expect(audit.jsonPath, isNot(startsWith(root.path)));
    expect(audit.csvPath, isNot(startsWith(root.path)));
    expect(audit.hashAnchorPath, isNot(startsWith(root.path)));
    expect(audit.integrityCheck.isVerified, isTrue);
    expect(
      await File('${root.path}/backups/${audit.markdownPath}').readAsString(),
      contains('BenchVault Backup Audit Summary'),
    );
    expect(
      await File('${root.path}/backups/${audit.markdownPath}').readAsString(),
      contains('Archive Diagnostics'),
    );
    expect(
      await File('${root.path}/backups/${audit.csvPath}').readAsString(),
      contains('path,bytes,sha256,modifiedAt'),
    );
    expect(
      await File('${root.path}/backups/${audit.hashAnchorPath}').readAsString(),
      contains('Manifest SHA-256'),
    );
    final auditJson =
        jsonDecode(
              await File(
                '${root.path}/backups/${audit.jsonPath}',
              ).readAsString(),
            )
            as Map<String, Object?>;
    final diagnostics = auditJson['archiveDiagnostics'] as Map<String, Object?>;
    final evidenceWitnessPlan =
        auditJson['evidenceWitnessPlan'] as Map<String, Object?>;
    expect(diagnostics['sourceLayout'], 'sqlite');
    expect(diagnostics['attachmentCount'], 1);
    expect(diagnostics['attachmentThumbnailCount'], 1);
    expect(diagnostics['attachmentVersionCount'], 1);
    expect(evidenceWitnessPlan['status'], 'manual_email_available');
    expect(evidenceWitnessPlan['note'], contains('certification email draft'));
    expect(certificationDraft.subject, contains('Audit Demo'));
    expect(
      certificationDraft.body,
      contains('certifies the local BenchVault backup copy'),
    );
    expect(
      certificationDraft.body,
      contains('does not certify the live LabArchives notebook'),
    );
    expect(certificationDraft.body, contains('Manifest SHA-256'));
    expect(certificationDraft.body, isNot(contains(root.path)));

    final afterExport = await service.verifyBackupIntegrity(sealed);
    expect(afterExport.isVerified, isTrue);
  });
}

class _ReadOnlySecureSecretStore implements SecureSecretStore {
  _ReadOnlySecureSecretStore(this._values);

  final Map<String, String> _values;
  var writeAttempts = 0;

  @override
  bool get isAvailable => true;

  @override
  String get storageLabel => 'read-only test secure store';

  @override
  Future<String?> read({
    required String service,
    required String account,
  }) async {
    return _values['$service::$account'];
  }

  @override
  Future<void> write({
    required String service,
    required String account,
    required String value,
  }) async {
    writeAttempts += 1;
    throw StateError('read-only store');
  }

  @override
  Future<void> delete({
    required String service,
    required String account,
  }) async {}
}

List<int> _tinyTiffBytes({required int width, required int height}) {
  final bytes = Uint8List(8 + 2 + 2 * 12 + 4);
  final data = ByteData.sublistView(bytes);
  bytes[0] = 0x49;
  bytes[1] = 0x49;
  data.setUint16(2, 42, Endian.little);
  data.setUint32(4, 8, Endian.little);
  data.setUint16(8, 2, Endian.little);
  var offset = 10;
  void writeEntry(int tag, int value) {
    data.setUint16(offset, tag, Endian.little);
    data.setUint16(offset + 2, 4, Endian.little);
    data.setUint32(offset + 4, 1, Endian.little);
    data.setUint32(offset + 8, value, Endian.little);
    offset += 12;
  }

  writeEntry(256, width);
  writeEntry(257, height);
  data.setUint32(offset, 0, Endian.little);
  return bytes;
}

List<int> _centralDirectoryOnlyZip(List<String> names) {
  final bytes = <int>[];
  final centralDirectoryOffset = 0;
  for (final name in names) {
    final nameBytes = utf8.encode(name);
    _addUint32(bytes, 0x02014b50);
    _addUint16(bytes, 20);
    _addUint16(bytes, 20);
    _addUint16(bytes, 0);
    _addUint16(bytes, 0);
    _addUint16(bytes, 0);
    _addUint16(bytes, 0);
    _addUint32(bytes, 0);
    _addUint32(bytes, 0);
    _addUint32(bytes, 0);
    _addUint16(bytes, nameBytes.length);
    _addUint16(bytes, 0);
    _addUint16(bytes, 0);
    _addUint16(bytes, 0);
    _addUint16(bytes, 0);
    _addUint32(bytes, 0);
    _addUint32(bytes, 0);
    bytes.addAll(nameBytes);
  }
  final centralDirectorySize = bytes.length;
  _addUint32(bytes, 0x06054b50);
  _addUint16(bytes, 0);
  _addUint16(bytes, 0);
  _addUint16(bytes, names.length);
  _addUint16(bytes, names.length);
  _addUint32(bytes, centralDirectorySize);
  _addUint32(bytes, centralDirectoryOffset);
  _addUint16(bytes, 0);
  return bytes;
}

void _addUint16(List<int> bytes, int value) {
  bytes.add(value & 0xff);
  bytes.add((value >> 8) & 0xff);
}

void _addUint32(List<int> bytes, int value) {
  bytes.add(value & 0xff);
  bytes.add((value >> 8) & 0xff);
  bytes.add((value >> 16) & 0xff);
  bytes.add((value >> 24) & 0xff);
}
