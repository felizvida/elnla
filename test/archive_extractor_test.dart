import 'dart:io';

import 'package:benchvault/src/archive_extractor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('archive member validation accepts normal LabArchives paths', () {
    expect(
      () => ArchiveExtractionGuard.validateArchiveMembers(const [
        ArchiveMember(path: 'notebook/tree_nodes.json'),
        ArchiveMember(path: './notebook/pages/page_1.json'),
        ArchiveMember(path: 'notebook/attachments/3/1/original/raw_image.tif'),
      ]),
      returnsNormally,
    );
  });

  test('archive member validation rejects path traversal and absolutes', () {
    for (final path in const [
      '../outside.txt',
      'notebook/../../outside.txt',
      '/tmp/outside.txt',
      r'C:\Users\Public\outside.txt',
      r'\\server\share\outside.txt',
    ]) {
      expect(
        () => ArchiveExtractionGuard.validateArchiveMembers([
          ArchiveMember(path: path),
        ]),
        throwsStateError,
        reason: path,
      );
    }
  });

  test('archive member validation rejects link entries', () {
    expect(
      () => ArchiveExtractionGuard.validateArchiveMembers(const [
        ArchiveMember(path: 'notebook/link', isLink: true),
      ]),
      throwsStateError,
    );
  });

  test('extracts a safe tar archive through guarded path validation', () async {
    final ProcessResult tarAvailable;
    try {
      tarAvailable = await Process.run('tar', ['--version']);
    } on ProcessException {
      return;
    }
    if (tarAvailable.exitCode != 0) {
      return;
    }
    final root = await Directory.systemTemp.createTemp(
      'benchvault_safe_extract_test_',
    );
    addTearDown(() => root.delete(recursive: true));
    final source = Directory('${root.path}/source');
    await source.create();
    await File('${source.path}/tree_nodes.json').writeAsString('[]');
    final archive = File('${root.path}/notebook.tar');
    final create = await Process.run('tar', [
      '-cf',
      archive.path,
      '-C',
      source.path,
      'tree_nodes.json',
    ]);
    if (create.exitCode != 0) {
      return;
    }

    final destination = Directory('${root.path}/extracted');
    await const ArchiveExtractionGuard().extract(
      archive: archive,
      destination: destination,
    );

    expect(
      await File('${destination.path}/tree_nodes.json').readAsString(),
      '[]',
    );
  });

  test('extracted tree verification rejects symlinks when supported', () async {
    if (Platform.isWindows) {
      return;
    }
    final root = await Directory.systemTemp.createTemp(
      'benchvault_extract_guard_test_',
    );
    addTearDown(() => root.delete(recursive: true));
    await File('${root.path}/safe.txt').writeAsString('safe');
    await Link('${root.path}/unsafe_link').create('/tmp');

    await expectLater(
      ArchiveExtractionGuard.verifyExtractedTree(root),
      throwsA(isA<ArchiveExtractionException>()),
    );
  });
}
