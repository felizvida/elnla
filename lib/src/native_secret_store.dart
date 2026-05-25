import 'dart:io';

import 'package:flutter/services.dart';

import 'secure_secret_store.dart';

class NativeSecretStore implements SecureSecretStore {
  const NativeSecretStore();

  static const _channel = MethodChannel('benchvault/native_secrets');

  @override
  bool get isAvailable =>
      Platform.isMacOS || Platform.isIOS || Platform.isWindows;

  @override
  String get storageLabel {
    if (Platform.isMacOS) {
      return 'macOS Keychain';
    }
    if (Platform.isIOS) {
      return 'iPadOS Keychain';
    }
    if (Platform.isWindows) {
      return 'Windows Credential Manager';
    }
    return 'local files';
  }

  @override
  Future<String?> read({
    required String service,
    required String account,
  }) async {
    if (!isAvailable) {
      return null;
    }
    try {
      final value = await _channel.invokeMethod<String>('read', {
        'service': service,
        'account': account,
      });
      return value == null || value.isEmpty ? null : value;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> write({
    required String service,
    required String account,
    required String value,
  }) async {
    if (!isAvailable) {
      return;
    }
    try {
      await _channel.invokeMethod<void>('write', {
        'service': service,
        'account': account,
        'value': value,
      });
    } on MissingPluginException {
      throw StateError('Native secret storage is unavailable.');
    } on PlatformException catch (error) {
      throw StateError(error.message ?? 'Could not write secret.');
    }
  }

  @override
  Future<void> delete({
    required String service,
    required String account,
  }) async {
    if (!isAvailable) {
      return;
    }
    try {
      await _channel.invokeMethod<void>('delete', {
        'service': service,
        'account': account,
      });
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }
}
