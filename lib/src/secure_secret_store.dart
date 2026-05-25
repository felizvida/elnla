import 'dart:io';

class BenchVaultSecretServices {
  const BenchVaultSecretServices._();

  static const labArchives = 'BenchVault LabArchives';
  static String get legacyLabArchives => '$labArchives GOV';
  static const openAi = 'BenchVault AI Search';
  static const legacyOpenAi = 'BenchVault OpenAI';
}

class BenchVaultSecretAccounts {
  const BenchVaultSecretAccounts._();

  static const labArchivesAccessId = 'labarchives_login_id';
  static const labArchivesAccessKey = 'labarchives_access_key';
  static const legacyLabArchivesAccessId = 'labarchives_gov_login_id';
  static const legacyLabArchivesAccessKey = 'labarchives_gov_access_key';
  static const openAiApiKey = 'ai_search_api_key';
  static const legacyOpenAiApiKey = 'openai_api_key';
}

abstract class SecureSecretStore {
  bool get isAvailable;

  String get storageLabel;

  Future<String?> read({required String service, required String account});

  Future<void> write({
    required String service,
    required String account,
    required String value,
  });

  Future<void> delete({required String service, required String account});
}

class DisabledSecretStore implements SecureSecretStore {
  const DisabledSecretStore();

  @override
  bool get isAvailable => false;

  @override
  String get storageLabel => 'local files';

  @override
  Future<String?> read({
    required String service,
    required String account,
  }) async {
    return null;
  }

  @override
  Future<void> write({
    required String service,
    required String account,
    required String value,
  }) async {
    throw UnsupportedError(
      'Secure secret storage is not available on this platform. '
      'Secret for $service/$account was not saved.',
    );
  }

  @override
  Future<void> delete({
    required String service,
    required String account,
  }) async {}
}

// "ReadOnly" refers to write operations from the CLI: secrets must be written
// via the BenchVault app. The delete() method is intentionally included because
// removing a stale credential from the Keychain is a safe CLI operation.
class MacOSKeychainReadOnlySecretStore implements SecureSecretStore {
  const MacOSKeychainReadOnlySecretStore();

  static bool get isSupported => Platform.isMacOS;

  @override
  bool get isAvailable => isSupported;

  @override
  String get storageLabel => 'macOS Keychain';

  @override
  Future<String?> read({
    required String service,
    required String account,
  }) async {
    if (!isAvailable) {
      return null;
    }
    final result = await Process.run('security', [
      'find-generic-password',
      '-a',
      account,
      '-s',
      service,
      '-w',
    ]);
    if (result.exitCode != 0) {
      return null;
    }
    final value = '${result.stdout}'.trim();
    return value.isEmpty ? null : value;
  }

  @override
  Future<void> write({
    required String service,
    required String account,
    required String value,
  }) async {
    throw StateError(
      'Command-line Keychain writing is disabled; use the BenchVault app to save secrets.',
    );
  }

  @override
  Future<void> delete({
    required String service,
    required String account,
  }) async {
    if (!isAvailable) {
      return;
    }
    await Process.run('security', [
      'delete-generic-password',
      '-a',
      account,
      '-s',
      service,
    ]);
  }
}

class InMemorySecureSecretStore implements SecureSecretStore {
  final Map<String, String> _values = <String, String>{};

  @override
  bool get isAvailable => true;

  @override
  String get storageLabel => 'test secure store';

  @override
  Future<String?> read({
    required String service,
    required String account,
  }) async {
    return _values[_key(service, account)];
  }

  @override
  Future<void> write({
    required String service,
    required String account,
    required String value,
  }) async {
    _values[_key(service, account)] = value;
  }

  @override
  Future<void> delete({
    required String service,
    required String account,
  }) async {
    _values.remove(_key(service, account));
  }

  String _key(String service, String account) => '$service::$account';
}
