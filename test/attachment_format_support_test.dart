import 'package:benchvault/src/attachment_format_support.dart';
import 'package:benchvault/src/backup_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('classifies LabArchives-supported attachment families', () {
    expect(
      _support('gel.png', contentType: 'image/png').previewMode,
      AttachmentPreviewMode.inlineImage,
    );
    expect(
      _support('vector.svg', contentType: 'image/svg+xml').previewMode,
      AttachmentPreviewMode.generatedPreview,
    );
    expect(
      _support('qpcr_results.csv', contentType: 'text/csv').previewMode,
      AttachmentPreviewMode.inlineTable,
    );
    expect(
      _support('raw_image.tif').previewMode,
      AttachmentPreviewMode.generatedPreview,
    );
    expect(_support('protocol.docx').labArchivesDirectView, isTrue);
    expect(
      _support('protocol.docx').previewMode,
      AttachmentPreviewMode.generatedPreview,
    );
    expect(
      _support('analysis.ipynb').previewMode,
      AttachmentPreviewMode.jupyterSummary,
    );
    expect(_support('plasmid.dna').family, 'Molecular biology project file');
    expect(
      _support('plasmid.dna').previewMode,
      AttachmentPreviewMode.structuredSummary,
    );
    expect(
      _support('sanger_trace.ab1').previewMode,
      AttachmentPreviewMode.structuredSummary,
    );
    expect(
      _support('amplicon.fasta').previewMode,
      AttachmentPreviewMode.sequenceViewer,
    );
    expect(
      _support('compound.sdf').previewMode,
      AttachmentPreviewMode.chemistrySketch,
    );
    expect(
      _support('compound.cdx').previewMode,
      AttachmentPreviewMode.structuredSummary,
    );
    expect(
      _support('archive.zip').previewMode,
      AttachmentPreviewMode.archiveSummary,
    );
    expect(_support('instrument_export.custom').family, 'Generic attachment');
  });
}

AttachmentFormatSupport _support(String filename, {String? contentType}) {
  return attachmentFormatSupport(
    RenderPart(
      id: 1,
      kindCode: 2,
      kindLabel: 'Attachment',
      renderText: '',
      position: 1,
      attachmentName: filename,
      attachmentContentType: contentType,
    ),
  );
}
