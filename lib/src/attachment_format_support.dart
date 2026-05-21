import 'backup_models.dart';

enum AttachmentPreviewMode {
  inlineImage,
  inlineText,
  inlineTable,
  sequenceViewer,
  sangerTrace,
  jupyterSummary,
  chemistrySketch,
  generatedPreview,
  structuredSummary,
  archiveSummary,
  downloadOnly,
}

class AttachmentFormatSupport {
  const AttachmentFormatSupport({
    required this.family,
    required this.labArchivesSupport,
    required this.benchvaultSupport,
    required this.previewMode,
    this.labArchivesDirectView = false,
  });

  final String family;
  final String labArchivesSupport;
  final String benchvaultSupport;
  final AttachmentPreviewMode previewMode;
  final bool labArchivesDirectView;

  bool get hasInlinePreview =>
      previewMode == AttachmentPreviewMode.inlineImage ||
      previewMode == AttachmentPreviewMode.inlineText ||
      previewMode == AttachmentPreviewMode.inlineTable ||
      previewMode == AttachmentPreviewMode.sequenceViewer ||
      previewMode == AttachmentPreviewMode.sangerTrace ||
      previewMode == AttachmentPreviewMode.jupyterSummary ||
      previewMode == AttachmentPreviewMode.chemistrySketch ||
      previewMode == AttachmentPreviewMode.generatedPreview ||
      previewMode == AttachmentPreviewMode.structuredSummary ||
      previewMode == AttachmentPreviewMode.archiveSummary;
}

AttachmentFormatSupport attachmentFormatSupport(RenderPart part) {
  final extension = attachmentExtension(part.attachmentName);
  final contentType = (part.attachmentContentType ?? '').toLowerCase();

  if (_browserImageExtensions.contains(extension) ||
      contentType.startsWith('image/') &&
          extension != '.svg' &&
          extension != '.tif' &&
          extension != '.tiff') {
    return const AttachmentFormatSupport(
      family: 'Browser image',
      labArchivesSupport:
          'LabArchives can directly view common browser images and annotate JPG, PNG, and GIF images.',
      benchvaultSupport:
          'BenchVault previews this image inline and can save the original file locally.',
      previewMode: AttachmentPreviewMode.inlineImage,
      labArchivesDirectView: true,
    );
  }
  if (extension == '.tif' || extension == '.tiff') {
    return const AttachmentFormatSupport(
      family: 'TIFF image',
      labArchivesSupport:
          'LabArchives stores TIFF files, but its Image Annotator notes that TIFF is not browser-native.',
      benchvaultSupport:
          'BenchVault preserves the original TIFF, shows a local preview or image summary when possible, and can save it locally for image-analysis tools.',
      previewMode: AttachmentPreviewMode.generatedPreview,
    );
  }
  if (extension == '.pdf' || contentType == 'application/pdf') {
    return const AttachmentFormatSupport(
      family: 'PDF document',
      labArchivesSupport: 'LabArchives can directly view PDF attachments.',
      benchvaultSupport:
          'BenchVault previews the PDF locally when possible, shows document details, preserves the original, and can save it locally.',
      previewMode: AttachmentPreviewMode.generatedPreview,
      labArchivesDirectView: true,
    );
  }
  if (_officeExtensions.contains(extension)) {
    return const AttachmentFormatSupport(
      family: 'Microsoft Office document',
      labArchivesSupport:
          'LabArchives can view Word, Excel, and PowerPoint files through Office for the Web; newer formats can be edited when enabled.',
      benchvaultSupport:
          'BenchVault previews Office files locally when possible, shows document/package details, preserves the original, and can save it locally.',
      previewMode: AttachmentPreviewMode.generatedPreview,
      labArchivesDirectView: true,
    );
  }
  if (extension == '.ipynb') {
    return const AttachmentFormatSupport(
      family: 'Jupyter notebook',
      labArchivesSupport:
          'LabArchives can view Jupyter notebooks in its Docs Viewer.',
      benchvaultSupport:
          'BenchVault summarizes notebook cells inline and can save the original .ipynb file locally.',
      previewMode: AttachmentPreviewMode.jupyterSummary,
      labArchivesDirectView: true,
    );
  }
  if (_tablePreviewExtensions.contains(extension) ||
      contentType.contains('csv') ||
      contentType.contains('tab-separated-values')) {
    return const AttachmentFormatSupport(
      family: 'Tabular data',
      labArchivesSupport:
          'LabArchives can directly view and index supported text and tabular files under the attachment size threshold.',
      benchvaultSupport:
          'BenchVault previews this file as a table and can save the original file locally.',
      previewMode: AttachmentPreviewMode.inlineTable,
      labArchivesDirectView: true,
    );
  }
  if (_molecularTextExtensions.contains(extension)) {
    return const AttachmentFormatSupport(
      family: 'Molecular sequence text',
      labArchivesSupport:
          'LabArchives SnapGene/Geneious integrations support common sequence formats such as FASTA, GenBank, and EMBL.',
      benchvaultSupport:
          'BenchVault previews sequence content as a compact sequence viewer and can save the original file locally.',
      previewMode: AttachmentPreviewMode.sequenceViewer,
      labArchivesDirectView: true,
    );
  }
  if (extension == '.ab1') {
    return const AttachmentFormatSupport(
      family: 'Sanger trace file',
      labArchivesSupport:
          'LabArchives stores Sanger trace attachments and sequence-analysis tools commonly open ABIF .ab1 files.',
      benchvaultSupport:
          'BenchVault previews ABIF base calls and trace channels when readable, preserves the original, and can save it locally for SeqTrace, SnapGene, Geneious, or compatible tools.',
      previewMode: AttachmentPreviewMode.sangerTrace,
      labArchivesDirectView: true,
    );
  }
  if (_snapGeneBinaryExtensions.contains(extension)) {
    return const AttachmentFormatSupport(
      family: 'Molecular biology project file',
      labArchivesSupport:
          'LabArchives SnapGene/Geneious integrations support this sequence-project family and may show a sequence preview.',
      benchvaultSupport:
          'BenchVault shows a local molecular-file summary, preserves the original, and can save it locally for SnapGene, Geneious, or compatible tools.',
      previewMode: AttachmentPreviewMode.structuredSummary,
      labArchivesDirectView: true,
    );
  }
  if (_chemicalExtensions.contains(extension)) {
    return AttachmentFormatSupport(
      family: 'Chemical structure file',
      labArchivesSupport:
          'LabArchives Inventory accepts chemical file formats including CDX, CDXML, MOL, SDF, and SKC.',
      benchvaultSupport: _chemicalTextExtensions.contains(extension)
          ? 'BenchVault previews supported structure coordinates as a molecule sketch and can save the original file locally.'
          : 'BenchVault shows a local chemical-file summary and can save the original file locally for a chemical drawing or structure tool.',
      previewMode: _chemicalTextExtensions.contains(extension)
          ? AttachmentPreviewMode.chemistrySketch
          : AttachmentPreviewMode.structuredSummary,
      labArchivesDirectView: true,
    );
  }
  if (extension == '.svg' ||
      contentType == 'image/svg+xml' ||
      extension == '.html' ||
      extension == '.htm' ||
      contentType == 'text/html') {
    return const AttachmentFormatSupport(
      family: 'Rendered document',
      labArchivesSupport:
          'LabArchives can directly view browser-rendered attachment families such as HTML and SVG when policy and browser controls allow.',
      benchvaultSupport:
          'BenchVault uses a local rendered preview when the platform can render this file and preserves the original for review.',
      previewMode: AttachmentPreviewMode.generatedPreview,
      labArchivesDirectView: true,
    );
  }
  if (_textPreviewExtensions.contains(extension) ||
      contentType.startsWith('text/') ||
      contentType.contains('json') ||
      contentType.contains('xml')) {
    return const AttachmentFormatSupport(
      family: 'Text or tabular file',
      labArchivesSupport:
          'LabArchives can directly view and index supported text files under the attachment size threshold.',
      benchvaultSupport:
          'BenchVault previews the text inline and can save the original file locally.',
      previewMode: AttachmentPreviewMode.inlineText,
      labArchivesDirectView: true,
    );
  }
  if (_mediaExtensions.contains(extension) ||
      contentType.startsWith('audio/') ||
      contentType.startsWith('video/')) {
    return const AttachmentFormatSupport(
      family: 'Media file',
      labArchivesSupport:
          'LabArchives can store media attachments and commonly shows recognized media with viewer or file-type controls.',
      benchvaultSupport:
          'BenchVault previews media locally when possible, shows media details, preserves the original, and can save it locally for playback.',
      previewMode: AttachmentPreviewMode.generatedPreview,
    );
  }
  if (_archiveExtensions.contains(extension)) {
    return const AttachmentFormatSupport(
      family: 'Archive or package',
      labArchivesSupport:
          'LabArchives stores arbitrary attachment formats, including packages and archives.',
      benchvaultSupport:
          'BenchVault preserves the original archive and shows a safe local package summary without unpacking it into the backup.',
      previewMode: AttachmentPreviewMode.archiveSummary,
    );
  }
  return const AttachmentFormatSupport(
    family: 'Generic attachment',
    labArchivesSupport:
        'LabArchives allows documents of any file type and format to be attached to a notebook page.',
    benchvaultSupport:
        'BenchVault preserves the original file and can save it locally even when no inline preview is available.',
    previewMode: AttachmentPreviewMode.downloadOnly,
  );
}

String attachmentExtension(String? filename) {
  final clean = filename?.trim().toLowerCase() ?? '';
  final index = clean.lastIndexOf('.');
  if (index <= 0 || index == clean.length - 1) {
    return '';
  }
  return clean.substring(index);
}

const _browserImageExtensions = {
  '.png',
  '.jpg',
  '.jpeg',
  '.gif',
  '.webp',
  '.bmp',
};

const _officeExtensions = {
  '.doc',
  '.docx',
  '.xls',
  '.xlsx',
  '.xlsm',
  '.xlsb',
  '.ppt',
  '.pptx',
  '.pps',
  '.ppsx',
};

const _textPreviewExtensions = {
  '.txt',
  '.md',
  '.json',
  '.xml',
  '.yaml',
  '.yml',
  '.log',
  '.ini',
  '.conf',
  '.rtf',
};

const _tablePreviewExtensions = {
  '.csv',
  '.tsv',
  '.bed',
  '.vcf',
  '.gff',
  '.gff3',
  '.gtf',
};

const _molecularTextExtensions = {
  '.fa',
  '.fasta',
  '.fas',
  '.fq',
  '.fastq',
  '.gb',
  '.gbk',
  '.genbank',
  '.embl',
  '.seq',
};

const _snapGeneBinaryExtensions = {
  '.dna',
  '.xdna',
  '.clc',
  '.pdw',
  '.cx5',
  '.cm5',
  '.nucl',
  '.gcproj',
  '.cow',
  '.gcc',
  '.sbd',
  '.geneious',
};

const _chemicalExtensions = {'.cdx', '.cdxml', '.mol', '.sdf', '.skc'};

const _chemicalTextExtensions = {'.cdxml', '.mol', '.sdf'};

const _mediaExtensions = {
  '.mp3',
  '.wav',
  '.m4a',
  '.aac',
  '.mp4',
  '.mov',
  '.m4v',
  '.avi',
};

const _archiveExtensions = {
  '.zip',
  '.7z',
  '.tar',
  '.gz',
  '.tgz',
  '.bz2',
  '.xz',
};
