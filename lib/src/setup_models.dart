class LocalSetupStatus {
  const LocalSetupStatus({
    required this.hasCredentials,
    required this.hasUserAccess,
    required this.hasNotebookIndex,
    required this.notebookCount,
  });

  final bool hasCredentials;
  final bool hasUserAccess;
  final bool hasNotebookIndex;
  final int notebookCount;

  bool get isReady => hasCredentials && hasUserAccess && hasNotebookIndex;
}

class LabArchivesSetupInput {
  const LabArchivesSetupInput({
    required this.email,
    required this.accessId,
    required this.accessKey,
    required this.backupRootPath,
    this.authCode,
    this.openAiApiKey,
    this.openAiModel,
  });

  final String email;
  final String accessId;
  final String accessKey;
  final String backupRootPath;
  final String? authCode;
  final String? openAiApiKey;
  final String? openAiModel;
}

class UserAccessSnapshot {
  const UserAccessSnapshot({
    required this.uid,
    required this.notebooks,
    required this.rawXml,
  });

  final String uid;
  final List<NotebookAccess> notebooks;
  final String rawXml;
}

class NotebookAccess {
  const NotebookAccess({
    required this.name,
    required this.nbid,
    required this.isDefault,
  });

  final String name;
  final String nbid;
  final bool isDefault;
}

enum BackupFrequency {
  daily,
  weekly;

  String get label {
    switch (this) {
      case BackupFrequency.daily:
        return 'Daily';
      case BackupFrequency.weekly:
        return 'Weekly';
    }
  }
}

class BackupSchedule {
  const BackupSchedule({
    required this.enabled,
    required this.frequency,
    required this.minutesAfterMidnight,
    required this.weekday,
  });

  factory BackupSchedule.disabled() {
    return const BackupSchedule(
      enabled: false,
      frequency: BackupFrequency.daily,
      minutesAfterMidnight: 2 * 60,
      weekday: DateTime.monday,
    );
  }

  factory BackupSchedule.fromJson(Map<String, Object?> json) {
    final frequencyName = json['frequency'] as String?;
    return BackupSchedule(
      enabled: json['enabled'] == true,
      frequency: BackupFrequency.values.firstWhere(
        (value) => value.name == frequencyName,
        orElse: () => BackupFrequency.daily,
      ),
      minutesAfterMidnight: _intInRange(
        json['minutesAfterMidnight'],
        min: 0,
        max: 1439,
        fallback: 2 * 60,
      ),
      weekday: _intInRange(
        json['weekday'],
        min: DateTime.monday,
        max: DateTime.sunday,
        fallback: DateTime.monday,
      ),
    );
  }

  final bool enabled;
  final BackupFrequency frequency;
  final int minutesAfterMidnight;
  final int weekday;

  Map<String, Object?> toJson() {
    return {
      'enabled': enabled,
      'frequency': frequency.name,
      'minutesAfterMidnight': minutesAfterMidnight,
      'weekday': weekday,
    };
  }

  BackupSchedule copyWith({
    bool? enabled,
    BackupFrequency? frequency,
    int? minutesAfterMidnight,
    int? weekday,
  }) {
    return BackupSchedule(
      enabled: enabled ?? this.enabled,
      frequency: frequency ?? this.frequency,
      minutesAfterMidnight: minutesAfterMidnight ?? this.minutesAfterMidnight,
      weekday: weekday ?? this.weekday,
    );
  }

  DateTime nextRunAfter(DateTime now) {
    var candidate = DateTime(
      now.year,
      now.month,
      now.day,
      minutesAfterMidnight ~/ 60,
      minutesAfterMidnight % 60,
    );
    if (frequency == BackupFrequency.weekly) {
      final daysUntil = (weekday - candidate.weekday) % 7;
      candidate = candidate.add(Duration(days: daysUntil));
    }
    if (!candidate.isAfter(now)) {
      candidate = candidate.add(
        frequency == BackupFrequency.daily
            ? const Duration(days: 1)
            : const Duration(days: 7),
      );
    }
    return candidate;
  }
}

class BackupSettings {
  const BackupSettings({
    required this.schedule,
    required this.backupRootPath,
    this.selectedNotebookNbids,
  });

  factory BackupSettings.defaults(String backupRootPath) {
    return BackupSettings(
      schedule: BackupSchedule.disabled(),
      backupRootPath: backupRootPath,
    );
  }

  factory BackupSettings.fromJson(
    Map<String, Object?> json, {
    required String defaultBackupRootPath,
  }) {
    final scheduleJson = json['schedule'];
    final backupRootPath = json['backupRootPath'];
    final selectedNotebookNbids = json['selectedNotebookNbids'];
    return BackupSettings(
      schedule: scheduleJson is Map<String, Object?>
          ? BackupSchedule.fromJson(scheduleJson)
          : BackupSchedule.disabled(),
      backupRootPath:
          backupRootPath is String && backupRootPath.trim().isNotEmpty
          ? backupRootPath.trim()
          : defaultBackupRootPath,
      selectedNotebookNbids: selectedNotebookNbids is List<Object?>
          ? _cleanNotebookNbids(selectedNotebookNbids)
          : null,
    );
  }

  final BackupSchedule schedule;
  final String backupRootPath;
  final List<String>? selectedNotebookNbids;

  bool get backsUpAllNotebooks => selectedNotebookNbids == null;

  Map<String, Object?> toJson() {
    return {
      'schedule': schedule.toJson(),
      'backupRootPath': backupRootPath,
      if (selectedNotebookNbids != null)
        'selectedNotebookNbids': _cleanNotebookNbids(selectedNotebookNbids!),
    };
  }

  BackupSettings copyWith({
    BackupSchedule? schedule,
    String? backupRootPath,
    List<String>? selectedNotebookNbids,
    bool backupAllNotebooks = false,
  }) {
    return BackupSettings(
      schedule: schedule ?? this.schedule,
      backupRootPath: backupRootPath ?? this.backupRootPath,
      selectedNotebookNbids: backupAllNotebooks
          ? null
          : selectedNotebookNbids ?? this.selectedNotebookNbids,
    );
  }
}

List<String> _cleanNotebookNbids(Iterable<Object?> values) {
  final seen = <String>{};
  final clean = <String>[];
  for (final value in values) {
    final text = value?.toString().trim() ?? '';
    if (text.isEmpty || seen.contains(text)) {
      continue;
    }
    seen.add(text);
    clean.add(text);
  }
  return clean;
}

int _intInRange(
  Object? value, {
  required int min,
  required int max,
  required int fallback,
}) {
  if (value is int && value >= min && value <= max) {
    return value;
  }
  if (value is num) {
    final rounded = value.round();
    if (rounded >= min && rounded <= max) {
      return rounded;
    }
  }
  return fallback;
}
