import 'dart:io';
import 'dart:ui' as ui;

import 'package:benchvault/src/attachment_format_support.dart';
import 'package:benchvault/src/backup_service.dart';
import 'package:benchvault/src/demo_backup.dart';
import 'package:benchvault/src/notebook_search_service.dart';
import 'package:benchvault/src/sanger_trace_preview.dart';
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
        'Sanger trace file',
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

    final pdf = attachments.singleWhere(
      (part) => part.attachmentName == 'qc_report.pdf',
    );
    final pdfPreview = await service.loadAttachmentStructuredPreview(
      record: demo.backup,
      part: pdf,
    );
    expect(pdfPreview, contains('Preview: PDF document'));
    expect(pdfPreview, contains('BenchVault Demo QC Report'));

    final spreadsheet = attachments.singleWhere(
      (part) => part.attachmentName == 'plate_reader.xlsx',
    );
    final spreadsheetPreview = await service.loadAttachmentStructuredPreview(
      record: demo.backup,
      part: spreadsheet,
    );
    expect(spreadsheetPreview, contains('Preview: Office Open XML package'));
    expect(spreadsheetPreview, contains('Worksheets: 1'));

    final tiff = attachments.singleWhere(
      (part) => part.attachmentName == 'confocal_stack.tiff',
    );
    final tiffPreview = await service.loadAttachmentStructuredPreview(
      record: demo.backup,
      part: tiff,
    );
    expect(tiffPreview, contains('Preview: TIFF image'));
    expect(tiffPreview, contains('Image size: 1600 x 1200'));

    final media = attachments.singleWhere(
      (part) => part.attachmentName == 'time_lapse_preview.mp4',
    );
    final mediaPreview = await service.loadAttachmentStructuredPreview(
      record: demo.backup,
      part: media,
    );
    expect(mediaPreview, contains('Preview: MP4/QuickTime-family media'));

    final sanger = attachments.singleWhere(
      (part) => part.attachmentName == 'sanger_trace.ab1',
    );
    final sangerBytes = await service.loadAttachmentBytesPreview(
      record: demo.backup,
      part: sanger,
    );
    final sangerPreview = SangerTracePreview.fromBytes(sangerBytes);
    expect(sangerPreview, isNotNull);
    expect(sangerPreview!.synthetic, isFalse);
    expect(sangerPreview.baseCount, 20);
    expect(sangerPreview.channels, hasLength(4));

    final image = attachments.singleWhere(
      (part) => part.attachmentName == 'zebrafish_embryo.png',
    );
    final imageFile = await service.resolveOriginalAttachmentFile(
      record: demo.backup,
      part: image,
    );
    final codec = await ui.instantiateImageCodec(
      await imageFile!.readAsBytes(),
    );
    addTearDown(codec.dispose);
    final frame = await codec.getNextFrame();
    addTearDown(frame.image.dispose);
    expect(frame.image.width, 48);
    expect(frame.image.height, 32);
    final imagePreview = await service.loadAttachmentStructuredPreview(
      record: demo.backup,
      part: image,
    );
    expect(imagePreview, contains('Preview: PNG image'));
    expect(imagePreview, contains('Image size: 48 x 32'));

    final searchResult = await NotebookSearchService(
      service,
    ).search('zebrafish cytokine attachment previews');
    expect(searchResult.usedOpenAi, isFalse);
    expect(searchResult.hits, isNotEmpty);
    expect(searchResult.answer.toLowerCase(), contains('local search'));
  });
}
