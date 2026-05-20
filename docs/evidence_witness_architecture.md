# BenchVault Evidence Witness Architecture

Last reviewed: May 20, 2026.

BenchVault currently creates local tamper-evidence for each backup. This catches
changed, missing, or unexpected protected files before someone relies on a local
copy. It does not make a notebook-owner-controlled computer an independent
records system.

This document preserves the future design for stronger evidence when BenchVault
can use an institution-controlled witness.

BenchVault now also supports a low-friction manual witness route: after a backup
copy verifies locally, the user can choose `Certify Copy` to open a prepared
email draft. Sending that email to a colleague, supervisor, SD, records staff, or
shared institutional mailbox creates an outside timestamped record of the backup
copy fingerprint.

## Core Boundary

If the notebook owner controls every local file, the app installation, the local
clock, the backup folder, and the local seal ledger, no local algorithm can prove
that history was not rewritten. The owner could replace the backup, recompute
hashes, rewrite the manifest, and present a consistent local story.

To resist owner-side tampering in a research misconduct context, BenchVault needs
at least one record the notebook owner cannot rewrite.

## What Future Witnessing Should Prove

A future evidence witness should prove:

- the sealed backup fingerprint existed by a specific time,
- the local backup still matches that fingerprint,
- the witness receipt came from a system outside the notebook owner's control.

It should not claim:

- that the live LabArchives notebook was not changed before backup,
- that BenchVault replaces LabArchives server audit logs or formal sequestration,
- that software alone decides research misconduct or legal admissibility.

Within the app, `certified backup copy` has a narrower meaning: BenchVault has
verified the local backup copy, created a fingerprint seal, and prepared or
recorded a witness path for that seal. This certifies the backup copy, not the
live LabArchives notebook.

Those questions require LabArchives server-side audit logs, revision history,
export records, access logs, and institution-managed chain of custody.

## Evidence Seal Package

Future implementations should produce an `evidence_seal.json` package derived
from the existing integrity manifest. It should contain:

- backup ID,
- notebook ID and notebook name when available,
- owner email or UID when available,
- backup UTC time,
- app version and platform,
- protected file count and total bytes,
- relative path, byte count, and SHA-256 for each protected file,
- a Merkle root or canonical file-set hash,
- the integrity manifest SHA-256,
- previous local seal hash,
- witness route status,
- witness receipts when configured.

The seal package should not contain LabArchives credentials, OpenAI keys, local
absolute paths, raw notebook contents, or raw attachment contents unless the
chosen route explicitly archives the full backup bundle under institution
control.

## Witness Routes To Keep Open

BenchVault should support multiple routes because different institutions will
have different records systems.

| Route | Normal payload | External control required | Notes |
| --- | --- | --- | --- |
| Manual email witness | Certification email body | Recipient mailbox should be outside the notebook owner account. Stronger if sent to a supervisor, SD, records staff, or retained shared institutional mailbox. | Implemented first. BenchVault opens a draft; the user reviews and sends it. |
| Institution mailbox | Seal JSON | Mailbox must be institution-owned, retention-protected, and not editable by the notebook owner. | Simple first witness when no API exists. Server receipt time becomes useful evidence. |
| Trusted timestamp authority | Manifest hash only | Timestamp service must be outside the notebook owner's control. | Privacy-preserving. Proves a hash existed by a time, not that it came honestly from LabArchives. |
| Institution API | Seal JSON | API and signing key must be controlled by records, IT, or another institutional unit. | Best long-term route for automated receipts, policy checks, and audit dashboards. |
| Immutable file-server drop | Seal JSON | File share must be append-only after upload for notebook owners. | Works with existing storage if permissions and retention are configured correctly. |
| Object-lock storage | Seal JSON or full backup bundle | Bucket/container retention must prevent owner overwrite and delete. | Strong route for copying the whole backup or just the seal package. |
| Retention library | Seal JSON | Records-managed library must preserve versions and prevent owner-controlled deletion. | SharePoint or equivalent retention libraries fit this model. |
| Append-only transparency log | Manifest hash only | Log must be append-only and independently auditable. | Useful when the institution wants public or internal inclusion proofs. |
| Offline write-once media | Seal JSON | Media custody must be controlled by someone other than the notebook owner. | Low-tech option for formal custody handoff. |

## Minimum External Dependency

The smallest useful feature is the current manual email witness:

1. Verify the selected local backup copy.
2. Export the local audit packet and hash anchor.
3. Open a prepared email containing the backup-copy fingerprint and scope note.
4. Let the user send it to a colleague, supervisor, SD, records staff, or shared
   institutional mailbox.

This produces a practical outside witness record without requiring BenchVault to
access an email server directly.

The smallest useful automated future feature is:

1. Create the local integrity manifest as BenchVault does today.
2. Create a canonical evidence seal from that manifest.
3. Submit only the seal hash or seal JSON to one configured witness route.
4. Store the witness receipt beside the backup.
5. Show the witness state in the viewer.

This keeps notebook contents local unless an institution explicitly configures a
full-backup custody route.

## Verification States

The viewer should distinguish these states:

- `Unsealed`: no integrity manifest exists.
- `Local seal`: local manifest and local ledger verify, but no outside witness.
- `Email draft prepared`: the user opened or copied a certification email for a
  verified local backup copy.
- `Witness pending`: local seal exists and external submission has not completed.
- `Witnessed`: local seal verifies and at least one external receipt verifies.
- `Institution archived`: the full backup or seal package is stored under
  institution-controlled retention or WORM policy.
- `Warning`: local files, local seal, witness receipt, or witness lookup do not
  match.

The UI may call a verified local backup a `certified backup copy` only when it
also states the scope: the certification applies to the local backup copy, not
the live LabArchives notebook. Stronger states such as `email witnessed` or
`institution witnessed` should be shown separately.

## Current Software Hook

The current code records the witness model in integrity manifests and audit
exports as `evidenceWitnessPlan`. Its current status is
`manual_email_available`: manual certification email drafts are implemented, and
automated external witness routes remain planned. The field lists route IDs and
payload expectations so future work can add submissions and receipts without
changing the basic backup record shape.

Future implementation should add:

- `evidence_seal.json` generation,
- platform-backed local signing where available,
- route-specific witness submitters,
- witness receipts stored as relative paths,
- viewer verification of local files, local signature, witness receipt, and
  witness inclusion/timestamp.

## Operational Policy Questions

Before enabling any route, the institution should decide:

- who controls the witness destination,
- who can delete or modify witnessed records,
- how long witness records are retained,
- whether only hashes may leave the computer,
- whether full backup bundles may be deposited,
- how witness receipts are retrieved during review,
- how this evidence is combined with LabArchives audit logs and formal
  sequestration.
