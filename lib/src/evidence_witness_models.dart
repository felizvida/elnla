enum EvidenceWitnessPayload {
  certificationEmailBody,
  manifestHashOnly,
  sealJson,
  fullBackupBundle;

  String get id {
    return switch (this) {
      EvidenceWitnessPayload.certificationEmailBody =>
        'certification_email_body',
      EvidenceWitnessPayload.manifestHashOnly => 'manifest_hash_only',
      EvidenceWitnessPayload.sealJson => 'seal_json',
      EvidenceWitnessPayload.fullBackupBundle => 'full_backup_bundle',
    };
  }

  String get label {
    return switch (this) {
      EvidenceWitnessPayload.certificationEmailBody =>
        'Certification email body',
      EvidenceWitnessPayload.manifestHashOnly => 'Manifest hash only',
      EvidenceWitnessPayload.sealJson => 'Evidence seal JSON',
      EvidenceWitnessPayload.fullBackupBundle => 'Full backup bundle',
    };
  }

  bool get includesNotebookContent =>
      this == EvidenceWitnessPayload.fullBackupBundle;
}

enum EvidenceWitnessRoute {
  manualEmailWitness,
  institutionMailbox,
  trustedTimestampAuthority,
  institutionApi,
  immutableFileServerDrop,
  objectLockStorage,
  retentionLibrary,
  transparencyLog,
  offlineWriteOnceMedia;

  String get id {
    return switch (this) {
      EvidenceWitnessRoute.manualEmailWitness => 'manual_email_witness',
      EvidenceWitnessRoute.institutionMailbox => 'institution_mailbox',
      EvidenceWitnessRoute.trustedTimestampAuthority =>
        'trusted_timestamp_authority',
      EvidenceWitnessRoute.institutionApi => 'institution_api',
      EvidenceWitnessRoute.immutableFileServerDrop =>
        'immutable_file_server_drop',
      EvidenceWitnessRoute.objectLockStorage => 'object_lock_storage',
      EvidenceWitnessRoute.retentionLibrary => 'retention_library',
      EvidenceWitnessRoute.transparencyLog => 'transparency_log',
      EvidenceWitnessRoute.offlineWriteOnceMedia => 'offline_write_once_media',
    };
  }

  String get label {
    return switch (this) {
      EvidenceWitnessRoute.manualEmailWitness => 'Manual email witness',
      EvidenceWitnessRoute.institutionMailbox => 'Institution mailbox',
      EvidenceWitnessRoute.trustedTimestampAuthority =>
        'Trusted timestamp authority',
      EvidenceWitnessRoute.institutionApi => 'Institution API',
      EvidenceWitnessRoute.immutableFileServerDrop =>
        'Immutable file-server drop',
      EvidenceWitnessRoute.objectLockStorage => 'Object-lock storage',
      EvidenceWitnessRoute.retentionLibrary => 'Retention library',
      EvidenceWitnessRoute.transparencyLog => 'Append-only transparency log',
      EvidenceWitnessRoute.offlineWriteOnceMedia => 'Offline write-once media',
    };
  }
}

class EvidenceWitnessRouteInfo {
  const EvidenceWitnessRouteInfo({
    required this.route,
    required this.payload,
    required this.controlRequirement,
    required this.implementationNote,
  });

  final EvidenceWitnessRoute route;
  final EvidenceWitnessPayload payload;
  final String controlRequirement;
  final String implementationNote;

  Map<String, Object?> toJson() => {
    'id': route.id,
    'label': route.label,
    'payload': payload.id,
    'payloadLabel': payload.label,
    'includesNotebookContent': payload.includesNotebookContent,
    'controlRequirement': controlRequirement,
    'implementationNote': implementationNote,
  };
}

class EvidenceWitnessPlan {
  const EvidenceWitnessPlan({
    required this.status,
    required this.note,
    required this.routes,
  });

  final String status;
  final String note;
  final List<EvidenceWitnessRouteInfo> routes;

  static EvidenceWitnessPlan futureImplementationPlan() {
    return const EvidenceWitnessPlan(
      status: 'manual_email_available',
      note:
          'BenchVault can prepare a user-sent certification email draft for a verified local backup copy. Automatic institution-controlled witness routes are reserved for future implementation.',
      routes: [
        EvidenceWitnessRouteInfo(
          route: EvidenceWitnessRoute.manualEmailWitness,
          payload: EvidenceWitnessPayload.certificationEmailBody,
          controlRequirement:
              'Recipient mailbox should be outside the notebook owner account; stronger if it belongs to a supervisor, SD, records staff, or a retained shared institutional mailbox.',
          implementationNote:
              'Open a local email draft containing the backup-copy fingerprint and scope note. The user reviews and sends it.',
        ),
        EvidenceWitnessRouteInfo(
          route: EvidenceWitnessRoute.institutionMailbox,
          payload: EvidenceWitnessPayload.sealJson,
          controlRequirement:
              'Mailbox must be institution-owned, retention-protected, and not editable by the notebook owner.',
          implementationNote:
              'Send the seal package as an automatic message; use server receipt time and compliance retention as the witness.',
        ),
        EvidenceWitnessRouteInfo(
          route: EvidenceWitnessRoute.trustedTimestampAuthority,
          payload: EvidenceWitnessPayload.manifestHashOnly,
          controlRequirement:
              'Timestamp authority must be outside the notebook owner control.',
          implementationNote:
              'Submit the manifest hash and store the returned timestamp token beside the backup.',
        ),
        EvidenceWitnessRouteInfo(
          route: EvidenceWitnessRoute.institutionApi,
          payload: EvidenceWitnessPayload.sealJson,
          controlRequirement:
              'API and signing key must be controlled by the institution or records office.',
          implementationNote:
              'Submit the seal JSON and store the signed receipt or log inclusion proof.',
        ),
        EvidenceWitnessRouteInfo(
          route: EvidenceWitnessRoute.immutableFileServerDrop,
          payload: EvidenceWitnessPayload.sealJson,
          controlRequirement:
              'Drop location must be append-only for notebook owners after upload.',
          implementationNote:
              'Copy the seal package to an immutable or records-controlled file share.',
        ),
        EvidenceWitnessRouteInfo(
          route: EvidenceWitnessRoute.objectLockStorage,
          payload: EvidenceWitnessPayload.fullBackupBundle,
          controlRequirement:
              'Bucket/container retention policy must prevent overwrite and delete by notebook owners.',
          implementationNote:
              'Deposit the backup bundle or seal package in object-lock storage when institutional policy permits.',
        ),
        EvidenceWitnessRouteInfo(
          route: EvidenceWitnessRoute.retentionLibrary,
          payload: EvidenceWitnessPayload.sealJson,
          controlRequirement:
              'Library retention policy must preserve versions and prevent owner-controlled deletion.',
          implementationNote:
              'Upload the seal package to a records-managed SharePoint or equivalent retention library.',
        ),
        EvidenceWitnessRouteInfo(
          route: EvidenceWitnessRoute.transparencyLog,
          payload: EvidenceWitnessPayload.manifestHashOnly,
          controlRequirement:
              'Log must be append-only and independently auditable.',
          implementationNote:
              'Submit the manifest hash and store the returned inclusion proof.',
        ),
        EvidenceWitnessRouteInfo(
          route: EvidenceWitnessRoute.offlineWriteOnceMedia,
          payload: EvidenceWitnessPayload.sealJson,
          controlRequirement:
              'Media custody must be controlled by someone other than the notebook owner.',
          implementationNote:
              'Export the seal package to write-once media for formal custody workflows.',
        ),
      ],
    );
  }

  Map<String, Object?> toJson() => {
    'version': 1,
    'status': status,
    'note': note,
    'routes': routes.map((route) => route.toJson()).toList(),
  };
}

enum EvidenceWitnessReceiptStatus {
  notConfigured,
  submitted,
  accepted,
  rejected,
  unavailable;

  String get id {
    return switch (this) {
      EvidenceWitnessReceiptStatus.notConfigured => 'not_configured',
      EvidenceWitnessReceiptStatus.submitted => 'submitted',
      EvidenceWitnessReceiptStatus.accepted => 'accepted',
      EvidenceWitnessReceiptStatus.rejected => 'rejected',
      EvidenceWitnessReceiptStatus.unavailable => 'unavailable',
    };
  }
}

class EvidenceWitnessReceipt {
  const EvidenceWitnessReceipt({
    required this.routeId,
    required this.status,
    required this.sealSha256,
    this.receivedAt,
    this.receiptId,
    this.receiptPath,
    this.message,
  });

  final String routeId;
  final EvidenceWitnessReceiptStatus status;
  final String sealSha256;
  final DateTime? receivedAt;
  final String? receiptId;
  final String? receiptPath;
  final String? message;

  Map<String, Object?> toJson() => {
    'routeId': routeId,
    'status': status.id,
    'sealSha256': sealSha256,
    'receivedAt': receivedAt?.toIso8601String(),
    'receiptId': receiptId,
    'receiptPath': receiptPath,
    'message': message,
  };
}
