import 'dart:io';

class ArchiveExtractionGuard {
  const ArchiveExtractionGuard();

  static const supportedCommands = ['bsdtar', 'tar', '7z'];
  static bool get supportsExternalExtractors => !Platform.isIOS;

  Future<void> extract({
    required File archive,
    required Directory destination,
  }) async {
    if (!supportsExternalExtractors) {
      throw const ArchiveExtractionException(
        'Archive extraction is not available on iPadOS in this beta. Create and verify full backups with the macOS or Windows app, then open the generated read-only backup on iPad.',
      );
    }
    final parent = destination.parent;
    await parent.create(recursive: true);
    final temp = await parent.createTemp(
      '.${_leafName(destination.path)}.extracting.',
    );
    try {
      final errors = <String>[];
      for (final command in const [_bsdtar, _tar, _sevenZip]) {
        await _emptyDirectory(temp);
        final listResult = await _listArchive(command, archive);
        if (listResult.error != null) {
          errors.add('${command.executable}: ${listResult.error}');
          continue;
        }
        try {
          validateArchiveMembers(listResult.members);
        } on StateError catch (error) {
          throw ArchiveExtractionException(
            'Could not extract ${archive.path}: ${error.message}',
          );
        }
        final ProcessResult extractResult;
        try {
          extractResult = await _run(
            command.executable,
            command.extractArgs(archive.path, temp.path),
          );
        } on ProcessException catch (error) {
          errors.add('${command.executable}: ${error.message}');
          continue;
        }
        if (extractResult.exitCode != 0) {
          errors.add('${command.executable}: ${_processError(extractResult)}');
          continue;
        }
        await verifyExtractedTree(temp);
        if (await destination.exists()) {
          await destination.delete(recursive: true);
        }
        await temp.rename(destination.path);
        return;
      }
      throw ArchiveExtractionException(
        'Could not extract ${archive.path}. ${errors.join(' | ')}',
      );
    } finally {
      if (await temp.exists()) {
        await temp.delete(recursive: true);
      }
    }
  }

  static void validateArchiveMembers(List<ArchiveMember> members) {
    if (members.isEmpty) {
      throw StateError('Archive listing did not contain any files.');
    }
    for (final member in members) {
      validateMemberName(member.path);
      if (member.isLink) {
        throw StateError(
          'Archive contains a link entry that is not safe to extract: ${member.path}',
        );
      }
    }
  }

  static void validateMemberName(String path) {
    final clean = path.trim();
    if (clean.isEmpty) {
      throw StateError('Archive contains an empty path.');
    }
    if (_looksAbsolute(clean)) {
      throw StateError('Archive contains an absolute path: $clean');
    }
    final segments = clean
        .split(RegExp(r'[\\/]+'))
        .where((segment) => segment.isNotEmpty)
        .toList();
    if (segments.isEmpty) {
      throw StateError('Archive contains an empty path.');
    }
    if (segments.every((segment) => segment == '.')) {
      throw StateError('Archive contains an empty path.');
    }
    if (segments.any((segment) => segment == '..')) {
      throw StateError('Archive contains a traversal path: $clean');
    }
    if (segments.any(_hasControlCharacter)) {
      throw StateError('Archive contains a control character in path: $clean');
    }
  }

  static Future<void> verifyExtractedTree(Directory root) async {
    final resolvedRoot = await root.resolveSymbolicLinks();
    await for (final entity in root.list(recursive: true, followLinks: false)) {
      final type = await FileSystemEntity.type(entity.path, followLinks: false);
      if (type == FileSystemEntityType.link) {
        throw ArchiveExtractionException(
          'Could not extract safely: archive produced a symbolic link at ${entity.path}.',
        );
      }
      final resolved = await entity.resolveSymbolicLinks();
      if (!_pathIsWithinOrSame(resolved, resolvedRoot)) {
        throw ArchiveExtractionException(
          'Could not extract safely: archive entry resolved outside the destination.',
        );
      }
    }
  }

  static Future<_ArchiveListResult> _listArchive(
    _ArchiveCommand command,
    File archive,
  ) async {
    final ProcessResult result;
    try {
      result = await _run(command.executable, command.listArgs(archive.path));
    } on ProcessException catch (error) {
      return _ArchiveListResult(const [], error: error.message);
    }
    if (result.exitCode != 0) {
      return _ArchiveListResult(const [], error: _processError(result));
    }
    try {
      return _ArchiveListResult(command.parse(result.stdout.toString()));
    } catch (error) {
      return _ArchiveListResult(const [], error: error.toString());
    }
  }

  static Future<ProcessResult> _run(String executable, List<String> args) {
    return Process.run(executable, args);
  }

  static Future<void> _emptyDirectory(Directory directory) async {
    if (!await directory.exists()) {
      await directory.create(recursive: true);
      return;
    }
    await for (final entity in directory.list(followLinks: false)) {
      await entity.delete(recursive: true);
    }
  }

  static String _processError(ProcessResult result) {
    final stderr = result.stderr.toString().trim();
    final stdout = result.stdout.toString().trim();
    if (stderr.isNotEmpty) {
      return stderr.replaceAll(RegExp(r'\s+'), ' ');
    }
    if (stdout.isNotEmpty) {
      return stdout.replaceAll(RegExp(r'\s+'), ' ');
    }
    return 'exit ${result.exitCode}';
  }

  static bool _looksAbsolute(String path) {
    final normalized = path.replaceAll(r'\', '/');
    return normalized.startsWith('/') ||
        normalized.startsWith('//') ||
        RegExp(r'^[A-Za-z]:/').hasMatch(normalized);
  }

  static bool _hasControlCharacter(String value) {
    for (var index = 0; index < value.length; index++) {
      if (value.codeUnitAt(index) < 32) {
        return true;
      }
    }
    return false;
  }

  static bool _pathIsWithinOrSame(String childPath, String parentPath) {
    final child = _normalizeForContainment(childPath);
    final parent = _normalizeForContainment(parentPath);
    if (child == parent) {
      return true;
    }
    final separator = Platform.isWindows ? r'\' : Platform.pathSeparator;
    final prefix = parent.endsWith(separator) ? parent : '$parent$separator';
    return child.startsWith(prefix);
  }

  static String _normalizeForContainment(String path) {
    final normalized = Directory(path).absolute.path;
    return Platform.isWindows
        ? normalized.replaceAll('/', r'\').toLowerCase()
        : normalized;
  }

  static String _leafName(String path) {
    final segments = path
        .split(RegExp(r'[\\/]+'))
        .where((segment) => segment.isNotEmpty)
        .toList();
    return segments.isEmpty ? 'extract' : segments.last;
  }
}

class ArchiveMember {
  const ArchiveMember({required this.path, this.isLink = false});

  final String path;
  final bool isLink;
}

class ArchiveExtractionException implements Exception {
  const ArchiveExtractionException(this.message);

  final String message;

  @override
  String toString() => message;
}

class _ArchiveListResult {
  const _ArchiveListResult(this.members, {this.error});

  final List<ArchiveMember> members;
  final String? error;
}

class _ArchiveCommand {
  const _ArchiveCommand({
    required this.executable,
    required this.listArgs,
    required this.extractArgs,
    required this.parse,
  });

  final String executable;
  final List<String> Function(String archivePath) listArgs;
  final List<String> Function(String archivePath, String destinationPath)
  extractArgs;
  final List<ArchiveMember> Function(String output) parse;
}

const _bsdtar = _ArchiveCommand(
  executable: 'bsdtar',
  listArgs: _tarListArgs,
  extractArgs: _tarExtractArgs,
  parse: _parseTarVerboseListing,
);

const _tar = _ArchiveCommand(
  executable: 'tar',
  listArgs: _tarListArgs,
  extractArgs: _tarExtractArgs,
  parse: _parseTarVerboseListing,
);

const _sevenZip = _ArchiveCommand(
  executable: '7z',
  listArgs: _sevenZipListArgs,
  extractArgs: _sevenZipExtractArgs,
  parse: _parseSevenZipListing,
);

List<String> _tarListArgs(String archivePath) => ['-tvf', archivePath];

List<String> _tarExtractArgs(String archivePath, String destinationPath) {
  return ['-xf', archivePath, '-C', destinationPath];
}

List<String> _sevenZipListArgs(String archivePath) => [
  'l',
  '-slt',
  archivePath,
];

List<String> _sevenZipExtractArgs(String archivePath, String destinationPath) {
  return ['x', '-y', '-o$destinationPath', archivePath];
}

List<ArchiveMember> _parseTarVerboseListing(String output) {
  final members = <ArchiveMember>[];
  for (final rawLine in output.split('\n')) {
    final line = rawLine.trimRight();
    if (line.trim().isEmpty) {
      continue;
    }
    final mode = line[0];
    var path = _tarPathFromVerboseLine(line);
    if (path == null || path.trim().isEmpty) {
      continue;
    }
    if (mode == 'l' || mode == 'h') {
      path = path.split(' -> ').first;
    }
    members.add(ArchiveMember(path: path, isLink: mode == 'l' || mode == 'h'));
  }
  return members;
}

String? _tarPathFromVerboseLine(String line) {
  for (final pattern in const [
    r'^\S+\s+\S+\s+\S+\s+\S+\s+\d+\s+[A-Z][a-z]{2}\s+\d{1,2}\s+(?:\d{2}:\d{2}|\d{4})\s+(.+)$',
    r'^\S+\s+\S+\s+\d+\s+\d{4}-\d{2}-\d{2}\s+\d{2}:\d{2}\s+(.+)$',
    r'^\S+\s+\S+\s+\S+\s+\S+\s+\d+\s+\d{4}-\d{2}-\d{2}\s+\d{2}:\d{2}\s+(.+)$',
  ]) {
    final match = RegExp(pattern).firstMatch(line);
    if (match != null) {
      return match.group(1);
    }
  }
  final parts = line.trim().split(RegExp(r'\s+'));
  if (parts.length >= 9) {
    return parts.sublist(8).join(' ');
  }
  return null;
}

List<ArchiveMember> _parseSevenZipListing(String output) {
  final members = <ArchiveMember>[];
  var inFiles = false;
  String? path;
  var isLink = false;

  void flush() {
    final current = path;
    if (current != null && current.trim().isNotEmpty) {
      members.add(ArchiveMember(path: current, isLink: isLink));
    }
    path = null;
    isLink = false;
  }

  for (final rawLine in output.split('\n')) {
    final line = rawLine.trimRight();
    if (line.startsWith('----------')) {
      inFiles = true;
      continue;
    }
    if (!inFiles) {
      continue;
    }
    if (line.startsWith('Path = ')) {
      flush();
      path = line.substring('Path = '.length).trim();
      continue;
    }
    if (line.startsWith('Symbolic Link = ')) {
      isLink = true;
      continue;
    }
    if (line.startsWith('Attributes = ')) {
      final attributes = line.substring('Attributes = '.length).toLowerCase();
      if (attributes.contains('l')) {
        isLink = true;
      }
    }
  }
  flush();
  return members;
}
