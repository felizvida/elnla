import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'archive_extractor.dart';
import 'auth_callback_token.dart';
import 'backup_models.dart';
import 'backup_parser.dart';
import 'attachment_format_support.dart';
import 'evidence_witness_models.dart';
import 'labarchives_client.dart';
import 'path_policy.dart';
import 'preflight_models.dart';
import 'readable_notebook_exporter.dart';
import 'search_models.dart';
import 'secure_secret_store.dart';
import 'setup_models.dart';

typedef ProgressCallback = void Function(String message);

class _BackupFailure {
  const _BackupFailure({
    required this.category,
    required this.message,
    required this.nextAction,
  });

  final BackupFailureCategory category;
  final String message;
  final String nextAction;
}

class _ZipEntry {
  const _ZipEntry({
    required this.name,
    required this.compressedSize,
    required this.uncompressedSize,
    required this.compressionMethod,
  });

  final String name;
  final int compressedSize;
  final int uncompressedSize;
  final int compressionMethod;
}

class BackupService {
  BackupService({Directory? root, SecureSecretStore? secretStore})
    : root = root ?? _findProjectRoot(),
      // Only read from the Keychain when using the default project root.
      // A custom `root` means a test/debug environment where the Keychain
      // should not be touched; fall back to DisabledSecretStore in that case.
      _secretStore =
          secretStore ??
          (root == null && MacOSKeychainReadOnlySecretStore.isSupported
              ? const MacOSKeychainReadOnlySecretStore()
              : const DisabledSecretStore());

  final Directory root;
  final SecureSecretStore _secretStore;

  static String backupNotebookSlug(NotebookSummary notebook) {
    final name = _safePathComponent(notebook.name, fallback: 'notebook');
    final nbid = _safePathComponent(notebook.nbid, fallback: 'nbid');
    return nbid == 'nbid' ? name : '${name}_$nbid';
  }

  Directory get credentialsDir =>
      Directory(_join(root.path, 'local_credentials'));

  Directory get backupDir => Directory(_join(root.path, 'backups'));

  String get defaultBackupRootPath => backupDir.path;

  File get _credentialFile =>
      File(_join(credentialsDir.path, 'labarchives.env'));

  File get _userFile =>
      File(_join(credentialsDir.path, 'labarchives_user.env'));

  File get _notebooksFile => File(_join(credentialsDir.path, 'notebooks.tsv'));

  File get _settingsFile =>
      File(_join(credentialsDir.path, 'benchvault_settings.json'));

  File get _aiSearchFile => File(_join(credentialsDir.path, 'ai_search.env'));
  File get _legacyOpenAiSearchFile =>
      File(_join(credentialsDir.path, 'openai.env'));

  File get _integrityLedgerFile =>
      File(_join(credentialsDir.path, 'integrity_ledger.jsonl'));

  File get _demoIntegrityLedgerFile =>
      File(_join(credentialsDir.path, 'demo_integrity_ledger.jsonl'));

  File get _backupLockFile => File(_join(credentialsDir.path, 'backup.lock'));

  Future<LocalSetupStatus> loadSetupStatus() async {
    var notebookCount = 0;
    if (await _notebooksFile.exists()) {
      final lines = await _notebooksFile.readAsLines();
      notebookCount = lines.length > 1 ? lines.length - 1 : 0;
    }
    final hasSecureCredentials = await _hasSecureLabArchivesCredentials();
    final hasFileCredentials = await _hasLabArchivesCredentialFileSecrets();
    return LocalSetupStatus(
      hasCredentials: hasSecureCredentials || hasFileCredentials,
      hasUserAccess: await _userFile.exists(),
      hasNotebookIndex: await _notebooksFile.exists(),
      notebookCount: notebookCount,
    );
  }

  Future<BackupSettings> loadBackupSettings() async {
    if (!await _settingsFile.exists()) {
      return BackupSettings.defaults(defaultBackupRootPath);
    }
    try {
      final json =
          jsonDecode(await _settingsFile.readAsString())
              as Map<String, Object?>;
      final settings = BackupSettings.fromJson(
        json,
        defaultBackupRootPath: defaultBackupRootPath,
      );
      return _safeBackupSettings(settings);
    } catch (_) {
      return BackupSettings.defaults(defaultBackupRootPath);
    }
  }

  Future<BackupSchedule> loadSchedule() async {
    return (await loadBackupSettings()).schedule;
  }

  Future<void> saveSchedule(BackupSchedule schedule) async {
    final settings = (await loadBackupSettings()).copyWith(schedule: schedule);
    await saveBackupSettings(settings);
  }

  Future<void> saveBackupSettings(BackupSettings settings) async {
    final backupRootPath = settings.backupRootPath.trim().isEmpty
        ? defaultBackupRootPath
        : requireAbsoluteBackupRootPath(settings.backupRootPath);
    final cleanSettings = settings.copyWith(backupRootPath: backupRootPath);
    await credentialsDir.create(recursive: true);
    await _settingsFile.writeAsString(
      const JsonEncoder.withIndent('  ').convert(cleanSettings.toJson()),
    );
    await _setOwnerOnlyPermissions(_settingsFile);
  }

  BackupSettings _safeBackupSettings(BackupSettings settings) {
    final backupRootPath = settings.backupRootPath.trim();
    if (backupRootPathValidationError(backupRootPath) != null) {
      return settings.copyWith(backupRootPath: defaultBackupRootPath);
    }
    return settings.copyWith(backupRootPath: backupRootPath);
  }

  Future<OpenAiSearchSettings?> loadOpenAiSearchSettings() async {
    if (_secretStore.isAvailable) {
      final apiKey = await _readOpenAiApiKeySecret();
      if (apiKey != null && apiKey.trim().isNotEmpty) {
        final model = await _openAiModelFromFile();
        return OpenAiSearchSettings(apiKey: apiKey, model: model);
      }
    }
    final searchFile = await _existingAiSearchFile();
    if (searchFile == null) {
      return null;
    }
    final values = await _loadEnv(searchFile);
    final apiKey = values['AI_API_KEY'] ?? values['OPENAI_API_KEY'] ?? '';
    final model =
        values['AI_MODEL'] ??
        values['OPENAI_MODEL'] ??
        OpenAiSearchSettings.defaultModel;
    if (apiKey.trim().isEmpty) {
      return null;
    }
    if (_secretStore.isAvailable) {
      await _writeOpenAiApiKeySecret(apiKey);
      await _writeOpenAiMetadata(model);
      await _deleteLegacyOpenAiSearchFile();
    } else if (searchFile.path == _legacyOpenAiSearchFile.path) {
      await _writeOpenAiFile(apiKey: apiKey, model: model);
      await _deleteLegacyOpenAiSearchFile();
    }
    return OpenAiSearchSettings(apiKey: apiKey, model: model);
  }

  Future<BackupPreflightReport> runPreflight() async {
    final checks = <PreflightCheck>[];
    final setupStatus = await loadSetupStatus();
    final settings = await loadBackupSettings();
    final openAiSettings = await loadOpenAiSearchSettings();
    final notebooks = setupStatus.hasNotebookIndex
        ? await loadNotebookSummaries()
        : <NotebookSummary>[];

    checks.add(_setupPreflight(setupStatus));
    checks.add(_notebookIndexPreflight(setupStatus));
    checks.add(_notebookSelectionPreflight(settings, setupStatus, notebooks));
    checks.add(await _backupFolderPreflight(settings.backupRootPath));
    checks.add(await _diskSpacePreflight(settings.backupRootPath));
    checks.add(await _archiveExtractorPreflight());
    checks.add(_readOnlyContractPreflight());
    checks.add(_openAiPreflight(openAiSettings));
    checks.add(_schedulePreflight(settings.schedule));

    return BackupPreflightReport(
      generatedAt: DateTime.now().toUtc(),
      checks: checks,
    );
  }

  PreflightCheck _setupPreflight(LocalSetupStatus setupStatus) {
    if (setupStatus.hasCredentials && setupStatus.hasUserAccess) {
      return PreflightCheck(
        id: 'credentials',
        title: 'LabArchives authorization',
        detail:
            'Credentials are present in ${_credentialStorageLabel()}; UID is present in local setup metadata.',
        status: PreflightStatus.pass,
      );
    }
    return const PreflightCheck(
      id: 'credentials',
      title: 'LabArchives authorization',
      detail: 'Credentials or UID are missing.',
      status: PreflightStatus.fail,
      nextAction: 'Connect LabArchives credentials from setup.',
    );
  }

  PreflightCheck _notebookIndexPreflight(LocalSetupStatus setupStatus) {
    if (!setupStatus.hasNotebookIndex) {
      return const PreflightCheck(
        id: 'notebook_index',
        title: 'Notebook list',
        detail: 'The local notebook list has not been created yet.',
        status: PreflightStatus.fail,
        nextAction: 'Complete LabArchives setup to capture notebook metadata.',
      );
    }
    if (setupStatus.notebookCount == 0) {
      return const PreflightCheck(
        id: 'notebook_index',
        title: 'Notebook list',
        detail: 'The local notebook list exists but contains no notebooks.',
        status: PreflightStatus.warning,
        nextAction:
            'Reconnect setup after confirming the account owns notebooks you expect to back up.',
      );
    }
    return PreflightCheck(
      id: 'notebook_index',
      title: 'Notebook list',
      detail:
          '${setupStatus.notebookCount} notebook${setupStatus.notebookCount == 1 ? '' : 's'} available for backup attempts.',
      status: PreflightStatus.pass,
    );
  }

  PreflightCheck _notebookSelectionPreflight(
    BackupSettings settings,
    LocalSetupStatus setupStatus,
    List<NotebookSummary> notebooks,
  ) {
    if (!setupStatus.hasNotebookIndex) {
      return const PreflightCheck(
        id: 'notebook_selection',
        title: 'Notebook selection',
        detail: 'Notebook choices are available after setup loads the index.',
        status: PreflightStatus.info,
      );
    }
    if (notebooks.isEmpty) {
      return const PreflightCheck(
        id: 'notebook_selection',
        title: 'Notebook selection',
        detail: 'No notebooks are available to select for backup.',
        status: PreflightStatus.warning,
      );
    }
    if (settings.selectedNotebookNbids == null) {
      return PreflightCheck(
        id: 'notebook_selection',
        title: 'Notebook selection',
        detail:
            'All ${notebooks.length} visible notebook${notebooks.length == 1 ? '' : 's'} selected for backup.',
        status: PreflightStatus.pass,
      );
    }
    final selected = _notebooksSelectedBySettings(
      notebooks: notebooks,
      settings: settings,
    );
    if (selected.isEmpty) {
      return const PreflightCheck(
        id: 'notebook_selection',
        title: 'Notebook selection',
        detail: 'No visible notebooks are selected for backup.',
        status: PreflightStatus.fail,
        nextAction: 'Select at least one notebook before running backup.',
      );
    }
    final selectedIds = settings.selectedNotebookNbids!.toSet();
    final visibleIds = notebooks.map((notebook) => notebook.nbid).toSet();
    final missingCount = selectedIds.difference(visibleIds).length;
    if (missingCount > 0) {
      return PreflightCheck(
        id: 'notebook_selection',
        title: 'Notebook selection',
        detail:
            '${selected.length} visible notebook${selected.length == 1 ? '' : 's'} selected. $missingCount saved selection${missingCount == 1 ? '' : 's'} no longer appear in the notebook list.',
        status: PreflightStatus.warning,
        nextAction:
            'Review notebook selection after reconnecting LabArchives setup.',
      );
    }
    return PreflightCheck(
      id: 'notebook_selection',
      title: 'Notebook selection',
      detail:
          '${selected.length} of ${notebooks.length} visible notebook${notebooks.length == 1 ? '' : 's'} selected for backup.',
      status: PreflightStatus.pass,
    );
  }

  Future<PreflightCheck> _backupFolderPreflight(String backupRootPath) async {
    final cleanPath = backupRootPath.trim();
    if (cleanPath.isEmpty) {
      return const PreflightCheck(
        id: 'backup_folder',
        title: 'Backup folder',
        detail: 'No backup folder is configured.',
        status: PreflightStatus.fail,
        nextAction: 'Choose a protected local backup folder.',
      );
    }
    final pathError = backupRootPathValidationError(cleanPath);
    if (pathError != null) {
      return PreflightCheck(
        id: 'backup_folder',
        title: 'Backup folder',
        detail: pathError,
        status: PreflightStatus.fail,
        nextAction: 'Choose a dedicated protected local backup folder.',
      );
    }
    final directory = Directory(cleanPath);
    Directory? probeDir;
    try {
      await directory.create(recursive: true);
      probeDir = await directory.createTemp('.benchvault_preflight.');
      final probe = File(_join(probeDir.path, 'probe.txt'));
      await probe.writeAsString('benchvault preflight\n');
      await probe.delete();
      await probeDir.delete(recursive: true);
      probeDir = null;
      return PreflightCheck(
        id: 'backup_folder',
        title: 'Backup folder',
        detail: 'Writable: ${_backupFolderDisplayPath(cleanPath)}',
        status: PreflightStatus.pass,
      );
    } catch (error) {
      try {
        if (probeDir != null && await probeDir.exists()) {
          await probeDir.delete(recursive: true);
        }
      } catch (_) {
        // Keep the original preflight error visible.
      }
      return PreflightCheck(
        id: 'backup_folder',
        title: 'Backup folder',
        detail:
            'The configured backup folder is not writable: ${_backupFolderDisplayPath(cleanPath)}. ${_oneLine('$error')}',
        status: PreflightStatus.fail,
        nextAction: 'Choose a folder that this user account can write to.',
      );
    }
  }

  String _backupFolderDisplayPath(String path) {
    try {
      return _relative(path);
    } catch (_) {
      return Directory(path).absolute.path;
    }
  }

  Future<PreflightCheck> _diskSpacePreflight(String backupRootPath) async {
    final cleanPath = backupRootPath.trim();
    if (cleanPath.isEmpty) {
      return const PreflightCheck(
        id: 'disk_space',
        title: 'Backup storage',
        detail: 'Disk space cannot be checked until a backup folder is set.',
        status: PreflightStatus.warning,
      );
    }
    final pathError = backupRootPathValidationError(cleanPath);
    if (pathError != null) {
      return PreflightCheck(
        id: 'disk_space',
        title: 'Backup storage',
        detail: 'Disk space cannot be checked: $pathError',
        status: PreflightStatus.warning,
        nextAction: 'Choose a dedicated backup folder.',
      );
    }
    if (Platform.isIOS) {
      return const PreflightCheck(
        id: 'disk_space',
        title: 'Backup storage',
        detail:
            'iPadOS storage is managed by the app sandbox. Desktop-style backup creation is not enabled in this beta.',
        status: PreflightStatus.info,
      );
    }
    try {
      final availableBytes = Platform.isWindows
          ? await _windowsAvailableBytes(cleanPath)
          : await _posixAvailableBytes(cleanPath);
      return _diskSpaceCapacityCheck(availableBytes);
    } catch (error) {
      return PreflightCheck(
        id: 'disk_space',
        title: 'Backup storage',
        detail: 'Disk-space check could not run: $error',
        status: PreflightStatus.warning,
      );
    }
  }

  PreflightCheck _diskSpaceCapacityCheck(int availableBytes) {
    final availableGiB = availableBytes / (1024 * 1024 * 1024);
    final detail =
        '${availableGiB.toStringAsFixed(1)} GiB available near the backup folder.';
    if (availableGiB < 1) {
      return PreflightCheck(
        id: 'disk_space',
        title: 'Backup storage',
        detail: detail,
        status: PreflightStatus.fail,
        nextAction: 'Free space or choose another backup folder.',
      );
    }
    if (availableGiB < 10) {
      return PreflightCheck(
        id: 'disk_space',
        title: 'Backup storage',
        detail: detail,
        status: PreflightStatus.warning,
        nextAction:
            'Large notebooks may need more space; consider a roomier backup volume.',
      );
    }
    return PreflightCheck(
      id: 'disk_space',
      title: 'Backup storage',
      detail: detail,
      status: PreflightStatus.pass,
    );
  }

  Future<int> _posixAvailableBytes(String cleanPath) async {
    final result = await Process.run('df', [
      '-Pk',
      cleanPath,
    ]).timeout(const Duration(seconds: 10));
    if (result.exitCode != 0) {
      throw StateError('Could not measure free space: ${result.stderr}');
    }
    final lines = result.stdout.toString().trim().split('\n');
    if (lines.length < 2) {
      throw StateError('Unexpected df output.');
    }
    final columns = lines.last.trim().split(RegExp(r'\s+'));
    if (columns.length < 4) {
      throw StateError('Unexpected df columns.');
    }
    return int.parse(columns[3]) * 1024;
  }

  Future<int> _windowsAvailableBytes(String cleanPath) async {
    final result = await Process.run('powershell.exe', [
      '-NoProfile',
      '-NonInteractive',
      '-ExecutionPolicy',
      'Bypass',
      '-Command',
      r'$ErrorActionPreference = "Stop"; $item = Get-Item -LiteralPath $args[0]; $drive = Get-PSDrive -Name $item.PSDrive.Name -PSProvider FileSystem; [Console]::Out.Write([int64]$drive.Free)',
      cleanPath,
    ]).timeout(const Duration(seconds: 10));
    if (result.exitCode != 0) {
      throw StateError('Could not measure free space: ${result.stderr}');
    }
    final raw = result.stdout.toString().trim();
    final bytes = int.tryParse(raw);
    if (bytes == null) {
      throw StateError('Unexpected Windows free-space output: $raw');
    }
    return bytes;
  }

  Future<PreflightCheck> _archiveExtractorPreflight() async {
    if (Platform.isIOS) {
      return const PreflightCheck(
        id: 'archive_extractor',
        title: 'Archive extraction',
        detail:
            'iPadOS cannot run the desktop archive tools needed to unpack LabArchives .7z backups in this beta.',
        status: PreflightStatus.fail,
        nextAction:
            'Create and verify full backups with the macOS or Windows app, then open the generated read-only backup on iPad.',
      );
    }
    final command = await _findArchiveExtractor();
    final sqliteCommand = await _findCommand('sqlite3');
    if (command != null) {
      return PreflightCheck(
        id: 'archive_extractor',
        title: 'Archive extraction',
        detail:
            'Archive extractor available: $command. SQLite backup compatibility: ${sqliteCommand ?? 'not available'}.',
        status: PreflightStatus.pass,
      );
    }
    return const PreflightCheck(
      id: 'archive_extractor',
      title: 'Archive extraction',
      detail:
          'No supported extractor was found. BenchVault needs bsdtar, tar, or 7z to unpack LabArchives .7z backups.',
      status: PreflightStatus.fail,
      nextAction: 'Install or bundle a supported archive extractor.',
    );
  }

  Future<String?> _findArchiveExtractor() async {
    for (final command in ArchiveExtractionGuard.supportedCommands) {
      final found = await _findCommand(command);
      if (found != null) {
        return found;
      }
    }
    return null;
  }

  Future<String?> _findCommand(String command) async {
    if (Platform.isIOS) {
      return null;
    }
    try {
      final result = Platform.isWindows
          ? await Process.run('where', [command])
          : await Process.run('which', [command]);
      if (result.exitCode == 0) {
        return command;
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  PreflightCheck _readOnlyContractPreflight() {
    try {
      LabArchivesClient.assertReadOnlyElnOperation(
        apiClass: 'users',
        method: 'user_access_info',
        paramKeys: const ['login_or_email', 'password'],
      );
      LabArchivesClient.assertReadOnlyElnOperation(
        apiClass: 'notebooks',
        method: 'notebook_backup',
        paramKeys: const ['uid', 'nbid', 'json'],
      );
      final refusedWrite = !LabArchivesClient.isReadOnlyElnOperation(
        'entries',
        'add_entry',
      );
      if (!refusedWrite) {
        throw StateError('Mutable endpoint unexpectedly allowlisted.');
      }
      return const PreflightCheck(
        id: 'read_only_contract',
        title: 'Read-only LabArchives contract',
        detail:
            'Production access is limited to login, user-access lookup, and notebook backup download.',
        status: PreflightStatus.pass,
      );
    } catch (error) {
      return PreflightCheck(
        id: 'read_only_contract',
        title: 'Read-only LabArchives contract',
        detail: 'Read-only guard failed: $error',
        status: PreflightStatus.fail,
        nextAction: 'Stop and review the LabArchives client allowlist.',
      );
    }
  }

  PreflightCheck _openAiPreflight(OpenAiSearchSettings? settings) {
    if (settings?.hasApiKey ?? false) {
      return PreflightCheck(
        id: 'openai_search',
        title: 'Notebook search',
        detail:
            'AI-assisted search is configured with model ${settings!.model}.',
        status: PreflightStatus.pass,
      );
    }
    return const PreflightCheck(
      id: 'openai_search',
      title: 'Notebook search',
      detail:
          'AI-assisted search is not configured. Local search remains available.',
      status: PreflightStatus.info,
    );
  }

  PreflightCheck _schedulePreflight(BackupSchedule schedule) {
    if (schedule.enabled) {
      final next = schedule.nextRunAfter(DateTime.now());
      return PreflightCheck(
        id: 'automatic_backup',
        title: 'Auto backup while app is open',
        detail: 'Next run while app is open: ${next.toLocal()}.',
        status: PreflightStatus.pass,
      );
    }
    return const PreflightCheck(
      id: 'automatic_backup',
      title: 'Auto backup while app is open',
      detail: 'Not enabled. Manual backup is available.',
      status: PreflightStatus.info,
    );
  }

  Future<void> saveOpenAiSearchSettings(OpenAiSearchSettings settings) async {
    final apiKey = settings.apiKey.trim();
    if (apiKey.isEmpty) {
      await _deleteOpenAiApiKeySecrets();
      if (await _aiSearchFile.exists()) {
        await _aiSearchFile.delete();
      }
      await _deleteLegacyOpenAiSearchFile();
      return;
    }
    final model = settings.model.trim().isEmpty
        ? OpenAiSearchSettings.defaultModel
        : settings.model.trim();
    if (_secretStore.isAvailable) {
      await _writeOpenAiApiKeySecret(apiKey);
      await _writeOpenAiMetadata(model);
      return;
    }
    await _writeOpenAiFile(apiKey: apiKey, model: model);
  }

  Future<UserAccessSnapshot> authorizeWithAuthCode(
    LabArchivesSetupInput input,
  ) async {
    final authCode = input.authCode?.trim();
    if (authCode == null || authCode.isEmpty) {
      throw StateError('Enter the LabArchives auth code.');
    }
    final cleanInput = _validatedSetupInput(input);
    final client = LabArchivesClient(
      accessId: cleanInput.accessId,
      accessKey: cleanInput.accessKey,
    );
    final xml = await client.fetchUserAccessInfoXml(
      email: cleanInput.email,
      authCode: authCode,
    );
    final snapshot = _parseUserAccessInfo(xml);
    await _persistSetup(cleanInput, snapshot);
    return snapshot;
  }

  Future<UserAccessSnapshot> authorizeWithBrowser({
    required LabArchivesSetupInput input,
    ProgressCallback? onProgress,
    void Function(String url)? onLoginUrl,
  }) async {
    final cleanInput = _validatedSetupInput(input);
    final client = LabArchivesClient(
      accessId: cleanInput.accessId,
      accessKey: cleanInput.accessKey,
    );
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final callbackPath = newLabArchivesCallbackPath();
    final redirectUri =
        'http://${server.address.host}:${server.port}$callbackPath';
    final loginUrl = client
        .buildUserLoginUri(redirectUri: redirectUri)
        .toString();
    onLoginUrl?.call(loginUrl);
    final opened = await _openExternalUrl(loginUrl);
    onProgress?.call(
      opened
          ? 'Opened LabArchives authorization in the browser.'
          : 'Login URL copied. Paste it into a browser to continue.',
    );

    try {
      final callback =
          await _waitForAuthCallback(
            server,
            expectedPath: callbackPath,
          ).timeout(
            const Duration(minutes: 5),
            onTimeout: () {
              throw TimeoutException('LabArchives authorization timed out.');
            },
          );
      final error = callback['error'];
      if (error != null && error.isNotEmpty) {
        throw StateError('LabArchives authorization returned an error.');
      }
      final authCode = callback['auth_code'];
      if (authCode == null || authCode.isEmpty) {
        throw StateError('LabArchives did not return an auth code.');
      }
      final email = callback['email']?.isNotEmpty == true
          ? callback['email']!
          : cleanInput.email;
      final xml = await client.fetchUserAccessInfoXml(
        email: email,
        authCode: authCode,
      );
      final snapshot = _parseUserAccessInfo(xml);
      await _persistSetup(
        LabArchivesSetupInput(
          email: email,
          accessId: cleanInput.accessId,
          accessKey: cleanInput.accessKey,
          backupRootPath: cleanInput.backupRootPath,
          openAiApiKey: cleanInput.openAiApiKey,
          openAiModel: cleanInput.openAiModel,
        ),
        snapshot,
      );
      return snapshot;
    } finally {
      await server.close(force: true);
    }
  }

  Future<List<NotebookSummary>> loadNotebookSummaries() async {
    if (!await _notebooksFile.exists()) {
      throw StateError(
        'Missing ${_relative(_notebooksFile.path)}. Run scripts/labarchives_auth_flow.py first.',
      );
    }
    final lines = await _notebooksFile.readAsLines();
    if (lines.length <= 1) {
      return const [];
    }
    final notebooks = <NotebookSummary>[];
    for (final line in lines.skip(1)) {
      final columns = line.split('\t');
      if (columns.length < 2) {
        continue;
      }
      notebooks.add(
        NotebookSummary(
          name: columns[0],
          nbid: columns[1],
          isDefault: columns.length > 2 && columns[2].toLowerCase() == 'true',
        ),
      );
    }
    return notebooks;
  }

  Future<List<BackupRecord>> loadBackups() async {
    final records = <BackupRecord>[];
    for (final directory in await _backupSearchDirs()) {
      for (final searchDir in await _backupRecordSearchDirs(directory)) {
        if (!await searchDir.exists()) {
          continue;
        }
        await for (final entity in searchDir.list(
          recursive: true,
          followLinks: false,
        )) {
          if (entity is! File || !entity.path.endsWith('backup_record.json')) {
            continue;
          }
          try {
            final contained = await _existingContainedBackupFile(
              entity,
              directory.absolute,
            );
            if (contained == null) {
              continue;
            }
            final json =
                jsonDecode(await contained.readAsString())
                    as Map<String, Object?>;
            records.add(BackupRecord.fromJson(json));
          } catch (_) {
            continue;
          }
        }
      }
    }
    records.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return records;
  }

  Future<BackupRunManifest?> loadLatestBackupRun() async {
    final runs = <BackupRunManifest>[];
    for (final backupRoot in await _backupSearchDirs()) {
      final runsDir = Directory(_join(backupRoot.path, 'runs'));
      if (!await runsDir.exists()) {
        continue;
      }
      await for (final entity in runsDir.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is! File || !entity.path.endsWith('.json')) {
          continue;
        }
        try {
          final contained = await _existingContainedBackupFile(
            entity,
            backupRoot.absolute,
          );
          if (contained == null) {
            continue;
          }
          final json =
              jsonDecode(await contained.readAsString())
                  as Map<String, Object?>;
          runs.add(BackupRunManifest.fromJson(json));
        } catch (_) {
          continue;
        }
      }
    }
    if (runs.isEmpty) {
      return null;
    }
    runs.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return runs.first;
  }

  Future<RenderNotebook> loadRenderNotebook(BackupRecord record) async {
    final file = await _resolveBackupFile(record.renderPath);
    final json = jsonDecode(await file.readAsString()) as Map<String, Object?>;
    return RenderNotebook.fromJson(json);
  }

  Future<BackupRecord> sealBackupIntegrity(BackupRecord record) async {
    final renderFile = await _resolveBackupFile(record.renderPath);
    final backupRoot = await _backupRootForFile(renderFile);
    final runDir = renderFile.parent;
    final manifestFile = File(_join(runDir.path, 'integrity_manifest.json'));
    final manifestPath = _relativeTo(backupRoot.path, manifestFile.path);
    final sealedRecord = record.copyWith(integrityManifestPath: manifestPath);
    final recordFile = File(_join(runDir.path, 'backup_record.json'));
    await recordFile.writeAsString(
      const JsonEncoder.withIndent('  ').convert(sealedRecord.toJson()),
    );
    await _setOwnerOnlyPermissions(recordFile);

    final manifest = await _buildIntegrityManifest(
      record: sealedRecord,
      runDir: runDir,
      backupRootPath: backupRoot.path,
      manifestPath: manifestPath,
    );
    await manifestFile.writeAsString(
      const JsonEncoder.withIndent('  ').convert(manifest),
    );
    await _setOwnerOnlyPermissions(manifestFile);
    final manifestSha256 = await _sha256File(manifestFile);
    await _appendIntegrityLedger(
      record: sealedRecord,
      manifestPath: manifestPath,
      manifestSha256: manifestSha256,
      manifestBytes: await manifestFile.length(),
    );
    return sealedRecord;
  }

  Future<BackupIntegrityCheck> verifyBackupIntegrity(
    BackupRecord record,
  ) async {
    final manifestPath = record.integrityManifestPath;
    if (manifestPath == null || manifestPath.trim().isEmpty) {
      return BackupIntegrityCheck(
        backupId: record.id,
        checkedAt: DateTime.now().toUtc(),
        hasManifest: false,
        hasLocalSeal: false,
        manifestPath: null,
        checkedFileCount: 0,
        checkedBytes: 0,
      );
    }

    final manifestFile = await _resolveBackupFile(manifestPath);
    if (!await manifestFile.exists()) {
      return BackupIntegrityCheck(
        backupId: record.id,
        checkedAt: DateTime.now().toUtc(),
        hasManifest: false,
        hasLocalSeal: false,
        manifestPath: manifestPath,
        checkedFileCount: 0,
        checkedBytes: 0,
      );
    }

    try {
      final manifestSha256 = await _sha256File(manifestFile);
      final manifest =
          jsonDecode(await manifestFile.readAsString()) as Map<String, Object?>;
      final entries = (manifest['files'] as List<Object?>? ?? const [])
          .cast<Map<String, Object?>>();
      final expectedPaths = <String>{};
      final missingFiles = <String>[];
      final changedFiles = <String>[];
      var checkedBytes = 0;
      for (final entry in entries) {
        final path = entry['path'] as String? ?? '';
        if (path.isEmpty) {
          continue;
        }
        expectedPaths.add(path);
        final file = await _resolveBackupFile(path);
        if (!await file.exists()) {
          missingFiles.add(path);
          continue;
        }
        final expectedSize = entry['bytes'] as int? ?? -1;
        final actualSize = await file.length();
        checkedBytes += actualSize;
        final expectedSha256 = entry['sha256'] as String? ?? '';
        final actualSha256 = await _sha256File(file);
        if (expectedSize != actualSize || expectedSha256 != actualSha256) {
          changedFiles.add(path);
        }
      }

      final renderFile = await _resolveBackupFile(record.renderPath);
      final backupRoot = await _backupRootForFile(renderFile);
      final currentPaths = await _currentProtectedPaths(
        runDir: renderFile.parent,
        backupRootPath: backupRoot.path,
      );
      final extraFiles =
          currentPaths.where((path) => !expectedPaths.contains(path)).toList()
            ..sort();

      final ledgerEntry = await _findIntegrityLedgerEntry(
        backupId: record.id,
        manifestPath: manifestPath,
      );
      final sealedManifestSha256 = ledgerEntry?['manifestSha256'] as String?;
      return BackupIntegrityCheck(
        backupId: record.id,
        checkedAt: DateTime.now().toUtc(),
        hasManifest: true,
        hasLocalSeal: ledgerEntry != null,
        manifestPath: manifestPath,
        manifestSha256: manifestSha256,
        sealedManifestSha256: sealedManifestSha256,
        checkedFileCount: entries.length,
        checkedBytes: checkedBytes,
        missingFiles: missingFiles,
        changedFiles: changedFiles,
        extraFiles: extraFiles,
      );
    } catch (error) {
      return BackupIntegrityCheck(
        backupId: record.id,
        checkedAt: DateTime.now().toUtc(),
        hasManifest: true,
        hasLocalSeal: false,
        manifestPath: manifestPath,
        checkedFileCount: 0,
        checkedBytes: 0,
        error: error.toString(),
      );
    }
  }

  Future<BackupAuditExport> exportAuditSummary(BackupRecord record) async {
    final check = await verifyBackupIntegrity(record);
    final renderFile = await _resolveBackupFile(record.renderPath);
    final runDir = renderFile.parent;
    final backupRoot = await _backupRootForFile(renderFile);
    final auditDir = Directory(_join(runDir.path, 'audit'));
    await _createPrivateDirectory(auditDir, privateRoot: runDir);

    final generatedAt = DateTime.now().toUtc();
    final jsonFile = File(_join(auditDir.path, 'backup_audit_summary.json'));
    final markdownFile = File(_join(auditDir.path, 'backup_audit_summary.md'));
    final csvFile = File(_join(auditDir.path, 'integrity_files.csv'));
    final hashAnchorFile = File(
      _join(auditDir.path, 'external_hash_anchor.txt'),
    );
    final jsonPath = _relativeTo(backupRoot.path, jsonFile.path);
    final markdownPath = _relativeTo(backupRoot.path, markdownFile.path);
    final csvPath = _relativeTo(backupRoot.path, csvFile.path);
    final hashAnchorPath = _relativeTo(backupRoot.path, hashAnchorFile.path);
    final manifestEntries = await _integrityManifestEntries(record);
    final archiveDiagnostics = await _archiveDiagnostics(record);

    final summary = <String, Object?>{
      'version': 1,
      'kind': 'benchvault.backup.audit',
      'generatedAt': generatedAt.toIso8601String(),
      'note':
          'BenchVault audit summaries are local tamper-evidence aids. They do not replace institutional records policy, chain-of-custody review, or legal certification.',
      'backup': record.toJson(),
      'integrityCheck': check.toJson(),
      'archiveDiagnostics': archiveDiagnostics,
      'evidenceWitnessPlan': EvidenceWitnessPlan.futureImplementationPlan()
          .toJson(),
      'exports': {
        'markdownPath': markdownPath,
        'jsonPath': jsonPath,
        'csvPath': csvPath,
        'hashAnchorPath': hashAnchorPath,
      },
      'integrityFiles': manifestEntries,
    };
    await jsonFile.writeAsString(
      const JsonEncoder.withIndent('  ').convert(summary),
    );
    await _setOwnerOnlyPermissions(jsonFile);
    await markdownFile.writeAsString(
      _auditMarkdown(
        record: record,
        check: check,
        generatedAt: generatedAt,
        jsonPath: jsonPath,
        csvPath: csvPath,
        hashAnchorPath: hashAnchorPath,
        manifestEntries: manifestEntries,
        archiveDiagnostics: archiveDiagnostics,
        evidenceWitnessPlan: EvidenceWitnessPlan.futureImplementationPlan(),
      ),
    );
    await _setOwnerOnlyPermissions(markdownFile);
    await csvFile.writeAsString(_auditCsv(manifestEntries));
    await _setOwnerOnlyPermissions(csvFile);
    await hashAnchorFile.writeAsString(
      _externalHashAnchor(
        record: record,
        check: check,
        generatedAt: generatedAt,
        evidenceWitnessPlan: EvidenceWitnessPlan.futureImplementationPlan(),
      ),
    );
    await _setOwnerOnlyPermissions(hashAnchorFile);

    return BackupAuditExport(
      generatedAt: generatedAt,
      markdownPath: markdownPath,
      jsonPath: jsonPath,
      csvPath: csvPath,
      hashAnchorPath: hashAnchorPath,
      integrityCheck: check,
    );
  }

  Future<BackupCertificationEmailDraft> createCertificationEmailDraft(
    BackupRecord record,
  ) async {
    final audit = await exportAuditSummary(record);
    final check = audit.integrityCheck;
    if (!check.isVerified) {
      throw StateError(
        'This backup copy cannot be certified because its local integrity check is not verified: ${check.summary}',
      );
    }
    final subject = 'BenchVault certified backup copy: ${record.notebookName}';
    return BackupCertificationEmailDraft(
      generatedAt: audit.generatedAt,
      subject: subject,
      body: _certificationEmailBody(record: record, audit: audit),
      audit: audit,
    );
  }

  Future<List<Map<String, Object?>>> _integrityManifestEntries(
    BackupRecord record,
  ) async {
    final manifestPath = record.integrityManifestPath;
    if (manifestPath == null || manifestPath.trim().isEmpty) {
      return const [];
    }
    final manifestFile = await _resolveBackupFile(manifestPath);
    if (!await manifestFile.exists()) {
      return const [];
    }
    final manifest =
        jsonDecode(await manifestFile.readAsString()) as Map<String, Object?>;
    return (manifest['files'] as List<Object?>? ?? const [])
        .whereType<Map<String, Object?>>()
        .toList();
  }

  Future<Map<String, Object?>> _archiveDiagnostics(BackupRecord record) async {
    final notebook = await loadRenderNotebook(record);
    final nodes = notebook.nodes;
    final parts = nodes.expand((node) => node.parts).toList();
    final attachmentParts = parts
        .where((part) => part.attachmentName != null)
        .toList();
    final kindCounts = <String, int>{};
    for (final part in parts) {
      final key = part.kindLabel.trim().isEmpty
          ? 'type ${part.kindCode}'
          : part.kindLabel.trim();
      kindCounts[key] = (kindCounts[key] ?? 0) + 1;
    }
    final verification = record.contentVerification;
    return {
      'version': 1,
      'sourceLayout': notebook.sourceLayout,
      'nodeCount': nodes.length,
      'pageCount': nodes.where((node) => node.isPage).length,
      'folderCount': nodes.where((node) => !node.isPage).length,
      'partCount': parts.length,
      'commentCount': parts.fold<int>(
        0,
        (total, part) => total + part.comments.length,
      ),
      'attachmentCount': attachmentParts.length,
      'attachmentOriginalPathCount': attachmentParts
          .where((part) => part.attachmentOriginalPath != null)
          .length,
      'attachmentThumbnailCount': attachmentParts
          .where((part) => part.attachmentThumbnailPath != null)
          .length,
      'attachmentVersionCount': attachmentParts
          .where((part) => part.attachmentVersion != null)
          .length,
      'attachmentOriginalVersionCount': attachmentParts
          .where((part) => part.attachmentOriginalVersion != null)
          .length,
      'verifiedOriginalAttachmentCount':
          verification?.verifiedOriginalAttachmentCount,
      'expectedOriginalAttachmentCount':
          verification?.expectedOriginalAttachmentCount,
      'partKindCounts': kindCounts,
    };
  }

  String _auditMarkdown({
    required BackupRecord record,
    required BackupIntegrityCheck check,
    required DateTime generatedAt,
    required String jsonPath,
    required String csvPath,
    required String hashAnchorPath,
    required List<Map<String, Object?>> manifestEntries,
    required Map<String, Object?> archiveDiagnostics,
    required EvidenceWitnessPlan evidenceWitnessPlan,
  }) {
    final buffer = StringBuffer()
      ..writeln('# BenchVault Backup Audit Summary')
      ..writeln()
      ..writeln('- Notebook: `${record.notebookName}`')
      ..writeln('- Backup ID: `${record.id}`')
      ..writeln('- Backup created: `${record.createdAt.toIso8601String()}`')
      ..writeln('- Audit generated: `${generatedAt.toIso8601String()}`')
      ..writeln('- Integrity status: `${check.statusTitle}`')
      ..writeln('- Integrity summary: ${check.summary}')
      ..writeln('- Faithful archive: `${record.archivePath}`')
      ..writeln('- Viewer JSON: `${record.renderPath}`');
    if (record.readablePath != null) {
      buffer.writeln('- Readable copy: `${record.readablePath}`');
    }
    if (record.searchIndexPath != null) {
      buffer.writeln('- Search index: `${record.searchIndexPath}`');
    }
    if (record.integrityManifestPath != null) {
      buffer.writeln('- Integrity manifest: `${record.integrityManifestPath}`');
    }
    buffer
      ..writeln('- Machine-readable JSON: `$jsonPath`')
      ..writeln('- Integrity file CSV: `$csvPath`')
      ..writeln('- External hash anchor: `$hashAnchorPath`')
      ..writeln('- External witness status: `${evidenceWitnessPlan.status}`')
      ..writeln()
      ..writeln('## Original Attachment Verification');
    final verification = record.contentVerification;
    if (verification == null) {
      buffer.writeln(
        'This backup record does not include original attachment verification metadata.',
      );
    } else {
      buffer
        ..writeln('- Summary: `${verification.summary}`')
        ..writeln('- Complete: `${verification.isComplete}`')
        ..writeln(
          '- Expected originals: `${verification.expectedOriginalAttachmentCount}`',
        )
        ..writeln(
          '- Verified originals: `${verification.verifiedOriginalAttachmentCount}`',
        )
        ..writeln(
          '- Expected original bytes: `${verification.expectedOriginalAttachmentBytes}`',
        )
        ..writeln(
          '- Verified original bytes: `${verification.verifiedOriginalAttachmentBytes}`',
        );
    }
    buffer
      ..writeln()
      ..writeln('## Archive Diagnostics')
      ..writeln()
      ..writeln(
        'These diagnostics describe the backed-up archive structure for support and review. They do not expose raw SQL tables in the normal viewer.',
      )
      ..writeln()
      ..writeln('- Source layout: `${archiveDiagnostics['sourceLayout']}`')
      ..writeln('- Pages: `${archiveDiagnostics['pageCount']}`')
      ..writeln('- Tree nodes: `${archiveDiagnostics['nodeCount']}`')
      ..writeln('- Entry parts: `${archiveDiagnostics['partCount']}`')
      ..writeln('- Comments: `${archiveDiagnostics['commentCount']}`')
      ..writeln('- Attachments: `${archiveDiagnostics['attachmentCount']}`')
      ..writeln(
        '- Attachment thumbnails: `${archiveDiagnostics['attachmentThumbnailCount']}`',
      )
      ..writeln(
        '- Attachment originals with version metadata: `${archiveDiagnostics['attachmentVersionCount']}`',
      )
      ..writeln()
      ..writeln('### Part Types')
      ..writeln();
    final rawKindCounts = archiveDiagnostics['partKindCounts'];
    final kindEntries = rawKindCounts is Map
        ? rawKindCounts.entries.toList()
        : const <MapEntry<Object?, Object?>>[];
    if (kindEntries.isEmpty) {
      buffer.writeln('None.');
    } else {
      for (final entry in kindEntries) {
        buffer.writeln('- `${entry.key}`: `${entry.value}`');
      }
    }
    buffer
      ..writeln()
      ..writeln('## Integrity Check')
      ..writeln()
      ..writeln('- Manifest present: `${check.hasManifest}`')
      ..writeln('- Local seal present: `${check.hasLocalSeal}`')
      ..writeln('- Manifest matches local seal: `${check.manifestMatchesSeal}`')
      ..writeln('- Checked files: `${check.checkedFileCount}`')
      ..writeln('- Checked bytes: `${check.checkedBytes}`');
    if (check.manifestSha256 != null) {
      buffer.writeln('- Manifest SHA-256: `${check.manifestSha256}`');
    }
    if (check.sealedManifestSha256 != null) {
      buffer.writeln(
        '- Sealed manifest SHA-256: `${check.sealedManifestSha256}`',
      );
    }
    _auditPathSection(buffer, 'Changed files', check.changedFiles);
    _auditPathSection(buffer, 'Missing files', check.missingFiles);
    _auditPathSection(buffer, 'Unexpected files', check.extraFiles);
    buffer
      ..writeln()
      ..writeln('## Future Evidence Witness Routes')
      ..writeln()
      ..writeln(evidenceWitnessPlan.note)
      ..writeln();
    for (final route in evidenceWitnessPlan.routes) {
      buffer
        ..writeln('- `${route.route.label}`: ${route.implementationNote}')
        ..writeln('  Payload: `${route.payload.label}`')
        ..writeln('  Control: ${route.controlRequirement}');
    }
    buffer
      ..writeln()
      ..writeln('## Protected Files')
      ..writeln()
      ..writeln(
        'Protected files listed in the CSV are the files hashed by the integrity manifest at backup time.',
      )
      ..writeln()
      ..writeln('## Important Limit')
      ..writeln()
      ..writeln(
        'This audit summary is local tamper-evidence, not true immutability or legal certification by itself.',
      );
    return buffer.toString();
  }

  void _auditPathSection(
    StringBuffer buffer,
    String title,
    List<String> paths,
  ) {
    buffer
      ..writeln()
      ..writeln('### $title')
      ..writeln();
    if (paths.isEmpty) {
      buffer.writeln('None.');
      return;
    }
    for (final path in paths) {
      buffer.writeln('- `$path`');
    }
  }

  String _auditCsv(List<Map<String, Object?>> entries) {
    final buffer = StringBuffer()..writeln('path,bytes,sha256,modifiedAt');
    for (final entry in entries) {
      buffer.writeln(
        [
          entry['path'] ?? '',
          entry['bytes'] ?? '',
          entry['sha256'] ?? '',
          entry['modifiedAt'] ?? '',
        ].map((value) => _csv(value.toString())).join(','),
      );
    }
    return buffer.toString();
  }

  String _externalHashAnchor({
    required BackupRecord record,
    required BackupIntegrityCheck check,
    required DateTime generatedAt,
    required EvidenceWitnessPlan evidenceWitnessPlan,
  }) {
    final buffer = StringBuffer()
      ..writeln('BenchVault external hash anchor')
      ..writeln('Generated at: ${generatedAt.toIso8601String()}')
      ..writeln('Notebook: ${record.notebookName}')
      ..writeln('Backup ID: ${record.id}')
      ..writeln('Backup created: ${record.createdAt.toIso8601String()}')
      ..writeln('Integrity status: ${check.statusTitle}')
      ..writeln('Integrity manifest: ${check.manifestPath ?? 'missing'}')
      ..writeln('Manifest SHA-256: ${check.manifestSha256 ?? 'unavailable'}')
      ..writeln(
        'Sealed manifest SHA-256: ${check.sealedManifestSha256 ?? 'unavailable'}',
      )
      ..writeln('External witness status: ${evidenceWitnessPlan.status}')
      ..writeln()
      ..writeln(
        'Future witness routes include institution-owned mailbox, trusted timestamp authority, institution API, immutable file-server drop, object-lock storage, retention library, append-only transparency log, or write-once media. Store this text or just the manifest SHA-256 in a location the notebook owner cannot rewrite to strengthen later originality review.',
      );
    return buffer.toString();
  }

  String _certificationEmailBody({
    required BackupRecord record,
    required BackupAuditExport audit,
  }) {
    final check = audit.integrityCheck;
    final buffer = StringBuffer()
      ..writeln('BenchVault certified backup copy witness')
      ..writeln()
      ..writeln(
        'I am sending this backup fingerprint so this email can serve as an independent witness record for the sealed local backup copy below.',
      )
      ..writeln()
      ..writeln('Scope')
      ..writeln(
        '- This certifies the local BenchVault backup copy listed in this email.',
      )
      ..writeln(
        '- It does not certify the live LabArchives notebook or any later online edits.',
      )
      ..writeln(
        '- This email includes fingerprints and metadata only; it does not include notebook contents, attachments, credentials, or local absolute paths.',
      )
      ..writeln()
      ..writeln('Certified backup copy')
      ..writeln('- Notebook: ${record.notebookName}')
      ..writeln('- Backup ID: ${record.id}')
      ..writeln('- Backup created: ${record.createdAt.toIso8601String()}')
      ..writeln(
        '- Certification email generated: ${audit.generatedAt.toIso8601String()}',
      )
      ..writeln('- Integrity status: ${check.statusTitle}')
      ..writeln('- Integrity summary: ${check.summary}')
      ..writeln('- Protected files checked: ${check.checkedFileCount}')
      ..writeln('- Protected bytes checked: ${check.checkedBytes}')
      ..writeln('- Integrity manifest: ${check.manifestPath ?? 'missing'}')
      ..writeln('- Manifest SHA-256: ${check.manifestSha256 ?? 'unavailable'}')
      ..writeln(
        '- Sealed manifest SHA-256: ${check.sealedManifestSha256 ?? 'unavailable'}',
      )
      ..writeln()
      ..writeln('Audit files saved under the selected BenchVault backup folder')
      ..writeln('- Markdown summary: ${audit.markdownPath}')
      ..writeln('- JSON summary: ${audit.jsonPath}')
      ..writeln('- Integrity CSV: ${audit.csvPath}')
      ..writeln('- Hash anchor: ${audit.hashAnchorPath}')
      ..writeln()
      ..writeln(
        'Please keep this email if you are willing to act as a witness that this backup-copy fingerprint existed when your mail system received it.',
      );
    return buffer.toString();
  }

  Future<BackupRecord> ensureReadableCopy(BackupRecord record) async {
    final existingMarkdown = record.readablePath == null
        ? null
        : await _resolveBackupFile(record.readablePath!);
    final existingIndex = record.searchIndexPath == null
        ? null
        : await _resolveBackupFile(record.searchIndexPath!);
    if (existingMarkdown != null &&
        existingIndex != null &&
        await existingMarkdown.exists() &&
        await existingIndex.exists()) {
      return record;
    }

    final renderFile = await _resolveBackupFile(record.renderPath);
    final notebook = await loadRenderNotebook(record);
    final backupRoot = await _backupRootForFile(renderFile);
    final artifacts = await ReadableNotebookExporter().write(
      record: record,
      notebook: notebook,
      runDir: renderFile.parent,
      backupRootPath: backupRoot.path,
    );
    await _hardenPrivateTree(
      Directory(_join(renderFile.parent.path, 'readable')),
    );
    final updated = record.copyWith(
      readablePath: artifacts.markdownPath,
      searchIndexPath: artifacts.searchIndexPath,
    );
    final recordFile = File(
      _join(renderFile.parent.path, 'backup_record.json'),
    );
    if (await recordFile.exists()) {
      await recordFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert(updated.toJson()),
      );
      await _setOwnerOnlyPermissions(recordFile);
    }
    return updated;
  }

  Future<List<NotebookSearchChunk>> loadSearchChunks(
    BackupRecord record,
  ) async {
    final readableRecord = await ensureReadableCopy(record);
    final indexPath = readableRecord.searchIndexPath;
    if (indexPath == null || indexPath.isEmpty) {
      return const [];
    }
    final file = await _resolveBackupFile(indexPath);
    if (!await file.exists()) {
      return const [];
    }
    final chunks = <NotebookSearchChunk>[];
    for (final line in await file.readAsLines()) {
      if (line.trim().isEmpty) {
        continue;
      }
      final json = jsonDecode(line) as Map<String, Object?>;
      chunks.add(NotebookSearchChunk.fromJson(json));
    }
    return chunks;
  }

  Future<List<NotebookSearchChunk>> loadAllSearchChunks() async {
    final records = await loadBackups();
    final chunks = <NotebookSearchChunk>[];
    for (final record in records) {
      try {
        chunks.addAll(await loadSearchChunks(record));
      } catch (_) {
        continue;
      }
    }
    return chunks;
  }

  Future<File> restoreAttachment({
    required BackupRecord record,
    required RenderPart part,
    required Directory destination,
  }) async {
    if (!part.isAttachment) {
      throw StateError('Selected entry part is not an attachment.');
    }
    final source = await _resolveOriginalAttachment(record, part);
    if (source == null || !await source.exists()) {
      throw StateError(
        'Original attachment file is not available in this local backup.',
      );
    }
    await destination.create(recursive: true);
    final fileName = _safeAttachmentFileName(
      part.attachmentName ?? source.uri.pathSegments.last,
    );
    final output = await _uniqueDestinationFile(destination, fileName);
    final restored = await source.copy(output.path);
    final expectedSize = part.attachmentSize;
    if (expectedSize != null && await restored.length() != expectedSize) {
      await restored.delete();
      throw StateError(
        'Restored attachment size did not match the backup metadata.',
      );
    }
    return restored;
  }

  Future<File?> resolveOriginalAttachmentFile({
    required BackupRecord record,
    required RenderPart part,
  }) {
    return _resolveOriginalAttachment(record, part);
  }

  Future<File?> resolveAttachmentThumbnailFile({
    required BackupRecord record,
    required RenderPart part,
  }) async {
    final thumbnailPath = part.attachmentThumbnailPath;
    if (thumbnailPath == null || thumbnailPath.trim().isEmpty) {
      return null;
    }
    final file = await _resolveBackupFile(thumbnailPath);
    return await file.exists() ? file : null;
  }

  Future<String?> loadAttachmentTextPreview({
    required BackupRecord record,
    required RenderPart part,
    int maxBytes = 65536,
  }) async {
    final source = await _resolveOriginalAttachment(record, part);
    if (source == null || !await source.exists()) {
      return null;
    }
    final length = await source.length();
    final previewEnd = length < maxBytes ? length : maxBytes;
    final bytes = <int>[];
    await for (final chunk in source.openRead(0, previewEnd)) {
      bytes.addAll(chunk);
    }
    if (bytes.contains(0)) {
      return null;
    }
    final decoded = utf8.decode(bytes, allowMalformed: true);
    return length > maxBytes ? '$decoded\n\n[Preview truncated]' : decoded;
  }

  Future<Uint8List?> loadAttachmentBytesPreview({
    required BackupRecord record,
    required RenderPart part,
    int maxBytes = 2 * 1024 * 1024,
  }) async {
    final source = await _resolveOriginalAttachment(record, part);
    if (source == null || !await source.exists()) {
      return null;
    }
    final length = await source.length();
    final previewEnd = length < maxBytes ? length : maxBytes;
    final bytes = <int>[];
    await for (final chunk in source.openRead(0, previewEnd)) {
      bytes.addAll(chunk);
    }
    return Uint8List.fromList(bytes);
  }

  Future<File?> resolveGeneratedAttachmentPreviewFile({
    required BackupRecord record,
    required RenderPart part,
    int size = 900,
  }) async {
    if (!Platform.isMacOS) {
      return null;
    }
    final source = await _resolveOriginalAttachment(record, part);
    if (source == null || !await source.exists()) {
      return null;
    }
    final length = await source.length();
    final modified = await source.lastModified();
    final key = sha256
        .convert(
          utf8.encode(
            '${source.path}|$length|${modified.microsecondsSinceEpoch}|$size',
          ),
        )
        .toString()
        .substring(0, 24);
    final cacheDir = Directory(_join(credentialsDir.path, 'preview_cache'));
    await cacheDir.create(recursive: true);
    final cached = File(_join(cacheDir.path, '$key.png'));
    if (await cached.exists()) {
      return cached;
    }
    final before = DateTime.now().subtract(const Duration(seconds: 2));
    final result = await Process.run('/usr/bin/qlmanage', [
      '-t',
      '-s',
      size.toString(),
      '-o',
      cacheDir.path,
      source.path,
    ]);
    if (result.exitCode != 0) {
      return null;
    }
    final candidates = <File>[];
    await for (final entity in cacheDir.list()) {
      if (entity is! File || !entity.path.toLowerCase().endsWith('.png')) {
        continue;
      }
      if (entity.path == cached.path) {
        continue;
      }
      final modifiedAt = await entity.lastModified();
      if (modifiedAt.isAfter(before)) {
        candidates.add(entity);
      }
    }
    candidates.sort(
      (left, right) =>
          right.lastModifiedSync().compareTo(left.lastModifiedSync()),
    );
    if (candidates.isEmpty) {
      return null;
    }
    await candidates.first.rename(cached.path);
    return cached;
  }

  Future<String?> loadAttachmentStructuredPreview({
    required BackupRecord record,
    required RenderPart part,
  }) async {
    final source = await _resolveOriginalAttachment(record, part);
    if (source == null || !await source.exists()) {
      return null;
    }
    final extension = attachmentExtension(part.attachmentName);
    final length = await source.length();
    final lines = <String>[
      'Local preview summary',
      'File: ${part.attachmentName ?? source.uri.pathSegments.last}',
      'Size: ${_formatBytes(length)}',
      if (part.attachmentContentType != null &&
          part.attachmentContentType!.trim().isNotEmpty)
        'Type: ${part.attachmentContentType}',
    ];
    final lower = extension.toLowerCase();
    final contentType = (part.attachmentContentType ?? '').toLowerCase();
    if (_browserImagePreviewExtensions.contains(lower) ||
        contentType.startsWith('image/') &&
            lower != '.svg' &&
            lower != '.tif' &&
            lower != '.tiff') {
      lines.addAll(await _browserImagePreviewLines(source, lower));
    } else if (lower == '.pdf') {
      lines.addAll(await _pdfPreviewLines(source));
    } else if (_officePreviewExtensions.contains(lower)) {
      lines.addAll(await _officePreviewLines(source, lower));
    } else if (_archivePreviewExtensions.contains(lower)) {
      lines.addAll(await _archivePreviewLines(source, lower));
    } else if (lower == '.tif' || lower == '.tiff') {
      lines.addAll(await _tiffPreviewLines(source));
    } else if (lower == '.ab1') {
      lines.addAll(await _ab1PreviewLines(source));
    } else if (_molecularBinaryPreviewExtensions.contains(lower)) {
      lines.addAll(_molecularBinaryPreviewLines(lower));
    } else if (_chemicalBinaryPreviewExtensions.contains(lower)) {
      lines.addAll(_chemicalBinaryPreviewLines(lower));
    } else if (_mediaPreviewExtensions.contains(lower) ||
        (part.attachmentContentType ?? '').startsWith('audio/') ||
        (part.attachmentContentType ?? '').startsWith('video/')) {
      lines.addAll(await _mediaPreviewLines(source, lower));
    } else {
      lines.add(
        'BenchVault preserved this original file. Use Copy Original to inspect it in the appropriate local application.',
      );
    }
    return lines.join('\n');
  }

  Future<List<String>> _browserImagePreviewLines(
    File file,
    String extension,
  ) async {
    final bytes = await _readPrefix(file, 128 * 1024);
    final type = _browserImageType(bytes, extension);
    final dimensions = _browserImageDimensions(bytes, type);
    final label = type == null ? 'browser image' : '$type image';
    return [
      'Preview: $label',
      if (dimensions != null) 'Image size: ${dimensions.$1} x ${dimensions.$2}',
      if (type != null)
        'Image header: recognized locally'
      else
        'Image header was not recognized locally. Copy Original to inspect it in an image viewer.',
      'BenchVault previews browser-native images inline. If the system image decoder cannot render this exact file, the original file is still preserved.',
    ];
  }

  Future<List<String>> _pdfPreviewLines(File file) async {
    final bytes = await _readPrefix(file, 2 * 1024 * 1024);
    final text = latin1.decode(bytes, allowInvalid: true);
    final versionMatch = RegExp(r'%PDF-([0-9.]+)').firstMatch(text);
    final pageCount = RegExp(r'/Type\s*/Page\b').allMatches(text).length;
    final titleMatch = RegExp(r'/Title\s*\(([^)]{1,160})\)').firstMatch(text);
    return [
      'Preview: PDF document',
      if (versionMatch != null) 'PDF version: ${versionMatch.group(1)}',
      if (pageCount > 0) 'Estimated pages found locally: $pageCount',
      if (titleMatch != null) 'Title: ${_cleanPdfString(titleMatch.group(1)!)}',
      'BenchVault can show a local thumbnail on macOS when Quick Look can render this PDF.',
    ];
  }

  Future<List<String>> _officePreviewLines(File file, String extension) async {
    if (_openXmlExtensions.contains(extension)) {
      final entries = await _zipEntries(file);
      if (entries.isEmpty) {
        return [
          'Preview: Office Open XML document',
          'No package table was readable locally. Copy Original to inspect it in Office or a compatible app.',
        ];
      }
      final names = entries.map((entry) => entry.name).toList();
      final worksheetCount = names
          .where(
            (name) => RegExp(r'^xl/worksheets/sheet\d+\.xml$').hasMatch(name),
          )
          .length;
      final slideCount = names
          .where((name) => RegExp(r'^ppt/slides/slide\d+\.xml$').hasMatch(name))
          .length;
      final imageCount = names.where((name) => name.contains('/media/')).length;
      return [
        'Preview: Office Open XML package',
        'Package files: ${entries.length}',
        if (names.contains('word/document.xml')) 'Word document body found',
        if (worksheetCount > 0) 'Worksheets: $worksheetCount',
        if (slideCount > 0) 'Slides: $slideCount',
        if (imageCount > 0) 'Embedded media files: $imageCount',
        ..._previewEntryNames(entries),
      ];
    }
    final bytes = await _readPrefix(file, 16);
    final ole =
        bytes.length >= 8 &&
        bytes[0] == 0xd0 &&
        bytes[1] == 0xcf &&
        bytes[2] == 0x11 &&
        bytes[3] == 0xe0;
    return [
      'Preview: legacy Microsoft Office document',
      if (ole) 'Compound document header found',
      'LabArchives can view this family through Office for the Web. BenchVault preserved the original and can show a macOS Quick Look thumbnail when available.',
    ];
  }

  Future<List<String>> _archivePreviewLines(File file, String extension) async {
    if (extension == '.zip') {
      final entries = await _zipEntries(file);
      if (entries.isEmpty) {
        return [
          'Preview: ZIP archive',
          'No ZIP file table was readable locally. Copy Original to inspect it in an archive tool.',
        ];
      }
      final totalBytes = entries.fold<int>(
        0,
        (sum, entry) => sum + entry.uncompressedSize,
      );
      return [
        'Preview: ZIP archive',
        'Files listed locally: ${entries.length}',
        'Expanded size reported by archive: ${_formatBytes(totalBytes)}',
        ..._previewEntryNames(entries),
      ];
    }
    if (extension == '.tar') {
      final names = await _tarEntryNames(file);
      return [
        'Preview: TAR archive',
        if (names.isEmpty)
          'No TAR file names were readable in the preview window.'
        else
          'Files listed locally: ${names.length}',
        ...names.take(12).map((name) => ' - $name'),
      ];
    }
    return [
      'Preview: compressed archive or package',
      'BenchVault preserved the original package. Copy Original to inspect it in an archive tool.',
    ];
  }

  Future<List<String>> _tiffPreviewLines(File file) async {
    final dimensions = await _tiffDimensions(file);
    return [
      'Preview: TIFF image',
      if (dimensions != null) 'Image size: ${dimensions.$1} x ${dimensions.$2}',
      'BenchVault can show a local thumbnail on macOS when Quick Look can render this TIFF.',
    ];
  }

  Future<List<String>> _ab1PreviewLines(File file) async {
    final bytes = await _readPrefix(file, 256 * 1024);
    final text = latin1.decode(bytes, allowInvalid: true);
    final tags = <String>[
      if (text.contains('PBAS')) 'base calls',
      if (text.contains('PLOC')) 'peak locations',
      if (text.contains('DATA')) 'trace data',
      if (text.contains('SMPL')) 'sample name',
      if (text.contains('MCHN')) 'instrument metadata',
    ];
    return [
      'Preview: Sanger trace file',
      if (text.startsWith('ABIF')) 'ABIF header found',
      if (tags.isNotEmpty) 'Detected sections: ${tags.join(', ')}',
      'BenchVault preserves the original .ab1 trace for SeqTrace, SnapGene, Geneious, or compatible tools.',
    ];
  }

  List<String> _molecularBinaryPreviewLines(String extension) {
    return [
      'Preview: molecular biology project file',
      'Recognized format: ${extension.toUpperCase().replaceFirst('.', '')}',
      'BenchVault preserves this file for SnapGene, Geneious, or compatible sequence tools.',
    ];
  }

  List<String> _chemicalBinaryPreviewLines(String extension) {
    return [
      'Preview: chemical drawing or structure file',
      'Recognized format: ${extension.toUpperCase().replaceFirst('.', '')}',
      'BenchVault preserves this file for ChemDraw, chemistry viewers, or compatible structure tools.',
    ];
  }

  Future<List<String>> _mediaPreviewLines(File file, String extension) async {
    final bytes = await _readPrefix(file, 64);
    if (bytes.length >= 28 &&
        latin1.decode(bytes.take(4).toList(), allowInvalid: true) == 'RIFF' &&
        latin1.decode(bytes.skip(8).take(4).toList(), allowInvalid: true) ==
            'WAVE') {
      final data = ByteData.sublistView(Uint8List.fromList(bytes));
      final channels = data.getUint16(22, Endian.little);
      final sampleRate = data.getUint32(24, Endian.little);
      return [
        'Preview: WAV audio',
        'Channels: $channels',
        'Sample rate: $sampleRate Hz',
      ];
    }
    final prefix = latin1.decode(bytes, allowInvalid: true);
    if (prefix.contains('ftyp')) {
      return [
        'Preview: MP4/QuickTime-family media',
        'Container brand marker found',
        'BenchVault can show a local thumbnail on macOS when Quick Look can render this media file.',
      ];
    }
    return [
      'Preview: media file',
      if (extension.isNotEmpty)
        'Recognized extension: ${extension.toUpperCase().replaceFirst('.', '')}',
      'BenchVault preserves the original file and can show a macOS Quick Look thumbnail when available.',
    ];
  }

  List<String> _previewEntryNames(List<_ZipEntry> entries) {
    final shown = entries.take(12).map((entry) {
      final size = entry.uncompressedSize > 0
          ? ' (${_formatBytes(entry.uncompressedSize)})'
          : '';
      return ' - ${entry.name}$size';
    }).toList();
    if (entries.length > shown.length) {
      shown.add(' - ... ${entries.length - shown.length} more');
    }
    return shown;
  }

  Future<List<int>> _readPrefix(File file, int maxBytes) async {
    final length = await file.length();
    final end = length < maxBytes ? length : maxBytes;
    final bytes = <int>[];
    await for (final chunk in file.openRead(0, end)) {
      bytes.addAll(chunk);
    }
    return bytes;
  }

  String? _browserImageType(List<int> bytes, String extension) {
    if (_startsWith(bytes, const [0x89, 0x50, 0x4e, 0x47])) {
      return 'PNG';
    }
    if (_startsWith(bytes, const [0xff, 0xd8])) {
      return 'JPEG';
    }
    if (_startsWith(bytes, 'GIF87a'.codeUnits) ||
        _startsWith(bytes, 'GIF89a'.codeUnits)) {
      return 'GIF';
    }
    if (_startsWith(bytes, 'RIFF'.codeUnits) &&
        bytes.length >= 12 &&
        latin1.decode(bytes.sublist(8, 12), allowInvalid: true) == 'WEBP') {
      return 'WebP';
    }
    if (_startsWith(bytes, 'BM'.codeUnits)) {
      return 'BMP';
    }
    if (_browserImagePreviewExtensions.contains(extension)) {
      return extension.toUpperCase().replaceFirst('.', '');
    }
    return null;
  }

  (int, int)? _browserImageDimensions(List<int> bytes, String? type) {
    if (type == null) {
      return null;
    }
    final data = ByteData.sublistView(Uint8List.fromList(bytes));
    switch (type) {
      case 'PNG':
        if (bytes.length >= 24 &&
            latin1.decode(bytes.sublist(12, 16), allowInvalid: true) ==
                'IHDR') {
          return (
            data.getUint32(16, Endian.big),
            data.getUint32(20, Endian.big),
          );
        }
      case 'JPEG':
        return _jpegDimensions(bytes);
      case 'GIF':
        if (bytes.length >= 10) {
          return (
            data.getUint16(6, Endian.little),
            data.getUint16(8, Endian.little),
          );
        }
      case 'WebP':
        return _webpDimensions(bytes);
      case 'BMP':
        if (bytes.length >= 26) {
          final width = data.getInt32(18, Endian.little).abs();
          final height = data.getInt32(22, Endian.little).abs();
          if (width > 0 && height > 0) {
            return (width, height);
          }
        }
    }
    return null;
  }

  (int, int)? _jpegDimensions(List<int> bytes) {
    if (!_startsWith(bytes, const [0xff, 0xd8])) {
      return null;
    }
    var offset = 2;
    while (offset + 9 < bytes.length) {
      if (bytes[offset] != 0xff) {
        offset += 1;
        continue;
      }
      while (offset < bytes.length && bytes[offset] == 0xff) {
        offset += 1;
      }
      if (offset >= bytes.length) {
        return null;
      }
      final marker = bytes[offset];
      offset += 1;
      if (marker == 0xd9 || marker == 0xda) {
        return null;
      }
      if (offset + 2 > bytes.length) {
        return null;
      }
      final length = bytes[offset] << 8 | bytes[offset + 1];
      if (length < 2 || offset + length > bytes.length) {
        return null;
      }
      final isStartOfFrame =
          marker >= 0xc0 &&
          marker <= 0xcf &&
          marker != 0xc4 &&
          marker != 0xc8 &&
          marker != 0xcc;
      if (isStartOfFrame && offset + 8 < bytes.length) {
        final height = bytes[offset + 3] << 8 | bytes[offset + 4];
        final width = bytes[offset + 5] << 8 | bytes[offset + 6];
        if (width > 0 && height > 0) {
          return (width, height);
        }
      }
      offset += length;
    }
    return null;
  }

  (int, int)? _webpDimensions(List<int> bytes) {
    if (bytes.length < 30 ||
        !_startsWith(bytes, 'RIFF'.codeUnits) ||
        latin1.decode(bytes.sublist(8, 12), allowInvalid: true) != 'WEBP') {
      return null;
    }
    final chunk = latin1.decode(bytes.sublist(12, 16), allowInvalid: true);
    if (chunk == 'VP8X' && bytes.length >= 30) {
      final width = 1 + bytes[24] + (bytes[25] << 8) + (bytes[26] << 16);
      final height = 1 + bytes[27] + (bytes[28] << 8) + (bytes[29] << 16);
      return (width, height);
    }
    if (chunk == 'VP8L' && bytes.length >= 25 && bytes[20] == 0x2f) {
      final b1 = bytes[21];
      final b2 = bytes[22];
      final b3 = bytes[23];
      final b4 = bytes[24];
      final width = 1 + (((b2 & 0x3f) << 8) | b1);
      final height = 1 + (((b4 & 0x0f) << 10) | (b3 << 2) | (b2 >> 6));
      return (width, height);
    }
    return null;
  }

  bool _startsWith(List<int> bytes, List<int> prefix) {
    if (bytes.length < prefix.length) {
      return false;
    }
    for (var index = 0; index < prefix.length; index++) {
      if (bytes[index] != prefix[index]) {
        return false;
      }
    }
    return true;
  }

  Future<List<int>> _readTail(File file, int maxBytes) async {
    final length = await file.length();
    final start = length > maxBytes ? length - maxBytes : 0;
    final bytes = <int>[];
    await for (final chunk in file.openRead(start, length)) {
      bytes.addAll(chunk);
    }
    return bytes;
  }

  Future<List<_ZipEntry>> _zipEntries(File file) async {
    final length = await file.length();
    if (length < 22) {
      return const [];
    }
    final tail = await _readTail(file, 1024 * 1024);
    final tailData = ByteData.sublistView(Uint8List.fromList(tail));
    var eocd = -1;
    for (var offset = tail.length - 22; offset >= 0; offset--) {
      if (tailData.getUint32(offset, Endian.little) == 0x06054b50) {
        eocd = offset;
        break;
      }
    }
    if (eocd < 0 || eocd + 22 > tail.length) {
      return const [];
    }
    final centralDirectorySize = tailData.getUint32(eocd + 12, Endian.little);
    final centralDirectoryOffset = tailData.getUint32(eocd + 16, Endian.little);
    if (centralDirectorySize <= 0 ||
        centralDirectoryOffset < 0 ||
        centralDirectoryOffset + centralDirectorySize > length) {
      return const [];
    }
    final bytes = <int>[];
    await for (final chunk in file.openRead(
      centralDirectoryOffset,
      centralDirectoryOffset + centralDirectorySize,
    )) {
      bytes.addAll(chunk);
    }
    final data = ByteData.sublistView(Uint8List.fromList(bytes));
    final entries = <_ZipEntry>[];
    var offset = 0;
    while (offset + 46 <= bytes.length &&
        data.getUint32(offset, Endian.little) == 0x02014b50) {
      final method = data.getUint16(offset + 10, Endian.little);
      final compressedSize = data.getUint32(offset + 20, Endian.little);
      final uncompressedSize = data.getUint32(offset + 24, Endian.little);
      final nameLength = data.getUint16(offset + 28, Endian.little);
      final extraLength = data.getUint16(offset + 30, Endian.little);
      final commentLength = data.getUint16(offset + 32, Endian.little);
      final nameStart = offset + 46;
      final nameEnd = nameStart + nameLength;
      if (nameEnd > bytes.length) {
        break;
      }
      final name = utf8.decode(
        bytes.sublist(nameStart, nameEnd),
        allowMalformed: true,
      );
      if (name.isNotEmpty && !name.endsWith('/')) {
        entries.add(
          _ZipEntry(
            name: name,
            compressedSize: compressedSize,
            uncompressedSize: uncompressedSize,
            compressionMethod: method,
          ),
        );
      }
      offset = nameEnd + extraLength + commentLength;
    }
    return entries;
  }

  Future<List<String>> _tarEntryNames(File file) async {
    final bytes = await _readPrefix(file, 512 * 200);
    final names = <String>[];
    for (var offset = 0; offset + 512 <= bytes.length; offset += 512) {
      final block = bytes.sublist(offset, offset + 512);
      if (block.every((byte) => byte == 0)) {
        break;
      }
      final nameBytes = block.take(100).takeWhile((byte) => byte != 0).toList();
      if (nameBytes.isEmpty) {
        continue;
      }
      final name = utf8.decode(nameBytes, allowMalformed: true);
      names.add(name);
    }
    return names;
  }

  Future<(int, int)?> _tiffDimensions(File file) async {
    final bytes = await _readPrefix(file, 64 * 1024);
    if (bytes.length < 8) {
      return null;
    }
    final littleEndian = bytes[0] == 0x49 && bytes[1] == 0x49;
    final bigEndian = bytes[0] == 0x4d && bytes[1] == 0x4d;
    if (!littleEndian && !bigEndian) {
      return null;
    }
    final endian = littleEndian ? Endian.little : Endian.big;
    final data = ByteData.sublistView(Uint8List.fromList(bytes));
    final marker = data.getUint16(2, endian);
    if (marker != 42) {
      return null;
    }
    final ifdOffset = data.getUint32(4, endian);
    if (ifdOffset + 2 > bytes.length) {
      return null;
    }
    final entryCount = data.getUint16(ifdOffset, endian);
    int? width;
    int? height;
    for (var index = 0; index < entryCount; index++) {
      final entryOffset = ifdOffset + 2 + index * 12;
      if (entryOffset + 12 > bytes.length) {
        break;
      }
      final tag = data.getUint16(entryOffset, endian);
      final type = data.getUint16(entryOffset + 2, endian);
      final valueOffset = entryOffset + 8;
      int? value;
      if (type == 3) {
        value = data.getUint16(valueOffset, endian);
      } else if (type == 4) {
        value = data.getUint32(valueOffset, endian);
      }
      if (tag == 256) {
        width = value;
      } else if (tag == 257) {
        height = value;
      }
    }
    return width == null || height == null ? null : (width, height);
  }

  String _cleanPdfString(String value) {
    return value
        .replaceAll(r'\(', '(')
        .replaceAll(r'\)', ')')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Future<List<BackupRecord>> backupAllNotebooks({
    ProgressCallback? onProgress,
  }) async {
    return _withBackupLock(
      onProgress: onProgress,
      action: () async {
        final notebooks = await loadNotebookSummaries();
        return _backupSelectedNotebooksUnlocked(
          notebooks: notebooks,
          onProgress: onProgress,
        );
      },
    );
  }

  Future<List<BackupRecord>> backupConfiguredNotebooks({
    ProgressCallback? onProgress,
  }) async {
    return _withBackupLock(
      onProgress: onProgress,
      action: () async {
        final notebooks = await loadNotebookSummaries();
        final settings = await loadBackupSettings();
        final selected = _notebooksSelectedBySettings(
          notebooks: notebooks,
          settings: settings,
        );
        if (selected.isEmpty) {
          throw StateError(
            'No notebooks are selected for backup. Select at least one notebook and try again.',
          );
        }
        final initialLogLine = settings.selectedNotebookNbids == null
            ? null
            : 'Backing up ${selected.length} selected notebook${selected.length == 1 ? '' : 's'}.';
        return _backupSelectedNotebooksUnlocked(
          notebooks: selected,
          onProgress: onProgress,
          initialLogLine: initialLogLine,
        );
      },
    );
  }

  List<NotebookSummary> _notebooksSelectedBySettings({
    required List<NotebookSummary> notebooks,
    required BackupSettings settings,
  }) {
    final selectedIds = settings.selectedNotebookNbids;
    if (selectedIds == null) {
      return notebooks;
    }
    final selectedSet = selectedIds.toSet();
    return notebooks
        .where((notebook) => selectedSet.contains(notebook.nbid))
        .toList();
  }

  Future<List<BackupRecord>> retryFailedNotebooksFromRun(
    BackupRunManifest run, {
    ProgressCallback? onProgress,
  }) async {
    return _withBackupLock(
      onProgress: onProgress,
      action: () async {
        final notebooks = await loadNotebookSummaries();
        final retryable = run.outcomes
            .where((outcome) => outcome.isRetryable)
            .toList();
        if (retryable.isEmpty) {
          throw StateError(
            'This run has no retryable notebook failures. Owner-rights failures are not retried.',
          );
        }
        final selected = _matchRetryableNotebooks(
          notebooks: notebooks,
          outcomes: retryable,
        );
        if (selected.isEmpty) {
          throw StateError(
            'The failed notebooks from run ${run.id} are no longer present in the local notebook list. Reconnect LabArchives setup and try again.',
          );
        }
        return _backupSelectedNotebooksUnlocked(
          notebooks: selected,
          onProgress: onProgress,
          runMode: 'retry',
          retryOfRunId: run.id,
          initialLogLine:
              'Retrying ${selected.length} eligible skipped notebook${selected.length == 1 ? '' : 's'} from run ${run.id}.',
        );
      },
    );
  }

  Future<T> _withBackupLock<T>({
    required Future<T> Function() action,
    ProgressCallback? onProgress,
  }) async {
    await credentialsDir.create(recursive: true);
    final lock = await _backupLockFile.open(mode: FileMode.write);
    var locked = false;
    try {
      onProgress?.call('Waiting for exclusive BenchVault backup lock...');
      await lock.lock();
      locked = true;
      onProgress?.call('Backup lock acquired.');
      return await action();
    } finally {
      if (locked) {
        try {
          await lock.unlock();
        } catch (_) {
          // Still close the file handle below even if unlock fails.
        }
      }
      await lock.close();
    }
  }

  List<NotebookSummary> _matchRetryableNotebooks({
    required List<NotebookSummary> notebooks,
    required List<BackupNotebookOutcome> outcomes,
  }) {
    final byNbid = {for (final notebook in notebooks) notebook.nbid: notebook};
    final byName = <String, NotebookSummary>{};
    for (final notebook in notebooks) {
      byName.putIfAbsent(notebook.name, () => notebook);
    }
    final selected = <NotebookSummary>[];
    final seenNbids = <String>{};
    for (final outcome in outcomes) {
      final nbid = outcome.notebookNbid?.trim();
      final match = nbid != null && nbid.isNotEmpty
          ? byNbid[nbid]
          : byName[outcome.notebookName];
      if (match == null || !seenNbids.add(match.nbid)) {
        continue;
      }
      selected.add(match);
    }
    return selected;
  }

  Future<List<BackupRecord>> _backupSelectedNotebooksUnlocked({
    required List<NotebookSummary> notebooks,
    ProgressCallback? onProgress,
    String runMode = 'full',
    String? retryOfRunId,
    String? initialLogLine,
  }) async {
    final client = await _client();
    final parser = BackupParser();
    final session = _timestamp();
    final backupRoot = await _configuredBackupDir();
    await _createPrivateDirectory(backupRoot);
    await _writeBackupRootMarker(backupRoot);
    final now = DateTime.now().toUtc();
    final year = now.year.toString().padLeft(4, '0');
    final month = now.month.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');
    final runDir = Directory(_join(backupRoot.path, 'runs', year, month, day));
    await _createPrivateDirectory(runDir, privateRoot: backupRoot);

    final records = <BackupRecord>[];
    final outcomes = <BackupNotebookOutcome>[];
    final runLog = <String>[];
    void emit(String message) {
      runLog.add(message);
      onProgress?.call(message);
    }

    if (initialLogLine != null) {
      emit(initialLogLine);
    }

    for (var index = 0; index < notebooks.length; index++) {
      final notebook = notebooks[index];
      final queueIndex = index + 1;
      final startedAt = DateTime.now().toUtc();
      var lastDownloadProgress = 0;
      Directory? notebookDir;
      try {
        emit('Queued $queueIndex/${notebooks.length}: ${notebook.name}');
        emit('Downloading ${notebook.name}');
        final notebookSlug = backupNotebookSlug(notebook);
        notebookDir = Directory(
          _join(
            backupRoot.path,
            'notebooks',
            notebookSlug,
            year,
            month,
            day,
            session,
          ),
        );
        await _createPrivateDirectory(notebookDir, privateRoot: backupRoot);
        final archive = File(_join(notebookDir.path, 'notebook.7z'));
        await client.downloadNotebookBackup(
          notebook: notebook,
          destination: archive,
          onProgress: (receivedBytes, totalBytes) {
            final shouldEmit =
                receivedBytes == totalBytes ||
                lastDownloadProgress == 0 ||
                receivedBytes - lastDownloadProgress >= 25 * 1024 * 1024;
            if (!shouldEmit) {
              return;
            }
            lastDownloadProgress = receivedBytes;
            final totalLabel = totalBytes == null
                ? ''
                : ' of ${_formatBytes(totalBytes)}';
            emit(
              'Downloaded ${_formatBytes(receivedBytes)}$totalLabel for ${notebook.name}',
            );
          },
        );
        await _setOwnerOnlyPermissions(archive);

        emit('Extracting ${notebook.name}');
        final extracted = Directory(_join(notebookDir.path, 'extracted'));
        await _extractArchive(archive, extracted);
        await _hardenPrivateTree(extracted);

        emit('Indexing ${notebook.name}');
        final renderNotebook = await parser.parseExtractedBackup(
          extractedDir: extracted,
          archivePath: _relativeTo(backupRoot.path, archive.path),
          backupRootPath: backupRoot.path,
        );
        emit('Verifying full-size originals for ${notebook.name}');
        final originalsManifest = File(
          _join(notebookDir.path, 'original_files_manifest.json'),
        );
        final contentVerification = await parser.verifyOriginalContents(
          extractedDir: extracted,
          archive: archive,
          manifestFile: originalsManifest,
          manifestPath: _relativeTo(backupRoot.path, originalsManifest.path),
        );
        await _setOwnerOnlyPermissions(originalsManifest);
        if (!contentVerification.isComplete) {
          throw StateError(
            'Original attachment verification failed for ${notebook.name}: ${_verificationFailureSummary(contentVerification)}',
          );
        }
        final renderFile = File(
          _join(notebookDir.path, 'render_notebook.json'),
        );
        await renderFile.writeAsString(renderNotebook.toPrettyJson());
        await _setOwnerOnlyPermissions(renderFile);

        var record = BackupRecord(
          id: '${session}_$notebookSlug',
          notebookName: renderNotebook.name == 'Untitled notebook'
              ? notebook.name
              : renderNotebook.name,
          createdAt: DateTime.now().toUtc(),
          archivePath: _relativeTo(backupRoot.path, archive.path),
          renderPath: _relativeTo(backupRoot.path, renderFile.path),
          pageCount: renderNotebook.nodes.where((node) => node.isPage).length,
          contentVerification: contentVerification,
        );
        emit('Writing readable search copy for ${notebook.name}');
        final readable = await ReadableNotebookExporter().write(
          record: record,
          notebook: renderNotebook,
          runDir: notebookDir,
          backupRootPath: backupRoot.path,
        );
        await _hardenPrivateTree(
          Directory(_join(notebookDir.path, 'readable')),
        );
        record = record.copyWith(
          readablePath: readable.markdownPath,
          searchIndexPath: readable.searchIndexPath,
        );
        await _hardenPrivateTree(notebookDir);
        emit('Sealing integrity manifest for ${notebook.name}');
        record = await sealBackupIntegrity(record);
        records.add(record);
        outcomes.add(
          BackupNotebookOutcome(
            notebookName: record.notebookName,
            notebookNbid: notebook.nbid,
            status: BackupOutcomeStatus.success,
            category: BackupFailureCategory.none,
            message: 'Backed up successfully.',
            backupRecordId: record.id,
            queueIndex: queueIndex,
            totalQueueCount: notebooks.length,
            startedAt: startedAt,
            completedAt: DateTime.now().toUtc(),
            pageCount: record.pageCount,
            archiveBytes: contentVerification.archiveBytes,
            verifiedOriginalAttachmentCount:
                contentVerification.verifiedOriginalAttachmentCount,
            expectedOriginalAttachmentCount:
                contentVerification.expectedOriginalAttachmentCount,
          ),
        );
        emit('Finished ${notebook.name}');
      } catch (error) {
        if (notebookDir != null && await notebookDir.exists()) {
          await notebookDir.delete(recursive: true);
        }
        final failure = _classifyBackupError(error);
        outcomes.add(
          BackupNotebookOutcome(
            notebookName: notebook.name,
            notebookNbid: notebook.nbid,
            status: BackupOutcomeStatus.skipped,
            category: failure.category,
            message: failure.message,
            nextAction: failure.nextAction,
            queueIndex: queueIndex,
            totalQueueCount: notebooks.length,
            startedAt: startedAt,
            completedAt: DateTime.now().toUtc(),
          ),
        );
        emit('Skipped ${notebook.name}: ${failure.message}');
      }
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    final runManifest = await _writeRunManifest(
      runDir: runDir,
      session: session,
      records: records,
      createdAt: now,
      completedAt: DateTime.now().toUtc(),
      totalNotebookCount: notebooks.length,
      outcomes: outcomes,
      log: runLog,
      runMode: runMode,
      retryOfRunId: retryOfRunId,
    );
    if (records.isEmpty && notebooks.isNotEmpty) {
      throw StateError(runManifest.noSuccessfulBackupsMessage);
    }
    return records;
  }

  _BackupFailure _classifyBackupError(Object error) {
    final message = error.toString();
    final lower = message.toLowerCase();
    if (message.contains('code 4547') ||
        lower.contains('does not have rights')) {
      return const _BackupFailure(
        category: BackupFailureCategory.notOwner,
        message: 'Full-size backup is owner-only for this notebook.',
        nextAction:
            'At NIH/NICHD, ask the lab chief or PI owner to run the backup.',
      );
    }
    if (lower.contains('authorization failed') ||
        lower.contains('missing local credentials') ||
        lower.contains('missing labarchives uid') ||
        lower.contains('authoriz') ||
        lower.contains('auth_code') ||
        lower.contains('auth code')) {
      return _BackupFailure(
        category: BackupFailureCategory.authorization,
        message: _oneLine(message),
        nextAction: 'Reconnect LabArchives credentials and try again.',
      );
    }
    if (lower.contains('could not extract') ||
        lower.contains('ipad') ||
        lower.contains('bsdtar') ||
        lower.contains('7z')) {
      return _BackupFailure(
        category: BackupFailureCategory.extraction,
        message: _oneLine(message),
        nextAction: Platform.isIOS
            ? 'Create and verify full backups with the macOS or Windows app, then open the generated read-only backup on iPad.'
            : 'Install or bundle a supported archive extractor.',
      );
    }
    if (lower.contains('original attachment verification failed')) {
      return _BackupFailure(
        category: BackupFailureCategory.verification,
        message: _oneLine(message),
        nextAction:
            'Keep the failed context in the log, then retry or review whether LabArchives omitted originals.',
      );
    }
    if (lower.contains('permission denied') ||
        lower.contains('no space') ||
        lower.contains('disk') ||
        lower.contains('not writable')) {
      return _BackupFailure(
        category: BackupFailureCategory.storage,
        message: _oneLine(message),
        nextAction: 'Choose a writable backup folder with enough free space.',
      );
    }
    if (lower.contains('socket') ||
        lower.contains('network') ||
        lower.contains('timed out') ||
        lower.contains('connection')) {
      return _BackupFailure(
        category: BackupFailureCategory.network,
        message: _oneLine(message),
        nextAction: 'Check the network connection and try again.',
      );
    }
    return _BackupFailure(
      category: BackupFailureCategory.unknown,
      message: _oneLine(message),
      nextAction: 'Review the local run log and retry when ready.',
    );
  }

  String _verificationFailureSummary(BackupContentVerification verification) {
    final pieces = <String>[
      '${verification.verifiedOriginalAttachmentCount}/${verification.expectedOriginalAttachmentCount} originals',
      '${verification.verifiedOriginalAttachmentBytes}/${verification.expectedOriginalAttachmentBytes} bytes',
    ];
    if (verification.missingOriginals.isNotEmpty) {
      pieces.add('missing ${verification.missingOriginals.take(5).join(', ')}');
    }
    if (verification.sizeMismatches.isNotEmpty) {
      pieces.add(
        'mismatched ${verification.sizeMismatches.take(5).join(', ')}',
      );
    }
    return pieces.join('; ');
  }

  Future<Map<String, Object?>> _buildIntegrityManifest({
    required BackupRecord record,
    required Directory runDir,
    required String backupRootPath,
    required String manifestPath,
  }) async {
    final files = <Map<String, Object?>>[];
    final currentPaths = await _currentProtectedPaths(
      runDir: runDir,
      backupRootPath: backupRootPath,
    );
    for (final path in currentPaths) {
      final file = await _resolveBackupFile(path);
      final stat = await file.stat();
      files.add({
        'path': path,
        'bytes': stat.size,
        'sha256': await _sha256File(file),
        'modifiedAt': stat.modified.toUtc().toIso8601String(),
      });
    }
    final totalBytes = files.fold<int>(
      0,
      (sum, file) => sum + (file['bytes'] as int? ?? 0),
    );
    return {
      'version': 1,
      'kind': 'benchvault.backup.integrity',
      'algorithm': 'sha256',
      'backupId': record.id,
      'notebookName': record.notebookName,
      'backupCreatedAt': record.createdAt.toIso8601String(),
      'generatedAt': DateTime.now().toUtc().toIso8601String(),
      'manifestPath': manifestPath,
      'fileCount': files.length,
      'totalBytes': totalBytes,
      'note':
          'Tamper-evident SHA-256 seal for this local backup. It detects later byte changes to protected files, but it is not a legal certification by itself.',
      'evidenceWitnessPlan': EvidenceWitnessPlan.futureImplementationPlan()
          .toJson(),
      'files': files,
    };
  }

  Future<List<String>> _currentProtectedPaths({
    required Directory runDir,
    required String backupRootPath,
  }) async {
    final paths = <String>[];
    if (!await runDir.exists()) {
      return paths;
    }
    await for (final entity in runDir.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is! File) {
        continue;
      }
      final name = entity.uri.pathSegments.isEmpty
          ? ''
          : entity.uri.pathSegments.last;
      if (name == 'integrity_manifest.json') {
        continue;
      }
      final relativeToRun = _relativeTo(runDir.path, entity.path);
      final runSegments = _portablePathSegments(relativeToRun);
      if (runSegments.isNotEmpty && runSegments.first == 'audit') {
        continue;
      }
      paths.add(_relativeTo(backupRootPath, entity.path));
    }
    paths.sort();
    return paths;
  }

  Future<String> _sha256File(File file) async {
    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString();
  }

  Future<void> _appendIntegrityLedger({
    required BackupRecord record,
    required String manifestPath,
    required String manifestSha256,
    required int manifestBytes,
  }) async {
    await credentialsDir.create(recursive: true);
    String? previousEntryHash;
    if (await _integrityLedgerFile.exists()) {
      final lines = await _integrityLedgerFile.readAsLines();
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
      'backupId': record.id,
      'notebookName': record.notebookName,
      'backupCreatedAt': record.createdAt.toIso8601String(),
      'sealedAt': DateTime.now().toUtc().toIso8601String(),
      'manifestPath': manifestPath,
      'manifestSha256': manifestSha256,
      'manifestBytes': manifestBytes,
      'previousEntryHash': previousEntryHash,
    };
    entry['entryHash'] = _ledgerEntryHash(entry);
    await _integrityLedgerFile.writeAsString(
      '${jsonEncode(entry)}\n',
      mode: FileMode.append,
    );
    await _setOwnerOnlyPermissions(_integrityLedgerFile);
  }

  Future<Map<String, Object?>?> _findIntegrityLedgerEntry({
    required String backupId,
    required String manifestPath,
  }) async {
    final ledgerFile = backupId.startsWith('demo_')
        ? _demoIntegrityLedgerFile
        : _integrityLedgerFile;
    return _findIntegrityLedgerEntryInFile(
      ledgerFile: ledgerFile,
      backupId: backupId,
      manifestPath: manifestPath,
    );
  }

  Future<Map<String, Object?>?> _findIntegrityLedgerEntryInFile({
    required File ledgerFile,
    required String backupId,
    required String manifestPath,
  }) async {
    if (!await ledgerFile.exists()) {
      return null;
    }
    Map<String, Object?>? found;
    String? previousEntryHash;
    for (final line in await ledgerFile.readAsLines()) {
      if (line.trim().isEmpty) {
        continue;
      }
      final entry = jsonDecode(line) as Map<String, Object?>;
      final entryHash = entry['entryHash'];
      if (entryHash is! String || entryHash != _ledgerEntryHash(entry)) {
        return null;
      }
      if (entry['previousEntryHash'] != previousEntryHash) {
        return null;
      }
      if (entry['backupId'] == backupId &&
          entry['manifestPath'] == manifestPath) {
        found = entry;
      }
      previousEntryHash = entryHash;
    }
    return found;
  }

  String _ledgerEntryHash(Map<String, Object?> entry) {
    final canonical = Map<String, Object?>.from(entry)..remove('entryHash');
    return sha256.convert(utf8.encode(jsonEncode(canonical))).toString();
  }

  Future<LabArchivesClient> _client() async {
    final creds = await _loadLabArchivesCredentials();
    final user = await _loadEnv(_userFile);
    final accessId = creds['LABARCHIVES_GOV_LOGIN_ID'];
    final accessKey = creds['LABARCHIVES_GOV_ACCESS_KEY'];
    final uid = user['LABARCHIVES_GOV_UID'];
    if (accessId == null || accessKey == null || uid == null) {
      throw StateError(
        'Missing local credentials or UID. Run the local auth helper first.',
      );
    }
    return LabArchivesClient(
      accessId: accessId,
      accessKey: accessKey,
      uid: uid,
    );
  }

  Future<Map<String, String>> _loadLabArchivesCredentials() async {
    if (_secretStore.isAvailable) {
      final accessId = await _readLabArchivesSecret(
        account: BenchVaultSecretAccounts.labArchivesAccessId,
        legacyAccount: BenchVaultSecretAccounts.legacyLabArchivesAccessId,
      );
      final accessKey = await _readLabArchivesSecret(
        account: BenchVaultSecretAccounts.labArchivesAccessKey,
        legacyAccount: BenchVaultSecretAccounts.legacyLabArchivesAccessKey,
      );
      if (accessId != null &&
          accessId.trim().isNotEmpty &&
          accessKey != null &&
          accessKey.trim().isNotEmpty) {
        return {
          'LABARCHIVES_GOV_LOGIN_ID': accessId,
          'LABARCHIVES_GOV_ACCESS_KEY': accessKey,
        };
      }
    }

    final creds = await _loadEnv(_credentialFile);
    final accessId = creds['LABARCHIVES_GOV_LOGIN_ID'];
    final accessKey = creds['LABARCHIVES_GOV_ACCESS_KEY'];
    if (_secretStore.isAvailable &&
        accessId != null &&
        accessId.isNotEmpty &&
        accessKey != null &&
        accessKey.isNotEmpty) {
      await _writeLabArchivesSecrets(accessId: accessId, accessKey: accessKey);
      await _writeLabArchivesCredentialMetadata(
        email: creds['LABARCHIVES_GOV_EMAIL'],
      );
    }
    return creds;
  }

  Future<bool> _hasSecureLabArchivesCredentials() async {
    if (!_secretStore.isAvailable) {
      return false;
    }
    final accessId = await _readLabArchivesSecret(
      account: BenchVaultSecretAccounts.labArchivesAccessId,
      legacyAccount: BenchVaultSecretAccounts.legacyLabArchivesAccessId,
    );
    final accessKey = await _readLabArchivesSecret(
      account: BenchVaultSecretAccounts.labArchivesAccessKey,
      legacyAccount: BenchVaultSecretAccounts.legacyLabArchivesAccessKey,
    );
    return accessId != null &&
        accessId.trim().isNotEmpty &&
        accessKey != null &&
        accessKey.trim().isNotEmpty;
  }

  Future<bool> _hasLabArchivesCredentialFileSecrets() async {
    if (!await _credentialFile.exists()) {
      return false;
    }
    try {
      final values = await _loadEnv(_credentialFile);
      return (values['LABARCHIVES_GOV_LOGIN_ID'] ?? '').isNotEmpty &&
          (values['LABARCHIVES_GOV_ACCESS_KEY'] ?? '').isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<String?> _readSecret({
    required String service,
    required String account,
  }) async {
    try {
      return await _secretStore.read(service: service, account: account);
    } catch (_) {
      return null;
    }
  }

  Future<String?> _readOpenAiApiKeySecret() async {
    final apiKey = await _readSecret(
      service: BenchVaultSecretServices.openAi,
      account: BenchVaultSecretAccounts.openAiApiKey,
    );
    if (apiKey != null && apiKey.trim().isNotEmpty) {
      return apiKey;
    }
    final legacyApiKey = await _readSecret(
      service: BenchVaultSecretServices.legacyOpenAi,
      account: BenchVaultSecretAccounts.legacyOpenAiApiKey,
    );
    if (legacyApiKey == null || legacyApiKey.trim().isEmpty) {
      return null;
    }
    await _migrateSecretBestEffort(
      fromService: BenchVaultSecretServices.legacyOpenAi,
      fromAccount: BenchVaultSecretAccounts.legacyOpenAiApiKey,
      toService: BenchVaultSecretServices.openAi,
      toAccount: BenchVaultSecretAccounts.openAiApiKey,
      value: legacyApiKey,
    );
    return legacyApiKey;
  }

  Future<String?> _readLabArchivesSecret({
    required String account,
    required String legacyAccount,
  }) async {
    final candidates = [
      (service: BenchVaultSecretServices.labArchives, account: account),
      (service: BenchVaultSecretServices.labArchives, account: legacyAccount),
      (service: BenchVaultSecretServices.legacyLabArchives, account: account),
      (
        service: BenchVaultSecretServices.legacyLabArchives,
        account: legacyAccount,
      ),
    ];
    for (final candidate in candidates) {
      final value = await _readSecret(
        service: candidate.service,
        account: candidate.account,
      );
      if (value == null || value.trim().isEmpty) {
        continue;
      }
      if (candidate.service != BenchVaultSecretServices.labArchives ||
          candidate.account != account) {
        await _migrateSecretBestEffort(
          fromService: candidate.service,
          fromAccount: candidate.account,
          toService: BenchVaultSecretServices.labArchives,
          toAccount: account,
          value: value,
        );
      }
      return value;
    }
    return null;
  }

  Future<void> _migrateSecretBestEffort({
    required String fromService,
    required String fromAccount,
    required String toService,
    required String toAccount,
    required String value,
  }) async {
    try {
      await _writeSecret(service: toService, account: toAccount, value: value);
      await _deleteSecret(service: fromService, account: fromAccount);
    } catch (_) {
      return;
    }
  }

  Future<void> _writeSecret({
    required String service,
    required String account,
    required String value,
  }) async {
    await _secretStore.write(service: service, account: account, value: value);
  }

  Future<void> _writeOpenAiApiKeySecret(String apiKey) async {
    await _writeSecret(
      service: BenchVaultSecretServices.openAi,
      account: BenchVaultSecretAccounts.openAiApiKey,
      value: apiKey,
    );
  }

  Future<void> _deleteSecret({
    required String service,
    required String account,
  }) async {
    try {
      await _secretStore.delete(service: service, account: account);
    } catch (_) {
      return;
    }
  }

  Future<void> _deleteOpenAiApiKeySecrets() async {
    await _deleteSecret(
      service: BenchVaultSecretServices.openAi,
      account: BenchVaultSecretAccounts.openAiApiKey,
    );
    await _deleteSecret(
      service: BenchVaultSecretServices.legacyOpenAi,
      account: BenchVaultSecretAccounts.legacyOpenAiApiKey,
    );
  }

  Future<void> _writeLabArchivesSecrets({
    required String accessId,
    required String accessKey,
  }) async {
    await _writeSecret(
      service: BenchVaultSecretServices.labArchives,
      account: BenchVaultSecretAccounts.labArchivesAccessId,
      value: accessId,
    );
    await _writeSecret(
      service: BenchVaultSecretServices.labArchives,
      account: BenchVaultSecretAccounts.labArchivesAccessKey,
      value: accessKey,
    );
    await _deleteLegacyLabArchivesSecrets();
  }

  Future<void> _deleteLegacyLabArchivesSecrets() async {
    for (final service in [
      BenchVaultSecretServices.labArchives,
      BenchVaultSecretServices.legacyLabArchives,
    ]) {
      for (final account in const [
        BenchVaultSecretAccounts.legacyLabArchivesAccessId,
        BenchVaultSecretAccounts.legacyLabArchivesAccessKey,
      ]) {
        await _deleteSecret(service: service, account: account);
      }
    }
  }

  Future<void> _writeLabArchivesCredentialMetadata({String? email}) async {
    await credentialsDir.create(recursive: true);
    await _credentialFile.writeAsString(
      [
        'LABARCHIVES_GOV_CREDENTIAL_STORAGE=${_secretStore.storageLabel}',
        if (email != null && email.trim().isNotEmpty)
          'LABARCHIVES_GOV_EMAIL=${email.trim()}',
        '',
      ].join('\n'),
    );
    await _setOwnerOnlyPermissions(_credentialFile);
  }

  Future<String> _openAiModelFromFile() async {
    final searchFile = await _existingAiSearchFile();
    if (searchFile == null) {
      return OpenAiSearchSettings.defaultModel;
    }
    try {
      final values = await _loadEnv(searchFile);
      final model =
          values['AI_MODEL'] ??
          values['OPENAI_MODEL'] ??
          OpenAiSearchSettings.defaultModel;
      return model.trim().isEmpty ? OpenAiSearchSettings.defaultModel : model;
    } catch (_) {
      return OpenAiSearchSettings.defaultModel;
    }
  }

  Future<File?> _existingAiSearchFile() async {
    if (await _aiSearchFile.exists()) {
      return _aiSearchFile;
    }
    if (await _legacyOpenAiSearchFile.exists()) {
      return _legacyOpenAiSearchFile;
    }
    return null;
  }

  Future<void> _writeOpenAiFile({
    required String apiKey,
    required String model,
  }) async {
    await credentialsDir.create(recursive: true);
    await _aiSearchFile.writeAsString(
      ['AI_API_KEY=$apiKey', 'AI_MODEL=$model', ''].join('\n'),
    );
    await _setOwnerOnlyPermissions(_aiSearchFile);
  }

  Future<void> _deleteLegacyOpenAiSearchFile() async {
    try {
      if (await _legacyOpenAiSearchFile.exists()) {
        await _legacyOpenAiSearchFile.delete();
      }
    } catch (_) {
      return;
    }
  }

  Future<void> _writeOpenAiMetadata(String model) async {
    await credentialsDir.create(recursive: true);
    await _aiSearchFile.writeAsString(
      [
        'AI_KEY_STORAGE=${_secretStore.storageLabel}',
        'AI_MODEL=$model',
        '',
      ].join('\n'),
    );
    await _setOwnerOnlyPermissions(_aiSearchFile);
  }

  String _credentialStorageLabel() {
    return _secretStore.isAvailable
        ? _secretStore.storageLabel
        : 'local-only setup files';
  }

  Future<Map<String, String>> _loadEnv(File file) async {
    if (!await file.exists()) {
      throw StateError('Missing ${_relative(file.path)}.');
    }
    final values = <String, String>{};
    for (final rawLine in await file.readAsLines()) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#') || !line.contains('=')) {
        continue;
      }
      final index = line.indexOf('=');
      values[line.substring(0, index).trim()] = line
          .substring(index + 1)
          .trim();
    }
    return values;
  }

  LabArchivesSetupInput _validatedSetupInput(LabArchivesSetupInput input) {
    final email = input.email.trim();
    final accessId = input.accessId.trim();
    final accessKey = input.accessKey.trim();
    if (email.isEmpty || accessId.isEmpty || accessKey.isEmpty) {
      throw StateError('Enter email, access ID, and access key.');
    }
    final backupRootPath = requireAbsoluteBackupRootPath(input.backupRootPath);
    return LabArchivesSetupInput(
      email: email,
      accessId: accessId,
      accessKey: accessKey,
      backupRootPath: backupRootPath,
      authCode: input.authCode?.trim(),
      openAiApiKey: input.openAiApiKey?.trim(),
      openAiModel: input.openAiModel?.trim(),
    );
  }

  Future<Map<String, String>> _waitForAuthCallback(
    HttpServer server, {
    required String expectedPath,
  }) async {
    await for (final request in server) {
      final uri = request.uri;
      if (!isExpectedLabArchivesCallback(uri, expectedPath)) {
        request.response
          ..statusCode = HttpStatus.notFound
          ..write('Not found');
        await request.response.close();
        continue;
      }
      request.response.headers.contentType = ContentType.text;
      request.response.write(
        'LabArchives authorization captured. You can return to BenchVault.',
      );
      await request.response.close();
      return uri.queryParameters;
    }
    throw StateError('Authorization callback closed before completion.');
  }

  Future<bool> _openExternalUrl(String url) async {
    try {
      if (Platform.isMacOS) {
        final result = await Process.run('open', [url]);
        return result.exitCode == 0;
      }
      if (Platform.isWindows) {
        final result = await Process.run('rundll32', [
          'url.dll,FileProtocolHandler',
          url,
        ]);
        return result.exitCode == 0;
      }
      if (Platform.isLinux) {
        final result = await Process.run('xdg-open', [url]);
        return result.exitCode == 0;
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  Future<void> _persistSetup(
    LabArchivesSetupInput input,
    UserAccessSnapshot snapshot,
  ) async {
    await credentialsDir.create(recursive: true);
    if (_secretStore.isAvailable) {
      await _writeLabArchivesSecrets(
        accessId: input.accessId,
        accessKey: input.accessKey,
      );
      await _writeLabArchivesCredentialMetadata(email: input.email);
    } else {
      await _credentialFile.writeAsString(
        [
          'LABARCHIVES_GOV_LOGIN_ID=${input.accessId}',
          'LABARCHIVES_GOV_ACCESS_KEY=${input.accessKey}',
          'LABARCHIVES_GOV_EMAIL=${input.email}',
          '',
        ].join('\n'),
      );
      await _setOwnerOnlyPermissions(_credentialFile);
    }

    await _userFile.writeAsString(
      [
        'LABARCHIVES_GOV_UID=${snapshot.uid}',
        'LABARCHIVES_GOV_EMAIL=${input.email}',
        '',
      ].join('\n'),
    );
    await _setOwnerOnlyPermissions(_userFile);

    final accessInfoFile = File(
      _join(credentialsDir.path, 'user_access_info.xml'),
    );
    await accessInfoFile.writeAsString(snapshot.rawXml);
    await _setOwnerOnlyPermissions(accessInfoFile);

    final notebookRows = <String>['name\tnbid\tis_default'];
    for (final notebook in snapshot.notebooks) {
      notebookRows.add(
        '${_tsv(notebook.name)}\t${_tsv(notebook.nbid)}\t${notebook.isDefault}',
      );
    }
    await _notebooksFile.writeAsString('${notebookRows.join('\n')}\n');
    await _setOwnerOnlyPermissions(_notebooksFile);

    final currentSettings = await loadBackupSettings();
    await saveBackupSettings(
      currentSettings.copyWith(backupRootPath: input.backupRootPath),
    );
    final requestedOpenAiKey = input.openAiApiKey;
    if (requestedOpenAiKey != null) {
      final openAiApiKey = requestedOpenAiKey.trim();
      await saveOpenAiSearchSettings(
        OpenAiSearchSettings(
          apiKey: openAiApiKey,
          model: input.openAiModel?.trim().isNotEmpty == true
              ? input.openAiModel!.trim()
              : OpenAiSearchSettings.defaultModel,
        ),
      );
    }
  }

  Future<Directory> _configuredBackupDir() async {
    final settings = await loadBackupSettings();
    return Directory(settings.backupRootPath).absolute;
  }

  Future<List<Directory>> _backupSearchDirs() async {
    final configured = await _configuredBackupDir();
    final legacy = backupDir.absolute;
    if (configured.path == legacy.path) {
      return [configured];
    }
    return [configured, legacy];
  }

  Future<List<Directory>> _backupRecordSearchDirs(Directory backupRoot) async {
    final rootDir = backupRoot.absolute;
    final legacy = backupDir.absolute;
    if (rootDir.path == legacy.path) {
      return [rootDir];
    }
    return [Directory(_join(rootDir.path, 'notebooks'))];
  }

  Future<Directory> _backupRootForFile(File file) async {
    for (final directory in await _backupSearchDirs()) {
      if (_pathIsWithinOrSame(file.path, directory.path)) {
        return directory.absolute;
      }
    }
    throw StateError('Backup file is outside configured backup folders.');
  }

  Future<File> _resolveBackupFile(String path) async {
    final safePath = _safeBackupMetadataPath(path);
    final localPath = _localPathFromPortable(safePath);
    final isLegacyProjectBackup = _isLegacyProjectBackupPath(safePath);
    final rootFile = File(_join(root.path, localPath));
    if (isLegacyProjectBackup) {
      final legacyFile = await _existingContainedBackupFile(
        rootFile,
        backupDir.absolute,
      );
      if (legacyFile != null) {
        return legacyFile;
      }
    }
    for (final directory in await _backupSearchDirs()) {
      final candidate = File(_join(directory.path, localPath));
      final contained = await _existingContainedBackupFile(
        candidate,
        directory.absolute,
      );
      if (contained != null) {
        return contained;
      }
    }
    if (isLegacyProjectBackup) {
      return rootFile;
    }
    final searchDirs = await _backupSearchDirs();
    return File(_join(searchDirs.first.path, localPath));
  }

  Future<File?> _existingContainedBackupFile(
    File candidate,
    Directory allowedRoot,
  ) async {
    if (!await candidate.exists()) {
      return null;
    }
    if (!await _resolvedPathIsWithinOrSame(candidate, allowedRoot)) {
      throw StateError(
        'Backup file resolves outside configured backup folders.',
      );
    }
    return candidate;
  }

  String _safeBackupMetadataPath(String path) {
    return _safeRelativePathSegments(
      path,
      emptyMessage: 'Backup metadata path is empty.',
      absoluteMessage: 'Backup metadata paths must be relative.',
      traversalMessage: 'Backup metadata path escapes the backup folder.',
    ).join('/');
  }

  String _localPathFromPortable(String path) {
    return _portablePathSegments(path).join(Platform.pathSeparator);
  }

  List<String> _safeRelativePathSegments(
    String path, {
    required String emptyMessage,
    required String absoluteMessage,
    required String traversalMessage,
  }) {
    final trimmed = path.trim();
    if (trimmed.isEmpty) {
      throw StateError(emptyMessage);
    }
    if (_looksLikeAbsolutePath(trimmed)) {
      throw StateError(absoluteMessage);
    }
    final segments = _portablePathSegments(trimmed);
    if (segments.any((segment) => segment == '..' || segment == '.')) {
      throw StateError(traversalMessage);
    }
    return segments;
  }

  bool _looksLikeAbsolutePath(String path) {
    return File(path).isAbsolute ||
        path.startsWith('/') ||
        path.startsWith('\\') ||
        RegExp(r'^[A-Za-z]:[\\/]').hasMatch(path);
  }

  bool _isLegacyProjectBackupPath(String path) {
    final segments = _portablePathSegments(path);
    return segments.isNotEmpty && segments.first == 'backups';
  }

  List<String> _portablePathSegments(String path) {
    return path
        .split(RegExp(r'[\\/]+'))
        .where((segment) => segment.isNotEmpty)
        .toList();
  }

  bool _pathIsWithinOrSame(String childPath, String parentPath) {
    final child = _pathForContainment(childPath, isDirectory: false);
    final parent = _pathForContainment(parentPath, isDirectory: true);
    if (child == parent) {
      return true;
    }
    final separator = Platform.isWindows ? r'\' : Platform.pathSeparator;
    final prefix = parent.endsWith(separator) ? parent : '$parent$separator';
    return child.startsWith(prefix);
  }

  String _pathForContainment(String path, {required bool isDirectory}) {
    final normalized = isDirectory
        ? Directory(path).absolute.path
        : File(path).absolute.path;
    if (!Platform.isWindows) {
      return normalized;
    }
    return normalized.replaceAll('/', r'\').toLowerCase();
  }

  Future<bool> _resolvedPathIsWithinOrSame(
    FileSystemEntity child,
    Directory parent,
  ) async {
    final resolvedChild = await child.resolveSymbolicLinks();
    final resolvedParent = await parent.resolveSymbolicLinks();
    return _pathIsWithinOrSame(resolvedChild, resolvedParent);
  }

  Future<File?> _resolveOriginalAttachment(
    BackupRecord record,
    RenderPart part,
  ) async {
    final originalPath = part.attachmentOriginalPath;
    if (originalPath != null && originalPath.trim().isNotEmpty) {
      final file = await _resolveBackupFile(originalPath);
      if (await file.exists()) {
        return file;
      }
    }

    final attachmentName = part.attachmentName;
    if (attachmentName == null || attachmentName.trim().isEmpty) {
      return null;
    }
    final attachmentSegments = _safeRelativePathSegments(
      attachmentName,
      emptyMessage: 'Attachment filename is empty.',
      absoluteMessage: 'Attachment filenames must be relative.',
      traversalMessage: 'Attachment filename escapes the backup folder.',
    );
    final safeAttachmentPath = attachmentSegments.join(Platform.pathSeparator);
    final renderFile = await _resolveBackupFile(record.renderPath);
    final runDir = renderFile.parent;
    final originalDir = Directory(
      _join(
        runDir.path,
        'extracted',
        'notebook',
        'attachments',
        part.id.toString(),
        '1',
        'original',
      ),
    );
    final direct = File(_join(originalDir.path, safeAttachmentPath));
    if (_pathIsWithinOrSame(direct.path, originalDir.path)) {
      final containedDirect = await _existingContainedBackupFile(
        direct,
        runDir,
      );
      if (containedDirect != null) {
        return containedDirect;
      }
    }

    final partRoot = Directory(
      _join(
        runDir.path,
        'extracted',
        'notebook',
        'attachments',
        part.id.toString(),
      ),
    );
    if (!await partRoot.exists()) {
      return null;
    }
    await for (final entity in partRoot.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is! File) {
        continue;
      }
      final segments = entity.path.split(Platform.pathSeparator);
      if (segments.contains('original') &&
          _pathSegmentsEndWith(segments, attachmentSegments)) {
        return entity;
      }
    }
    return null;
  }

  bool _pathSegmentsEndWith(List<String> pathSegments, List<String> suffix) {
    if (suffix.isEmpty || pathSegments.length < suffix.length) {
      return false;
    }
    final offset = pathSegments.length - suffix.length;
    for (var index = 0; index < suffix.length; index++) {
      if (pathSegments[offset + index] != suffix[index]) {
        return false;
      }
    }
    return true;
  }

  Future<BackupRunManifest> _writeRunManifest({
    required Directory runDir,
    required String session,
    required List<BackupRecord> records,
    required DateTime createdAt,
    required DateTime completedAt,
    required int totalNotebookCount,
    required List<BackupNotebookOutcome> outcomes,
    required List<String> log,
    required String runMode,
    required String? retryOfRunId,
  }) async {
    final manifest = File(_join(runDir.path, '$session.json'));
    final run = BackupRunManifest(
      id: session,
      createdAt: createdAt,
      completedAt: completedAt,
      totalNotebookCount: totalNotebookCount,
      outcomes: outcomes,
      records: records,
      log: log,
      runMode: runMode,
      retryOfRunId: retryOfRunId,
    );
    await manifest.writeAsString(
      const JsonEncoder.withIndent('  ').convert(run.toJson()),
    );
    await _setOwnerOnlyPermissions(manifest);
    return run;
  }

  UserAccessSnapshot _parseUserAccessInfo(String xml) {
    final uid = _xmlText(xml, 'id');
    if (uid == null || uid.isEmpty) {
      throw StateError(
        'LabArchives user access response did not include a UID.',
      );
    }
    final notebooksSection =
        RegExp(
          r'<notebooks(?:\s[^>]*)?>(.*?)</notebooks>',
          dotAll: true,
          caseSensitive: false,
        ).firstMatch(xml)?.group(1) ??
        '';
    final notebooks = <NotebookAccess>[];
    final notebookMatches = RegExp(
      r'<notebook(?:\s[^>]*)?>(.*?)</notebook>',
      dotAll: true,
      caseSensitive: false,
    ).allMatches(notebooksSection);
    for (final match in notebookMatches) {
      final block = match.group(1) ?? '';
      final nbid = _xmlText(block, 'id');
      if (nbid == null || nbid.isEmpty) {
        continue;
      }
      final name =
          _xmlText(block, 'name') ??
          _xmlText(block, 'notebook-name') ??
          'Notebook $nbid';
      final isDefaultText =
          (_xmlText(block, 'is-default') ?? _xmlText(block, 'is_default') ?? '')
              .toLowerCase();
      notebooks.add(
        NotebookAccess(
          name: name,
          nbid: nbid,
          isDefault: isDefaultText == 'true' || isDefaultText == '1',
        ),
      );
    }
    return UserAccessSnapshot(uid: uid, notebooks: notebooks, rawXml: xml);
  }

  String? _xmlText(String xml, String tag) {
    final match = RegExp(
      '<$tag(?:\\s[^>]*)?>(.*?)</$tag>',
      dotAll: true,
      caseSensitive: false,
    ).firstMatch(xml);
    final value = match?.group(1)?.trim();
    if (value == null || value.isEmpty) {
      return null;
    }
    return _decodeXml(value.replaceAll(RegExp(r'<[^>]+>'), '').trim());
  }

  String _decodeXml(String value) {
    return value
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'")
        .replaceAll('&amp;', '&');
  }

  String _tsv(String value) {
    return value.replaceAll('\t', ' ').replaceAll(RegExp(r'[\r\n]+'), ' ');
  }

  Future<void> _writeBackupRootMarker(Directory backupRoot) async {
    final marker = File(_join(backupRoot.path, '.benchvault_backup_root'));
    if (!await marker.exists()) {
      await marker.writeAsString(
        [
          'BenchVault backup root',
          'Created: ${DateTime.now().toUtc().toIso8601String()}',
          '',
        ].join('\n'),
      );
    }
    await _setOwnerOnlyPermissions(marker);
  }

  Future<void> _createPrivateDirectory(
    Directory directory, {
    Directory? privateRoot,
  }) async {
    await directory.create(recursive: true);
    if (privateRoot != null) {
      await _hardenDirectoryChain(directory, privateRoot);
      return;
    }
    await _setOwnerOnlyDirectoryPermissions(directory);
  }

  Future<void> _hardenDirectoryChain(
    Directory directory,
    Directory privateRoot,
  ) async {
    final privateRootPath = privateRoot.absolute.path;
    var current = directory.absolute;
    final chain = <Directory>[];
    while (_pathIsWithinOrSame(current.path, privateRootPath)) {
      chain.add(current);
      if (current.path == privateRootPath) {
        break;
      }
      current = current.parent;
    }
    for (final dir in chain.reversed) {
      if (await dir.exists()) {
        await _setOwnerOnlyDirectoryPermissions(dir);
      }
    }
  }

  Future<void> _hardenPrivateTree(Directory directory) async {
    if (!await directory.exists()) {
      return;
    }
    await _setOwnerOnlyDirectoryPermissions(directory);
    await for (final entity in directory.list(
      recursive: true,
      followLinks: false,
    )) {
      final type = await FileSystemEntity.type(entity.path, followLinks: false);
      if (type == FileSystemEntityType.directory) {
        await _setOwnerOnlyDirectoryPermissions(Directory(entity.path));
      } else if (type == FileSystemEntityType.file) {
        await _setOwnerOnlyPermissions(File(entity.path));
      }
    }
  }

  Future<void> _setOwnerOnlyDirectoryPermissions(Directory directory) async {
    if (Platform.isWindows) {
      await _setWindowsOwnerOnlyAcl(directory.path);
      return;
    }
    try {
      final result = await Process.run('chmod', ['700', directory.path]);
      if (result.exitCode != 0) {
        stderr.writeln(
          'Warning: could not restrict permissions on ${directory.path}: ${result.stderr}',
        );
      }
    } catch (e) {
      stderr.writeln(
        'Warning: could not restrict permissions on ${directory.path}: $e',
      );
    }
  }

  Future<void> _setOwnerOnlyPermissions(File file) async {
    if (Platform.isWindows) {
      await _setWindowsOwnerOnlyAcl(file.path);
      return;
    }
    try {
      final result = await Process.run('chmod', ['600', file.path]);
      if (result.exitCode != 0) {
        stderr.writeln(
          'Warning: could not restrict permissions on ${file.path}: ${result.stderr}',
        );
      }
    } catch (e) {
      stderr.writeln(
        'Warning: could not restrict permissions on ${file.path}: $e',
      );
    }
  }

  Future<void> _setWindowsOwnerOnlyAcl(String path) async {
    final account = _windowsCurrentAccountName();
    if (account == null) {
      stderr.writeln('Warning: could not determine Windows account for $path.');
      return;
    }
    try {
      final result = await Process.run('icacls', [
        path,
        '/inheritance:r',
        '/grant:r',
        '$account:(F)',
      ]);
      if (result.exitCode != 0) {
        stderr.writeln(
          'Warning: could not restrict permissions on $path: ${result.stderr}',
        );
      }
    } catch (e) {
      stderr.writeln('Warning: could not restrict permissions on $path: $e');
    }
  }

  String? _windowsCurrentAccountName() {
    final username = Platform.environment['USERNAME']?.trim();
    if (username == null || username.isEmpty) {
      return null;
    }
    final domain = Platform.environment['USERDOMAIN']?.trim();
    if (domain == null || domain.isEmpty) {
      return username;
    }
    return '$domain\\$username';
  }

  Future<void> _extractArchive(File archive, Directory destination) async {
    await const ArchiveExtractionGuard().extract(
      archive: archive,
      destination: destination,
    );
  }

  String _relative(String path) {
    return _relativeTo(root.absolute.path, path);
  }

  String _relativeTo(String base, String path) {
    final normalizedBase = Directory(base).absolute.path;
    final normalizedRoot = root.absolute.path;
    final normalizedPath = File(path).absolute.path;
    if (_pathIsWithinOrSame(normalizedPath, normalizedBase)) {
      final relative = normalizedPath.substring(normalizedBase.length);
      final trimmed = relative.startsWith(Platform.pathSeparator)
          ? relative.substring(1)
          : relative;
      return _portableRelativePath(trimmed);
    }
    if (_pathIsWithinOrSame(normalizedPath, normalizedRoot)) {
      final relative = normalizedPath.substring(normalizedRoot.length);
      final trimmed = relative.startsWith(Platform.pathSeparator)
          ? relative.substring(1)
          : relative;
      return _portableRelativePath(trimmed);
    }
    throw StateError('Path is outside BenchVault-managed roots.');
  }

  String _portableRelativePath(String path) {
    return _portablePathSegments(path).join('/');
  }

  String _timestamp() {
    final now = DateTime.now().toUtc();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${now.year}${two(now.month)}${two(now.day)}_${two(now.hour)}${two(now.minute)}${two(now.second)}Z';
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }
    const units = ['KB', 'MB', 'GB', 'TB'];
    var value = bytes / 1024.0;
    var unitIndex = 0;
    while (value >= 1024 && unitIndex < units.length - 1) {
      value /= 1024;
      unitIndex += 1;
    }
    final digits = value >= 10 ? 0 : 1;
    return '${value.toStringAsFixed(digits)} ${units[unitIndex]}';
  }

  String _safeAttachmentFileName(String value) {
    final cleaned = value
        .replaceAll(RegExp(r'[\\/\x00-\x1F]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .trim();
    return cleaned.isEmpty ? 'attachment' : cleaned;
  }

  Future<File> _uniqueDestinationFile(
    Directory destination,
    String fileName,
  ) async {
    final dot = fileName.lastIndexOf('.');
    final hasExtension = dot > 0 && dot < fileName.length - 1;
    final stem = hasExtension ? fileName.substring(0, dot) : fileName;
    final extension = hasExtension ? fileName.substring(dot) : '';
    for (var index = 0; index < 10000; index++) {
      final candidateName = index == 0
          ? fileName
          : '$stem (${index.toString()})$extension';
      final candidate = File(_join(destination.path, candidateName));
      if (!await candidate.exists()) {
        return candidate;
      }
    }
    throw StateError('Could not choose a unique restored attachment name.');
  }
}

String _safePathComponent(String value, {required String fallback}) {
  final cleaned = value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9._-]+'), '_')
      .replaceAll(RegExp(r'_+'), '_')
      .replaceAll(RegExp(r'^_|_$'), '');
  return cleaned.isEmpty ? fallback : cleaned;
}

Directory _findProjectRoot() {
  final configuredRoot = Platform.environment['BENCHVAULT_PROJECT_ROOT'];
  if (configuredRoot != null && configuredRoot.trim().isNotEmpty) {
    return Directory(configuredRoot).absolute;
  }

  var current = Directory.current.absolute;
  for (var i = 0; i < 8; i++) {
    if (File(_join(current.path, 'pubspec.yaml')).existsSync() &&
        File(
          _join(
            current.path,
            'docs',
            'developer',
            'labarchives_gov_api_reference.md',
          ),
        ).existsSync()) {
      return current;
    }
    final parent = current.parent;
    if (parent.path == current.path) {
      break;
    }
    current = parent;
  }
  if (Platform.isWindows) {
    final appData = Platform.environment['APPDATA'];
    if (appData != null && appData.isNotEmpty) {
      return Directory(_join(appData, 'BenchVault')).absolute;
    }
    final userProfile = Platform.environment['USERPROFILE'];
    if (userProfile != null && userProfile.isNotEmpty) {
      return Directory(
        _join(userProfile, 'AppData', 'Roaming', 'BenchVault'),
      ).absolute;
    }
  }
  final home = Platform.environment['HOME'];
  if (home != null && home.isNotEmpty) {
    if (Platform.isMacOS) {
      return Directory(
        _join(home, 'Library', 'Application Support', 'BenchVault'),
      ).absolute;
    }
    if (Platform.isIOS) {
      return Directory(_join(home, 'Documents', 'BenchVault')).absolute;
    }
    return Directory(_join(home, '.benchvault')).absolute;
  }
  return Directory.current.absolute;
}

String _join(
  String first, [
  String? second,
  String? third,
  String? fourth,
  String? fifth,
  String? sixth,
  String? seventh,
  String? eighth,
]) {
  final parts = <String>[first];
  for (final part in [second, third, fourth, fifth, sixth, seventh, eighth]) {
    if (part != null && part.isNotEmpty) {
      parts.add(part);
    }
  }
  return parts.join(Platform.pathSeparator);
}

String _oneLine(String value) {
  return value.replaceAll(RegExp(r'\s+'), ' ').trim();
}

String _csv(String value) {
  final escaped = value
      .replaceAll(RegExp(r'[\r\n]+'), ' ')
      .replaceAll('"', '""');
  return '"$escaped"';
}

const _openXmlExtensions = {
  '.docx',
  '.xlsx',
  '.xlsm',
  '.xlsb',
  '.pptx',
  '.ppsx',
};

const _officePreviewExtensions = {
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

const _browserImagePreviewExtensions = {
  '.png',
  '.jpg',
  '.jpeg',
  '.gif',
  '.webp',
  '.bmp',
};

const _archivePreviewExtensions = {
  '.zip',
  '.7z',
  '.tar',
  '.gz',
  '.tgz',
  '.bz2',
  '.xz',
};

const _molecularBinaryPreviewExtensions = {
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

const _chemicalBinaryPreviewExtensions = {'.cdx', '.skc'};

const _mediaPreviewExtensions = {
  '.mp3',
  '.wav',
  '.m4a',
  '.aac',
  '.mp4',
  '.mov',
  '.m4v',
  '.avi',
};
