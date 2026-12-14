# Private preferences and campus access

Owner: William Davis. Implementation supplied; device/rules verification pending.

## Trust boundary

FirebaseStartup enables the campus gate in production. A verified gsu.edu or
student.gsu.edu account qualifies. Other verified accounts need a
campusAccess/{uid} document with approved: true, created by an administrator
through the Firebase Console or trusted server. This is explicit demo approval,
not proof that a Gmail account is a university identity. No client can write
approval documents or read another account's approval document.

Rules repeat verification and campus checks on every preferences request.
Disabling the Flutter gate cannot bypass those rules. Server SDKs and Firebase
Console access use IAM and bypass client rules; never give students project
administrator credentials. A deleted/revoked approval denies subsequent server
requests. The entry gate checks demo approval from the server and offers retry
when offline; it does not permit an offline cold start for a demo account.

## Schema

users/{uid}/private/preferences stores schemaVersion, displayName, courseIds,
availability, timezone, shareContactWithMembers and server updatedAt.
Only the verified, campus-authorized owner can get/create/update/delete it.
All other paths remain denied until subsequent features define their rules.
No list access, arbitrary extra fields or user-supplied roles are allowed.

Each day has enabled, startMinute and endMinute. Values are local weekly wall
times in the selected IANA timezone, not UTC timestamps. Scheduling will expand
these into dated UTC intervals with DST handling when that feature is built.
One same-day interval per day is supported; overnight intervals are excluded.
The UI time picker supports 00:00–23:59. The data model/rules also accept an
endMinute of 1440 for imported/test full-day intervals. Zero-length and reversed
intervals are invalid even for disabled days, which retain a valid default.

The three courses are explicitly synthetic demo data with stable IDs cs101,
cs201 and cs301. These are not official GSU course offerings. This bounded
catalog will be shared by group/task features. Contact sharing defaults off;
the flag records consent only and no contact details are shared yet.

## Loading, offline and concurrency behavior

The editor uses a private document listener and displays cache/pending status.
It waits for a server result on first load when no cached document exists.
It does not overwrite a dirty form as metadata changes. Save uses a complete,
validated document and a server timestamp. Only server acknowledgement is
reported as saved. After 12 seconds the UI states that confirmation is delayed;
the write is not canceled and may synchronize after reconnect. The document
path makes a repeat save idempotent for the same form. Concurrent preference
edits use Firestore last-write-wins; version/conflict UI is not implemented.
Cached private records may remain on the physical device. The app exposes
only the current UID's form and must use synthetic data on shared demo devices.

## Repeatable device checks

1. A verified unapproved Gmail account sees the campus gate, not Home.
2. Administrator approves its UID. Check access again opens Home.
3. Profile > Edit study preferences. Enter Demo Student, select two courses,
   enable a weekday and select a valid start/end. Save until server confirmed.
4. Leave/reopen the editor and relaunch the app; saved values persist.
5. An end before start displays validation and sends no write.
6. With the editor loaded, disconnect and save. Observe cached/pending status
   and delayed confirmation. Reconnect and verify the stored values.
7. Revoke approval and attempt a new server save; access is denied. Reapprove
   for the remaining demo. Revoked already-cached UI is not proof of access.

No additional authentication screenshots are requested. Record observed
outcomes in docs/progress.md. Use a later combined feature demo for evidence.

## Automated checks

Flutter tests cover auth UI and pure preferences validation. Production campus
checks are intentionally not invoked by the fake-auth widget tests; rules tests
exercise the actual backend trust boundary. Emulator-only cases cover campus
owner access, cross-user denial, anonymous/unverified/non-campus denial,
self-approval denial, authorized demo approval, invalid schema/time/course,
exact limits, lookalike domains and revoked access.

From project root, after npm install --prefix tests/firestore:

```bash
firebase emulators:exec --config firebase.test.json --project demo-focusnflow --only firestore "npm --prefix tests/firestore test"
```

Use a compatible Java installation if the emulator asks for one. The tests
require FIRESTORE_EMULATOR_HOST and never fall back to a production endpoint.
Package generation has not run these Flutter/emulator tests. Keep the test
output, expected/actual results and environment versions before claiming pass.

## AI assistance and sources

ChatGPT suggested the preferences model, editor, campus gate, rules and tests.
Accept/reject after review and verification. Suggested data minimization keeps
private preferences separate from public profiles. Exact model not verified.
Sources used for behavior:
- https://firebase.google.com/docs/firestore/security/rules-conditions
- https://firebase.google.com/docs/firestore/manage-data/enable-offline
