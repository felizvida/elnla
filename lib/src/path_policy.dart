bool isAbsoluteBackupRootPath(String path) {
  final cleanPath = path.trim();
  if (cleanPath.isEmpty) {
    return false;
  }

  if (cleanPath.startsWith('/')) {
    return true;
  }
  final normalized = cleanPath.replaceAll(r'\', '/');
  final hasWindowsDrive = RegExp(r'^[A-Za-z]:/').hasMatch(normalized);
  final hasWindowsUncShare =
      normalized.startsWith('//') &&
      normalized
              .substring(2)
              .split('/')
              .where((part) => part.isNotEmpty)
              .length >=
          2;
  return hasWindowsDrive || hasWindowsUncShare;
}

String? backupRootPathValidationError(String path) {
  final cleanPath = path.trim();
  if (cleanPath.isEmpty) {
    return 'Choose a backup folder.';
  }
  if (!isAbsoluteBackupRootPath(cleanPath)) {
    return 'Choose a full folder path, not a relative name.';
  }
  if (_isFilesystemRootPath(cleanPath)) {
    return 'Choose a dedicated backup folder, not a drive or share root.';
  }
  return null;
}

String requireAbsoluteBackupRootPath(String path) {
  final cleanPath = path.trim();
  final error = backupRootPathValidationError(cleanPath);
  if (error != null) {
    throw StateError(error);
  }
  return cleanPath;
}

bool _isFilesystemRootPath(String path) {
  final normalized = path.trim().replaceAll(r'\', '/');
  if (normalized == '/') {
    return true;
  }
  if (RegExp(r'^[A-Za-z]:/?$').hasMatch(normalized)) {
    return true;
  }
  if (normalized.startsWith('//')) {
    final parts = normalized
        .substring(2)
        .split('/')
        .where((part) => part.isNotEmpty)
        .toList();
    return parts.length <= 2;
  }
  return false;
}
