import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'backup_models.dart';
import 'backup_service.dart';
import 'preflight_models.dart';
import 'search_models.dart';

const demoBackupId = 'demo_20260514_090000Z';
const demoNotebookName = 'Demo NICHD Molecular Biology Notebook';
const demoShowcaseSearchQuery =
    'Which records show preview breadth, certification, and qPCR evidence?';
const _demoNotebookSlug = 'demo_nichd_molecular_biology_notebook';
const _demoRunRoot = 'notebooks/$_demoNotebookSlug/2026/05/14/$demoBackupId';
const _demoArchivePath = '$_demoRunRoot/notebook.7z';
const _demoRenderPath = '$_demoRunRoot/render_notebook.json';
const _demoReadablePath = '$_demoRunRoot/readable/notebook.md';
const _demoSearchIndexPath = '$_demoRunRoot/readable/search_index.jsonl';
const _demoIntegrityPath = '$_demoRunRoot/integrity_manifest.json';
const _demoOriginalsManifestPath = '$_demoRunRoot/original_files_manifest.json';

class BenchVaultDemoData {
  const BenchVaultDemoData({
    required this.notebook,
    required this.backup,
    required this.latestRun,
    required this.integrityCheck,
    required this.preflightReport,
    required this.searchResult,
    required this.log,
  });

  final RenderNotebook notebook;
  final BackupRecord backup;
  final BackupRunManifest latestRun;
  final BackupIntegrityCheck integrityCheck;
  final BackupPreflightReport preflightReport;
  final NotebookSearchResult searchResult;
  final List<String> log;

  RenderNode? nodeByTitle(String title) {
    for (final node in notebook.nodes) {
      if (node.title == title) {
        return node;
      }
    }
    return notebook.firstPage;
  }
}

Future<BenchVaultDemoData> loadBenchVaultProductDemo(
  BackupService service,
) async {
  final attachments = _demoAttachments();
  final notebook = _demoNotebook(attachments);
  final backup = _demoBackupRecord(notebook, attachments);
  await _writeDemoFiles(
    service: service,
    notebook: notebook,
    backup: backup,
    attachments: attachments,
  );
  final integrity = await service.verifyBackupIntegrity(backup);
  return BenchVaultDemoData(
    notebook: notebook,
    backup: backup,
    latestRun: _demoRunManifest(backup, notebook),
    integrityCheck: integrity,
    preflightReport: _demoPreflightReport(),
    searchResult: demoOpenAiSearchResult(),
    log: const [
      'Opened bundled demo backup tour',
      'Verified local tamper-evidence seal for the demo copy',
      'Indexed the readable copy for local and AI-assisted search examples',
      'Preserved 14 original demo attachments across research file families',
    ],
  );
}

NotebookSearchResult demoOpenAiSearchResult({String? query}) {
  final effectiveQuery = query?.trim().isNotEmpty == true
      ? query!.trim()
      : demoShowcaseSearchQuery;
  const backupCreatedAt = '2026-05-14T09:00:00.000Z';
  return NotebookSearchResult(
    query: effectiveQuery,
    answer:
        'The demo backup highlights three BenchVault advantages: broad attachment review, certify-copy witnessing, and AI-assisted search with source references. The preview gallery preserves and classifies CSV, FASTA, Sanger trace, SnapGene-style DNA, SDF chemistry, PDF, Excel, Jupyter, TIFF, PNG, ZIP, and MP4-style files [1]. The certification page explains that Certify Copy prepares a witness email for the verified local backup fingerprint, not for the live LabArchives notebook [2]. The qPCR page records the IL6/TNF run, control checks, and the original result table used for later review [3].',
    hits: [
      NotebookSearchHit(
        chunk: NotebookSearchChunk(
          id: '$demoBackupId:5:preview',
          backupId: demoBackupId,
          notebookName: demoNotebookName,
          backupCreatedAt: DateTime.parse(backupCreatedAt),
          nodeId: 5,
          pageTitle: 'Preview Gallery',
          path: 'Feature Tour / Preview Gallery',
          text:
              'BenchVault previews or summarizes more research file families than the LabArchives browser view alone: CSV, FASTA, Sanger AB1, SnapGene DNA, SDF chemistry, PDF, Office package, Jupyter notebook, TIFF, PNG, ZIP, and media containers.',
          attachments: const [
            'qpcr_results.csv',
            'amplicon.fasta',
            'sanger_trace.ab1',
            'plasmid_map.dna',
            'compound_panel.sdf',
            'qc_report.pdf',
            'plate_reader.xlsx',
            'analysis_notebook.ipynb',
            'confocal_stack.tiff',
            'zebrafish_embryo.png',
            'instrument_bundle.zip',
            'time_lapse_preview.mp4',
          ],
          partCount: 15,
        ),
        score: 44.5,
        snippet:
            'Preview Gallery preserves and classifies CSV, FASTA, AB1, DNA, SDF, PDF, Office, Jupyter, TIFF, PNG, ZIP, and MP4-style files.',
      ),
      NotebookSearchHit(
        chunk: NotebookSearchChunk(
          id: '$demoBackupId:6:certify',
          backupId: demoBackupId,
          notebookName: demoNotebookName,
          backupCreatedAt: DateTime.parse(backupCreatedAt),
          nodeId: 6,
          pageTitle: 'Certify Copy Walkthrough',
          path: 'Feature Tour / Certify Copy Walkthrough',
          text:
              'Certify Copy opens an email draft containing the local backup fingerprint, manifest SHA-256, protected file count, and audit file paths. It certifies the local backup copy only.',
          partCount: 4,
        ),
        score: 39.1,
        snippet:
            'Certify Copy opens an email draft with the verified local backup fingerprint and witness-friendly metadata.',
      ),
      NotebookSearchHit(
        chunk: NotebookSearchChunk(
          id: '$demoBackupId:3:qpcr',
          backupId: demoBackupId,
          notebookName: demoNotebookName,
          backupCreatedAt: DateTime.parse(backupCreatedAt),
          nodeId: 3,
          pageTitle: 'qPCR Cytokine Panel',
          path: 'Experiments / qPCR Cytokine Panel',
          text:
              'IL6, TNF, and housekeeping controls were reviewed after zebrafish embryo exposure and mouse organoid-conditioned media treatment. Original qPCR results are preserved as CSV.',
          attachments: const ['qpcr_results.csv'],
          partCount: 5,
        ),
        score: 33.8,
        snippet:
            'qPCR Cytokine Panel records IL6/TNF results and preserves the original qPCR CSV attachment.',
      ),
    ],
    usedOpenAi: true,
  );
}

List<_DemoAttachment> _demoAttachments() {
  return [
    _DemoAttachment.text(
      id: 101,
      pageId: 3,
      name: 'qpcr_results.csv',
      contentType: 'text/csv',
      note:
          'IL6 and TNF qPCR table from a zebrafish/mouse cytokine response run',
      text: [
        'sample,model,treatment,target,ct,delta_ct,review',
        'ZF-26hpf-001,zebrafish,LPS pulse,IL6,28.42,4.11,repeat dilution',
        'ZF-26hpf-002,zebrafish,vehicle,IL6,33.10,8.82,baseline',
        'MO-2026-014,mouse organoid,conditioned media,TNF,24.87,2.45,accepted',
        'NTC-IL6,control,water,IL6,,,"no amplification"',
      ].join('\n'),
    ),
    _DemoAttachment.text(
      id: 102,
      pageId: 4,
      name: 'amplicon.fasta',
      contentType: 'application/octet-stream',
      note: 'Sequence text preview for a short cytokine amplicon',
      text:
          '>demo_il6_amplicon chr5:NIH-synthetic\nATGGATGCTACCAAACTGGATATAATCAGGAGACTTGCCTGGTGAAAATCATCACTGGTCTTTTGGAGTTTGAGGTATACCTAGAGTACCTCCAGAACAGATTTGAGAGTAGTGAGGAACAAGCCAGAGCTGTGCAGATGAGTACAAAAGTCCTGATCCAGTTCCTGCAGAAAAAGGCAAAGAATCTAGATGCAATAACCACCCCTGACCCAACCACAAATGCCAGCCTGCTGACGAAGCTGCAGGCACAGAACCAGTGGCTGCAGGACATGACAACCACTCACCTCTTCAGAACGAATTGACAAACAAATTCGGTACATCCTCGACGGCATCTCAGCCCTGAGAAAGGAGACATGTAACAAGAGTAACATGTGTGAAAGCAGCAAAGAGGCACTGGCAGAAAACAACCTGAACCTTCCAAAGATGGCTGAAAAAGAATCTGCTCTGGTCTTCTGGAGTTCCGTTTCTACCTGGAGTTTGTGAAGAACAACTACGATGAGTTCCTCTCTGCAAGAGACTTCCATCCAGTTGCCTTCTTGGGACTGATGCTGGTGACAACCACGGCCTTCCCTACTTCACAAGTCGGAGGCTTAATTACACATGTTCTCTGGGAAATCGTGGAAATGAGAAAAGAGTTGTGCAATGGCAATTCTGATTGTATGAACAACGATGATGCACTTGCAGAAAACAATCTGAAACTTCCAGAGATGGCTGAAAAAGAGTCTGCTCTGGTCTTCTGGAGTTCCGTTTCTACCTGGAGTTTGTGAA',
    ),
    _DemoAttachment.binary(
      id: 103,
      pageId: 5,
      name: 'sanger_trace.ab1',
      contentType: 'application/octet-stream',
      note: 'Sanger trace preview with synthetic ABIF base calls',
      bytes: _syntheticSangerTraceBytes(),
    ),
    _DemoAttachment.binary(
      id: 104,
      pageId: 5,
      name: 'plasmid_map.dna',
      contentType: 'application/octet-stream',
      note: 'SnapGene-style molecular project placeholder',
      bytes: utf8.encode(
        'Synthetic SnapGene-compatible plasmid map placeholder: pNICHD-Reporter-GFP; features promoter, GFP, SV40 polyA.',
      ),
    ),
    _DemoAttachment.text(
      id: 105,
      pageId: 5,
      name: 'compound_panel.sdf',
      contentType: 'chemical/x-mdl-sdfile',
      note: 'Chemical structure text preview for a small compound panel',
      text: [
        'NICHD-DEMO-001',
        '  BenchVault',
        '',
        '  6  6  0  0  0  0            999 V2000',
        '    1.2070   -0.6980    0.0000 C   0  0  0  0  0  0',
        '    0.0000   -1.3960    0.0000 C   0  0  0  0  0  0',
        '   -1.2070   -0.6980    0.0000 N   0  0  0  0  0  0',
        '   -1.2070    0.6980    0.0000 C   0  0  0  0  0  0',
        '    0.0000    1.3960    0.0000 O   0  0  0  0  0  0',
        '    1.2070    0.6980    0.0000 C   0  0  0  0  0  0',
        '  1  2  1  0',
        '  2  3  2  0',
        '  3  4  1  0',
        '  4  5  1  0',
        '  5  6  2  0',
        '  6  1  1  0',
        'M  END',
        r'$$$$',
      ].join('\n'),
    ),
    _DemoAttachment.binary(
      id: 106,
      pageId: 5,
      name: 'qc_report.pdf',
      contentType: 'application/pdf',
      note: 'PDF report summary and Quick Look thumbnail candidate',
      bytes: utf8.encode(
        '%PDF-1.4\n1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj\n'
        '2 0 obj << /Type /Pages /Count 1 /Kids [3 0 R] >> endobj\n'
        '3 0 obj << /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] >> endobj\n'
        '4 0 obj << /Title (BenchVault Demo QC Report) >> endobj\n'
        'trailer << /Root 1 0 R /Info 4 0 R >>\n%%EOF\n',
      ),
    ),
    _DemoAttachment.binary(
      id: 107,
      pageId: 5,
      name: 'plate_reader.xlsx',
      contentType:
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      note: 'Office package summary for a plate reader export',
      bytes: _zipBytes({
        '[Content_Types].xml':
            '<Types><Default Extension="xml" ContentType="application/xml"/></Types>',
        'xl/workbook.xml':
            '<workbook><sheets><sheet name="OD600"/></sheets></workbook>',
        'xl/worksheets/sheet1.xml':
            '<worksheet><sheetData><row><c><v>well</v></c><c><v>OD600</v></c></row></sheetData></worksheet>',
        'docProps/core.xml':
            '<coreProperties><title>Demo plate reader export</title></coreProperties>',
      }),
    ),
    _DemoAttachment.text(
      id: 108,
      pageId: 5,
      name: 'analysis_notebook.ipynb',
      contentType: 'application/x-ipynb+json',
      note: 'Jupyter notebook cell summary',
      text: const JsonEncoder.withIndent('  ').convert({
        'cells': [
          {
            'cell_type': 'markdown',
            'source': [
              '# Cytokine response analysis\n',
              'Demo notebook summary.',
            ],
          },
          {
            'cell_type': 'code',
            'source': [
              'import pandas as pd\n',
              'df = pd.read_csv("qpcr_results.csv")',
            ],
          },
          {
            'cell_type': 'code',
            'source': ['df.groupby("target")["ct"].mean()'],
          },
        ],
        'metadata': {
          'language_info': {'name': 'python'},
          'kernelspec': {'language': 'python', 'name': 'python3'},
        },
        'nbformat': 4,
        'nbformat_minor': 5,
      }),
    ),
    _DemoAttachment.binary(
      id: 109,
      pageId: 5,
      name: 'confocal_stack.tiff',
      contentType: 'image/tiff',
      note: 'TIFF microscopy summary with dimensions',
      bytes: _tinyTiffBytes(width: 1600, height: 1200),
    ),
    _DemoAttachment.binary(
      id: 110,
      pageId: 5,
      name: 'zebrafish_embryo.png',
      contentType: 'image/png',
      note: 'Inline browser-image preview',
      bytes: base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAADAAAAAgCAIAAADbtmxLAAAAxElEQVR42t3WywmAMBAE0CnYejxb'
        'jEV4sAZv3lUQ/CWYSbLjIuwtITxlFgbjNAen7YfgWN+HK816BFeaAOhbzR30ueYC8qA5QE40O8iP'
        'ZgMVvo6me06JHhmaICI27PvgbjOUGOvlawWas+k1CdBontmK5QwyTcx03xKlJmUHUXenKBBRPy4p'
        'swHl9yELUFEfqg6q0IdkGqIPaTRcHxJo6D5krcnsQxV36qd9yPQ+XGm4PqT5l3ClSe1DypzBlSap'
        'D4lTvwBuMNfFZxGpRwAAAABJRU5ErkJggg==',
      ),
    ),
    _DemoAttachment.binary(
      id: 111,
      pageId: 5,
      name: 'instrument_bundle.zip',
      contentType: 'application/zip',
      note: 'Archive file list preview for instrument exports',
      bytes: _zipBytes({
        'README.txt': 'Synthetic demo bundle for BenchVault preview.',
        'plate_reader/export.csv': 'well,od600\nA1,0.42\nA2,0.39\n',
        'imaging/metadata.json':
            '{"instrument":"demo confocal","objective":"20x"}',
      }),
    ),
    _DemoAttachment.binary(
      id: 112,
      pageId: 5,
      name: 'time_lapse_preview.mp4',
      contentType: 'video/mp4',
      note: 'Media container summary',
      bytes: [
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
      ],
    ),
    _DemoAttachment.text(
      id: 113,
      pageId: 7,
      name: 'search_corpus_notes.tsv',
      contentType: 'text/tab-separated-values',
      note: 'Readable sidecar text used by local fallback search',
      text:
          'topic\tpage\tnote\nAI-assisted search\tFeature Tour\tUses selected excerpts only when a key is saved locally.\nlocal fallback\tFeature Tour\tWord, phrase, and typo-tolerant matching remain available without AI-assisted search.\n',
    ),
    _DemoAttachment.text(
      id: 114,
      pageId: 8,
      name: 'witness_anchor.txt',
      contentType: 'text/plain',
      note: 'External hash-anchor text that can be pasted into an email',
      text:
          'BenchVault demo witness anchor\nBackup ID: $demoBackupId\nManifest SHA-256: generated locally when the demo opens\n',
    ),
  ];
}

RenderNotebook _demoNotebook(List<_DemoAttachment> attachments) {
  List<RenderPart> partsForPage(int pageId) {
    return attachments
        .where((attachment) => attachment.pageId == pageId)
        .map((attachment) => attachment.toPart())
        .toList();
  }

  return RenderNotebook(
    name: demoNotebookName,
    createdAt: DateTime.utc(2026, 5, 14, 9),
    archivePath: _demoArchivePath,
    nodes: [
      const RenderNode(
        id: 1,
        parentId: 0,
        title: 'Experiments',
        isPage: false,
        position: 1,
        parts: [],
      ),
      RenderNode(
        id: 3,
        parentId: 1,
        title: 'qPCR Cytokine Panel',
        isPage: true,
        position: 1,
        parts: [
          const RenderPart(
            id: 301,
            kindCode: 0,
            kindLabel: 'Heading',
            renderText: 'qPCR cytokine panel for developmental inflammation',
            position: 1,
          ),
          const RenderPart(
            id: 302,
            kindCode: 1,
            kindLabel: 'Rich text',
            renderText:
                'Study context: synthetic NICHD-style experiment connecting zebrafish embryo exposure, mouse organoid-conditioned media, and cytokine readouts. Controls passed: NTC no amplification, positive control within range, and melt curves reviewed.',
            position: 2,
            comments: [
              RenderComment(
                id: 1,
                text:
                    'This page is synthetic demo content. It is designed to show how BenchVault keeps the original qPCR result table with the page.',
                createdAt: '2026-05-14T08:42:00Z',
                author: 'Demo QA reviewer',
              ),
            ],
          ),
          const RenderPart(
            id: 303,
            kindCode: 5,
            kindLabel: 'Plain text',
            renderText:
                'Observation: IL6 rises in the treated zebrafish set and TNF is elevated in the mouse organoid-conditioned media set. Repeat extraction is planned for the borderline zebrafish sample.',
            position: 3,
          ),
          ...partsForPage(3),
        ],
      ),
      RenderNode(
        id: 4,
        parentId: 1,
        title: 'Sequence And Construct Review',
        isPage: true,
        position: 2,
        parts: [
          const RenderPart(
            id: 401,
            kindCode: 0,
            kindLabel: 'Heading',
            renderText: 'Amplicon and construct review',
            position: 1,
          ),
          const RenderPart(
            id: 402,
            kindCode: 1,
            kindLabel: 'Rich text',
            renderText:
                'The demo backup includes sequence text and molecular-biology project files so the viewer can show both inline sequence previews and structured summaries for files usually opened in SnapGene, Geneious, or trace viewers.',
            position: 2,
          ),
          ...partsForPage(4),
        ],
      ),
      const RenderNode(
        id: 2,
        parentId: 0,
        title: 'Feature Tour',
        isPage: false,
        position: 2,
        parts: [],
      ),
      RenderNode(
        id: 5,
        parentId: 2,
        title: 'Preview Gallery',
        isPage: true,
        position: 1,
        parts: [
          const RenderPart(
            id: 501,
            kindCode: 0,
            kindLabel: 'Heading',
            renderText: 'Preview gallery: more research file families',
            position: 1,
          ),
          const RenderPart(
            id: 502,
            kindCode: 1,
            kindLabel: 'Rich text',
            renderText:
                'BenchVault preserves every original attachment, marks which files LabArchives commonly previews, and adds local summaries for formats a laboratory actually uses: Sanger traces, SnapGene-style maps, chemical structures, microscopy TIFFs, Jupyter notebooks, Office exports, archives, and media containers.',
            position: 2,
          ),
          const RenderPart(
            id: 503,
            kindCode: 5,
            kindLabel: 'Plain text',
            renderText:
                'Open this page to see the viewer badges: Original file preserved, LabArchives-viewable format, BenchVault preview available, thumbnail preserved when available, and byte size.',
            position: 3,
          ),
          ...partsForPage(5),
        ],
      ),
      RenderNode(
        id: 6,
        parentId: 2,
        title: 'Certify Copy Walkthrough',
        isPage: true,
        position: 2,
        parts: [
          const RenderPart(
            id: 601,
            kindCode: 0,
            kindLabel: 'Heading',
            renderText: 'Certify Copy creates a witnessable local-copy record',
            position: 1,
          ),
          const RenderPart(
            id: 602,
            kindCode: 1,
            kindLabel: 'Rich text',
            renderText:
                'After the selected local backup copy verifies, Certify Copy opens an email draft containing the notebook name, backup ID, protected file count, integrity manifest path, and manifest SHA-256. A recipient can witness that this local-copy fingerprint existed when their mail system received it.',
            position: 2,
          ),
          const RenderPart(
            id: 603,
            kindCode: 5,
            kindLabel: 'Plain text',
            renderText:
                'Scope boundary: certification applies to the local backup copy only. It does not certify the live LabArchives notebook or later online edits.',
            position: 3,
          ),
        ],
      ),
      RenderNode(
        id: 7,
        parentId: 2,
        title: 'AI-Assisted Search Showcase',
        isPage: true,
        position: 3,
        parts: [
          const RenderPart(
            id: 701,
            kindCode: 0,
            kindLabel: 'Heading',
            renderText: 'AI-assisted search with local fallback',
            position: 1,
          ),
          const RenderPart(
            id: 702,
            kindCode: 1,
            kindLabel: 'Rich text',
            renderText:
                'Search starts from the readable local copy. If an AI key is saved locally and policy allows it, BenchVault can use selected excerpts and return a generated response with source references back to the local backup. Without AI-assisted search, local word, phrase, and typo-tolerant search remains available.',
            position: 2,
          ),
          ...partsForPage(7),
        ],
      ),
      RenderNode(
        id: 8,
        parentId: 2,
        title: 'Evidence Package',
        isPage: true,
        position: 4,
        parts: [
          const RenderPart(
            id: 801,
            kindCode: 0,
            kindLabel: 'Heading',
            renderText: 'Evidence package for local review',
            position: 1,
          ),
          const RenderPart(
            id: 802,
            kindCode: 1,
            kindLabel: 'Rich text',
            renderText:
                'The demo copy includes an integrity manifest, readable notebook Markdown, search index, original-file manifest, and audit export destination. These files are all relative to the selected backup folder.',
            position: 2,
          ),
          ...partsForPage(8),
        ],
      ),
    ],
  );
}

BackupRecord _demoBackupRecord(
  RenderNotebook notebook,
  List<_DemoAttachment> attachments,
) {
  final originalBytes = attachments.fold<int>(
    0,
    (total, attachment) => total + attachment.bytes.length,
  );
  return BackupRecord(
    id: demoBackupId,
    notebookName: notebook.name,
    createdAt: DateTime.utc(2026, 5, 14, 9),
    archivePath: _demoArchivePath,
    renderPath: _demoRenderPath,
    pageCount: notebook.nodes.where((node) => node.isPage).length,
    readablePath: _demoReadablePath,
    searchIndexPath: _demoSearchIndexPath,
    integrityManifestPath: _demoIntegrityPath,
    contentVerification: BackupContentVerification(
      archiveBytes: _demoArchiveBytes.length,
      expectedOriginalAttachmentCount: attachments.length,
      verifiedOriginalAttachmentCount: attachments.length,
      expectedOriginalAttachmentBytes: originalBytes,
      verifiedOriginalAttachmentBytes: originalBytes,
      manifestPath: _demoOriginalsManifestPath,
      missingOriginals: const [],
      sizeMismatches: const [],
    ),
  );
}

BackupRunManifest _demoRunManifest(
  BackupRecord backup,
  RenderNotebook notebook,
) {
  return BackupRunManifest(
    id: demoBackupId,
    createdAt: DateTime.utc(2026, 5, 14, 9),
    completedAt: DateTime.utc(2026, 5, 14, 9, 4),
    totalNotebookCount: 1,
    records: [backup],
    outcomes: [
      BackupNotebookOutcome(
        notebookName: demoNotebookName,
        notebookNbid: 'demo-nichd-molecular-biology',
        status: BackupOutcomeStatus.success,
        category: BackupFailureCategory.none,
        message: 'Demo backup prepared successfully.',
        backupRecordId: demoBackupId,
        pageCount: notebook.nodes.where((node) => node.isPage).length,
        archiveBytes: backup.contentVerification?.archiveBytes,
        verifiedOriginalAttachmentCount:
            backup.contentVerification?.verifiedOriginalAttachmentCount,
        expectedOriginalAttachmentCount:
            backup.contentVerification?.expectedOriginalAttachmentCount,
      ),
    ],
    log: const [
      'Demo backup prepared successfully.',
      'Verified original demo attachments.',
      'Built readable Markdown and search index.',
      'Sealed local integrity manifest.',
    ],
  );
}

BackupPreflightReport _demoPreflightReport() {
  return BackupPreflightReport(
    generatedAt: DateTime.utc(2026, 5, 14, 9),
    checks: const [
      PreflightCheck(
        id: 'demo_backup',
        title: 'Bundled demo backup',
        detail: 'Synthetic demo notebook is available for offline review.',
        status: PreflightStatus.pass,
      ),
      PreflightCheck(
        id: 'preview_gallery',
        title: 'Attachment preview gallery',
        detail:
            'Demo originals cover text, sequence, molecular, chemical, document, image, archive, notebook, and media families.',
        status: PreflightStatus.pass,
      ),
      PreflightCheck(
        id: 'certify_copy',
        title: 'Certify Copy',
        detail:
            'The demo copy has a local integrity seal and can prepare a witness email draft.',
        status: PreflightStatus.pass,
      ),
      PreflightCheck(
        id: 'openai_search',
        title: 'AI-assisted search showcase',
        detail:
            'The demo opens with an AI-assisted response tied to local source references and keeps local fallback search available.',
        status: PreflightStatus.pass,
      ),
      PreflightCheck(
        id: 'read_only_contract',
        title: 'Read-only LabArchives contract',
        detail:
            'Demo mode does not contact LabArchives and the production write endpoints remain outside the backup flow.',
        status: PreflightStatus.pass,
      ),
    ],
  );
}

Future<void> _writeDemoFiles({
  required BackupService service,
  required RenderNotebook notebook,
  required BackupRecord backup,
  required List<_DemoAttachment> attachments,
}) async {
  final backupRoot = service.backupDir.absolute;
  final runDir = Directory(_joinPortable(backupRoot.path, _demoRunRoot));
  await runDir.create(recursive: true);

  await _writeBytes(
    _joinPortable(backupRoot.path, _demoArchivePath),
    _demoArchiveBytes,
  );
  await _writeString(
    _joinPortable(backupRoot.path, _demoRenderPath),
    notebook.toPrettyJson(),
  );
  await _writeString(
    _joinPortable(backupRoot.path, _demoReadablePath),
    _readableMarkdown(notebook),
  );
  await _writeString(
    _joinPortable(backupRoot.path, _demoSearchIndexPath),
    _searchIndexJsonl(notebook),
  );
  await _writeString(
    _joinPortable(backupRoot.path, '$_demoRunRoot/backup_record.json'),
    const JsonEncoder.withIndent('  ').convert(backup.toJson()),
  );
  await _writeString(
    _joinPortable(backupRoot.path, _demoOriginalsManifestPath),
    const JsonEncoder.withIndent('  ').convert({
      'version': 1,
      'kind': 'benchvault.demo.originals',
      'notebookName': demoNotebookName,
      'backupId': demoBackupId,
      'attachments': [
        for (final attachment in attachments)
          {
            'id': attachment.id,
            'name': attachment.name,
            'path': attachment.originalPath,
            'bytes': attachment.bytes.length,
            'sha256': sha256.convert(attachment.bytes).toString(),
            'note': attachment.note,
          },
      ],
    }),
  );
  for (final attachment in attachments) {
    await _writeBytes(
      _joinPortable(backupRoot.path, attachment.originalPath),
      attachment.bytes,
    );
  }

  final run = _demoRunManifest(backup, notebook);
  await _writeString(
    _joinPortable(backupRoot.path, 'runs/2026/05/14/$demoBackupId.json'),
    const JsonEncoder.withIndent('  ').convert(run.toJson()),
  );

  final manifest = await _buildIntegrityManifest(
    runDir: runDir,
    backupRoot: backupRoot,
    backup: backup,
  );
  final manifestFile = File(_joinPortable(backupRoot.path, _demoIntegrityPath));
  await _writeString(
    manifestFile.path,
    const JsonEncoder.withIndent('  ').convert(manifest),
  );
  final manifestBytes = await manifestFile.readAsBytes();
  final manifestSha256 = sha256.convert(manifestBytes).toString();
  await _appendIntegrityLedger(
    service: service,
    backup: backup,
    manifestSha256: manifestSha256,
    manifestBytes: manifestBytes.length,
  );
}

Future<Map<String, Object?>> _buildIntegrityManifest({
  required Directory runDir,
  required Directory backupRoot,
  required BackupRecord backup,
}) async {
  final files = <Map<String, Object?>>[];
  final paths = <String>[];
  await for (final entity in runDir.list(recursive: true, followLinks: false)) {
    if (entity is! File) {
      continue;
    }
    final name = entity.uri.pathSegments.isEmpty
        ? ''
        : entity.uri.pathSegments.last;
    if (name == 'integrity_manifest.json') {
      continue;
    }
    if (entity.path.split(Platform.pathSeparator).contains('audit')) {
      continue;
    }
    paths.add(_relativePortable(backupRoot.path, entity.path));
  }
  paths.sort();
  var totalBytes = 0;
  for (final path in paths) {
    final file = File(_joinPortable(backupRoot.path, path));
    final bytes = await file.readAsBytes();
    totalBytes += bytes.length;
    files.add({
      'path': path,
      'bytes': bytes.length,
      'sha256': sha256.convert(bytes).toString(),
      'modifiedAt': (await file.stat()).modified.toUtc().toIso8601String(),
    });
  }
  return {
    'version': 1,
    'kind': 'benchvault.backup.integrity',
    'algorithm': 'sha256',
    'backupId': backup.id,
    'notebookName': backup.notebookName,
    'backupCreatedAt': backup.createdAt.toIso8601String(),
    'generatedAt': DateTime.now().toUtc().toIso8601String(),
    'manifestPath': _demoIntegrityPath,
    'fileCount': files.length,
    'totalBytes': totalBytes,
    'note':
        'Synthetic demo seal for the bundled BenchVault tour. It detects later byte changes to protected demo files.',
    'files': files,
  };
}

Future<void> _appendIntegrityLedger({
  required BackupService service,
  required BackupRecord backup,
  required String manifestSha256,
  required int manifestBytes,
}) async {
  final credentialsDir = service.credentialsDir;
  await credentialsDir.create(recursive: true);
  final ledgerFile = File(
    _joinPortable(credentialsDir.path, 'demo_integrity_ledger.jsonl'),
  );
  String? previousEntryHash;
  if (await ledgerFile.exists()) {
    final lines = await ledgerFile.readAsLines();
    for (final line in lines.reversed) {
      if (line.trim().isEmpty) {
        continue;
      }
      final entry = jsonDecode(line) as Map<String, Object?>;
      previousEntryHash = entry['entryHash'] as String?;
      break;
    }
  }
  final entry = <String, Object?>{
    'version': 1,
    'kind': 'benchvault.integrity.ledger',
    'backupId': backup.id,
    'notebookName': backup.notebookName,
    'backupCreatedAt': backup.createdAt.toIso8601String(),
    'sealedAt': DateTime.now().toUtc().toIso8601String(),
    'manifestPath': _demoIntegrityPath,
    'manifestSha256': manifestSha256,
    'manifestBytes': manifestBytes,
    'previousEntryHash': previousEntryHash,
  };
  entry['entryHash'] = _ledgerEntryHash(entry);
  await ledgerFile.writeAsString(
    '${jsonEncode(entry)}\n',
    mode: FileMode.append,
  );
}

String _ledgerEntryHash(Map<String, Object?> entry) {
  final canonical = Map<String, Object?>.from(entry)..remove('entryHash');
  return sha256.convert(utf8.encode(jsonEncode(canonical))).toString();
}

String _readableMarkdown(RenderNotebook notebook) {
  final buffer = StringBuffer()
    ..writeln('# ${notebook.name}')
    ..writeln()
    ..writeln('Synthetic BenchVault demo backup for offline review.')
    ..writeln();
  final byParent = <int, List<RenderNode>>{};
  for (final node in notebook.nodes) {
    byParent.putIfAbsent(node.parentId, () => []).add(node);
  }
  for (final children in byParent.values) {
    children.sort((a, b) => a.position.compareTo(b.position));
  }
  void writeNode(RenderNode node, int depth) {
    final headingLevel = (depth + 1).clamp(2, 6).toInt();
    final prefix = List.filled(headingLevel, '#').join();
    buffer
      ..writeln('$prefix ${node.title}')
      ..writeln();
    for (final part in node.parts) {
      if (part.isAttachment) {
        buffer.writeln(
          '- Attachment: ${part.attachmentName} (${part.attachmentContentType ?? 'unknown'}, ${part.attachmentSize ?? 0} bytes)',
        );
      } else if (part.renderText.trim().isNotEmpty) {
        buffer
          ..writeln(part.renderText.trim())
          ..writeln();
      }
    }
    for (final child in byParent[node.id] ?? const <RenderNode>[]) {
      writeNode(child, depth + 1);
    }
  }

  for (final root in byParent[0] ?? const <RenderNode>[]) {
    writeNode(root, 1);
  }
  return buffer.toString();
}

String _searchIndexJsonl(RenderNotebook notebook) {
  final nodesById = {for (final node in notebook.nodes) node.id: node};
  final lines = <String>[];
  for (final node in notebook.nodes.where((node) => node.isPage)) {
    final attachments = <String>[];
    final textPieces = <String>[];
    for (final part in node.parts) {
      if (part.isAttachment) {
        final attachmentText =
            'Attachment ${part.attachmentName}; ${part.attachmentContentType ?? 'unknown'}; ${part.attachmentSize ?? 0} bytes; ${part.renderText}';
        attachments.add(attachmentText);
        textPieces.add(attachmentText);
      } else {
        textPieces.add(part.renderText);
      }
    }
    final chunk = NotebookSearchChunk(
      id: '$demoBackupId:${node.id}:0',
      backupId: demoBackupId,
      notebookName: notebook.name,
      backupCreatedAt: DateTime.utc(2026, 5, 14, 9),
      nodeId: node.id,
      pageTitle: node.title,
      path: _nodePath(nodesById, node).join(' / '),
      text: textPieces.where((text) => text.trim().isNotEmpty).join('\n\n'),
      attachments: attachments,
      commentCount: node.parts.fold<int>(
        0,
        (total, part) => total + part.comments.length,
      ),
      partCount: node.parts.length,
    );
    lines.add(jsonEncode(chunk.toJson()));
  }
  return '${lines.join('\n')}\n';
}

List<String> _nodePath(Map<int, RenderNode> nodesById, RenderNode node) {
  final parts = <String>[];
  var current = node;
  final seen = <int>{};
  while (seen.add(current.id)) {
    parts.insert(0, current.title);
    if (current.parentId == 0) {
      break;
    }
    final parent = nodesById[current.parentId];
    if (parent == null) {
      break;
    }
    current = parent;
  }
  return parts;
}

Future<void> _writeString(String path, String value) async {
  final file = File(path);
  await file.parent.create(recursive: true);
  await file.writeAsString(value);
}

Future<void> _writeBytes(String path, List<int> value) async {
  final file = File(path);
  await file.parent.create(recursive: true);
  await file.writeAsBytes(value);
}

String _joinPortable(String root, String portablePath) {
  final segments = portablePath.split('/').where((part) => part.isNotEmpty);
  return [root, ...segments].join(Platform.pathSeparator);
}

String _relativePortable(String root, String path) {
  final rootPath = Directory(root).absolute.path;
  final filePath = File(path).absolute.path;
  final separator = Platform.pathSeparator;
  final prefix = rootPath.endsWith(separator)
      ? rootPath
      : '$rootPath$separator';
  if (!filePath.startsWith(prefix)) {
    throw StateError('Demo file is outside the demo backup root.');
  }
  return filePath.substring(prefix.length).split(separator).join('/');
}

final _demoArchiveBytes = utf8.encode(
  'Synthetic BenchVault demo archive placeholder. The real product keeps the original LabArchives .7z archive here.',
);

class _DemoAttachment {
  _DemoAttachment({
    required this.id,
    required this.pageId,
    required this.name,
    required this.contentType,
    required this.note,
    required this.bytes,
  });

  factory _DemoAttachment.text({
    required int id,
    required int pageId,
    required String name,
    required String contentType,
    required String note,
    required String text,
  }) {
    return _DemoAttachment(
      id: id,
      pageId: pageId,
      name: name,
      contentType: contentType,
      note: note,
      bytes: utf8.encode(text),
    );
  }

  factory _DemoAttachment.binary({
    required int id,
    required int pageId,
    required String name,
    required String contentType,
    required String note,
    required List<int> bytes,
  }) {
    return _DemoAttachment(
      id: id,
      pageId: pageId,
      name: name,
      contentType: contentType,
      note: note,
      bytes: bytes,
    );
  }

  final int id;
  final int pageId;
  final String name;
  final String contentType;
  final String note;
  final List<int> bytes;

  String get originalPath =>
      '$_demoRunRoot/extracted/notebook/attachments/$id/1/original/$name';

  RenderPart toPart() {
    return RenderPart(
      id: id,
      kindCode: 2,
      kindLabel: 'Attachment',
      renderText: note,
      position: id.toDouble(),
      attachmentName: name,
      attachmentContentType: contentType,
      attachmentSize: bytes.length,
      attachmentOriginalPath: originalPath,
      attachmentVersion: 1,
      attachmentOriginalVersion: 1,
    );
  }
}

List<int> _syntheticSangerTraceBytes() {
  const bases = 'ATGCGTACGATCGTACGCTA';
  const channelOrder = 'GATC';
  final positions = [
    for (var index = 0; index < bases.length; index++) 12 + index * 12,
  ];
  final traceLength = positions.last + 28;
  final entries = <_DemoAbifEntry>[
    _DemoAbifEntry.text('FWO_', 1, channelOrder),
    _DemoAbifEntry.text('PBAS', 2, bases),
    _DemoAbifEntry.shorts('PLOC', 2, positions),
    for (var index = 0; index < channelOrder.length; index++)
      _DemoAbifEntry.shorts(
        'DATA',
        9 + index,
        _syntheticTraceChannel(
          channelOrder[index],
          bases: bases,
          positions: positions,
          traceLength: traceLength,
        ),
      ),
    _DemoAbifEntry.text('SMPL', 1, 'Demo_Sanger_Run_042'),
    _DemoAbifEntry.text('MCHN', 1, 'BenchVault synthetic ABI 3730'),
  ];

  const headerSize = 6;
  const directoryEntrySize = 28;
  final rootOffset = headerSize;
  final directoryOffset = headerSize + directoryEntrySize;
  var dataOffset = directoryOffset + entries.length * directoryEntrySize;
  for (final entry in entries) {
    if (entry.payload.length > 4) {
      entry.dataOffset = dataOffset;
      dataOffset += entry.payload.length;
    }
  }

  final output = Uint8List(dataOffset);
  final data = ByteData.sublistView(output);
  output.setRange(0, 4, latin1.encode('ABIF'));
  data.setUint16(4, 101, Endian.big);
  _writeAbifDirectoryEntry(
    output,
    data,
    offset: rootOffset,
    name: 'tdir',
    number: 1,
    elementType: 1023,
    elementSize: directoryEntrySize,
    elementCount: entries.length,
    payload: Uint8List(0),
    dataSize: entries.length * directoryEntrySize,
    dataOffset: directoryOffset,
  );
  for (var index = 0; index < entries.length; index++) {
    final entry = entries[index];
    _writeAbifDirectoryEntry(
      output,
      data,
      offset: directoryOffset + index * directoryEntrySize,
      name: entry.name,
      number: entry.number,
      elementType: entry.elementType,
      elementSize: entry.elementSize,
      elementCount: entry.elementCount,
      payload: entry.payload,
      dataSize: entry.payload.length,
      dataOffset: entry.dataOffset,
    );
    if (entry.payload.length > 4) {
      output.setRange(
        entry.dataOffset,
        entry.dataOffset + entry.payload.length,
        entry.payload,
      );
    }
  }
  return output;
}

List<int> _syntheticTraceChannel(
  String channelBase, {
  required String bases,
  required List<int> positions,
  required int traceLength,
}) {
  final values = List<int>.filled(traceLength, 0);
  for (var callIndex = 0; callIndex < bases.length; callIndex++) {
    final peak = positions[callIndex];
    final isCalledBase = bases[callIndex] == channelBase;
    for (var dx = -9; dx <= 9; dx++) {
      final position = peak + dx;
      if (position < 0 || position >= traceLength) {
        continue;
      }
      final amplitude = isCalledBase ? 950 : 95;
      final height = (amplitude * math.exp(-(dx * dx) / 20)).round();
      values[position] = math.max(values[position], height);
    }
  }
  return values;
}

class _DemoAbifEntry {
  _DemoAbifEntry({
    required this.name,
    required this.number,
    required this.elementType,
    required this.elementSize,
    required this.elementCount,
    required this.payload,
  });

  factory _DemoAbifEntry.text(String name, int number, String value) {
    return _DemoAbifEntry(
      name: name,
      number: number,
      elementType: 2,
      elementSize: 1,
      elementCount: value.length,
      payload: Uint8List.fromList(latin1.encode(value)),
    );
  }

  factory _DemoAbifEntry.shorts(String name, int number, List<int> values) {
    final payload = Uint8List(values.length * 2);
    final data = ByteData.sublistView(payload);
    for (var index = 0; index < values.length; index++) {
      data.setUint16(index * 2, values[index], Endian.big);
    }
    return _DemoAbifEntry(
      name: name,
      number: number,
      elementType: 4,
      elementSize: 2,
      elementCount: values.length,
      payload: payload,
    );
  }

  final String name;
  final int number;
  final int elementType;
  final int elementSize;
  final int elementCount;
  final Uint8List payload;
  int dataOffset = 0;
}

void _writeAbifDirectoryEntry(
  Uint8List output,
  ByteData data, {
  required int offset,
  required String name,
  required int number,
  required int elementType,
  required int elementSize,
  required int elementCount,
  required Uint8List payload,
  required int dataSize,
  required int dataOffset,
}) {
  output.setRange(offset, offset + 4, latin1.encode(name.padRight(4)));
  data.setUint32(offset + 4, number, Endian.big);
  data.setUint16(offset + 8, elementType, Endian.big);
  data.setUint16(offset + 10, elementSize, Endian.big);
  data.setUint32(offset + 12, elementCount, Endian.big);
  data.setUint32(offset + 16, dataSize, Endian.big);
  if (dataSize <= 4 && payload.isNotEmpty) {
    output.setRange(offset + 20, offset + 20 + payload.length, payload);
  } else {
    data.setUint32(offset + 20, dataOffset, Endian.big);
  }
  data.setUint32(offset + 24, 0, Endian.big);
}

List<int> _tinyTiffBytes({required int width, required int height}) {
  final bytes = Uint8List(8 + 2 + 2 * 12 + 4);
  final data = ByteData.sublistView(bytes);
  data.setUint8(0, 0x49);
  data.setUint8(1, 0x49);
  data.setUint16(2, 42, Endian.little);
  data.setUint32(4, 8, Endian.little);
  data.setUint16(8, 2, Endian.little);
  data.setUint16(10, 256, Endian.little);
  data.setUint16(12, 4, Endian.little);
  data.setUint32(14, 1, Endian.little);
  data.setUint32(18, width, Endian.little);
  data.setUint16(22, 257, Endian.little);
  data.setUint16(24, 4, Endian.little);
  data.setUint32(26, 1, Endian.little);
  data.setUint32(30, height, Endian.little);
  data.setUint32(34, 0, Endian.little);
  return bytes;
}

List<int> _zipBytes(Map<String, String> entries) {
  final output = BytesBuilder();
  final central = BytesBuilder();
  var offset = 0;
  for (final entry in entries.entries) {
    final name = utf8.encode(entry.key);
    final data = utf8.encode(entry.value);
    final crc = _crc32(data);
    final local = BytesBuilder()
      ..add(_u32(0x04034b50))
      ..add(_u16(20))
      ..add(_u16(0))
      ..add(_u16(0))
      ..add(_u16(0))
      ..add(_u16(0))
      ..add(_u32(crc))
      ..add(_u32(data.length))
      ..add(_u32(data.length))
      ..add(_u16(name.length))
      ..add(_u16(0))
      ..add(name)
      ..add(data);
    final localBytes = local.takeBytes();
    output.add(localBytes);
    central
      ..add(_u32(0x02014b50))
      ..add(_u16(20))
      ..add(_u16(20))
      ..add(_u16(0))
      ..add(_u16(0))
      ..add(_u16(0))
      ..add(_u16(0))
      ..add(_u32(crc))
      ..add(_u32(data.length))
      ..add(_u32(data.length))
      ..add(_u16(name.length))
      ..add(_u16(0))
      ..add(_u16(0))
      ..add(_u16(0))
      ..add(_u16(0))
      ..add(_u32(0))
      ..add(_u32(offset))
      ..add(name);
    offset += localBytes.length;
  }
  final centralOffset = offset;
  final centralBytes = central.takeBytes();
  output.add(centralBytes);
  output
    ..add(_u32(0x06054b50))
    ..add(_u16(0))
    ..add(_u16(0))
    ..add(_u16(entries.length))
    ..add(_u16(entries.length))
    ..add(_u32(centralBytes.length))
    ..add(_u32(centralOffset))
    ..add(_u16(0));
  return output.takeBytes();
}

List<int> _u16(int value) {
  final bytes = Uint8List(2);
  ByteData.sublistView(bytes).setUint16(0, value, Endian.little);
  return bytes;
}

List<int> _u32(int value) {
  final bytes = Uint8List(4);
  ByteData.sublistView(bytes).setUint32(0, value & 0xffffffff, Endian.little);
  return bytes;
}

int _crc32(List<int> bytes) {
  var crc = 0xffffffff;
  for (final byte in bytes) {
    crc ^= byte;
    for (var bit = 0; bit < 8; bit++) {
      final mask = -(crc & 1);
      crc = (crc >>> 1) ^ (0xedb88320 & mask);
    }
  }
  return (crc ^ 0xffffffff) & 0xffffffff;
}
