import 'dart:io';

import 'package:benchvault/src/attachment_format_support.dart';
import 'package:benchvault/src/backup_service.dart';
import 'package:benchvault/src/demo_backup.dart';
import 'package:benchvault/src/notebook_search_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('product demo writes a verified previewable backup copy', () async {
    final root = await Directory.systemTemp.createTemp('benchvault_demo_test_');
    addTearDown(() async {
      if (await root.exists()) {
        await root.delete(recursive: true);
      }
    });

    final service = BackupService(root: root);
    final demo = await loadBenchVaultProductDemo(service);

    expect(demo.backup.contentVerification?.isComplete, isTrue);
    expect(demo.integrityCheck.isVerified, isTrue);
    expect(demo.searchResult.usedOpenAi, isTrue);

    final check = await service.verifyBackupIntegrity(demo.backup);
    expect(check.isVerified, isTrue);
    expect(
      await File(
        '${root.path}/local_credentials/integrity_ledger.jsonl',
      ).exists(),
      isFalse,
    );
    expect(
      await File(
        '${root.path}/local_credentials/demo_integrity_ledger.jsonl',
      ).exists(),
      isTrue,
    );

    final notebook = await service.loadRenderNotebook(demo.backup);
    final attachments = notebook.nodes
        .expand((node) => node.parts)
        .where((part) => part.isAttachment)
        .toList();
    expect(attachments.length, greaterThanOrEqualTo(12));
    expect(
      attachments.map((part) => attachmentFormatSupport(part).family),
      containsAll(<String>[
        'Text or tabular file',
        'Molecular sequence text',
        'Molecular biology project file',
        'Chemical structure file',
        'PDF document',
        'Microsoft Office document',
        'Jupyter notebook',
        'TIFF image',
        'Archive or package',
        'Media file',
      ]),
    );

    final csv = attachments.singleWhere(
      (part) => part.attachmentName == 'qpcr_results.csv',
    );
    final csvPreview = await service.loadAttachmentTextPreview(
      record: demo.backup,
      part: csv,
    );
    expect(csvPreview, contains('IL6'));

    final zip = attachments.singleWhere(
      (part) => part.attachmentName == 'instrument_bundle.zip',
    );
    final zipPreview = await service.loadAttachmentStructuredPreview(
      record: demo.backup,
      part: zip,
    );
    expect(zipPreview, contains('Files listed locally: 3'));

    final searchResult = await NotebookSearchService(
      service,
    ).search('zebrafish cytokine attachment previews');
    expect(searchResult.usedOpenAi, isFalse);
    expect(searchResult.hits, isNotEmpty);
    expect(searchResult.answer.toLowerCase(), contains('local search'));
  });
}
