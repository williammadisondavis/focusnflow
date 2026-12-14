# Rooms and course groups

William owns this milestone. Current package is for local testing. No live
Cloud Functions deployment or room/group verification is claimed yet.

## Run locally

Install cloud_functions in Flutter, unpack the package and run the configuration
helper. Install the functions dependencies. The live project remains on Spark.

Terminal 1, leave running:

```bash
firebase emulators:start --config firebase.local.json --project demo-focusnflow --only auth,firestore,functions
```

Terminal 2:

```bash
npm --prefix functions run seed:local
flutter run -d emulator-5554 --dart-define=USE_FIREBASE_EMULATORS=true
```

Only this Android emulator build uses host 10.0.2.2. A physical phone needs a
different reachable host; that environment is not configured by this package.
The named local Firebase app has project ID demo-focusnflow. Auth, Firestore
and Functions all point to local emulators. Normal flutter run keeps the live
Firebase app and its existing sign-in session. Never deploy the demo project.
Local Google sign in is disabled. Use the seeded email/password accounts.

Local accounts: student1@example.com, student2@example.com, student3@example.com.
Password for these local-only accounts: FocusDemo123!
Student 1 is the occupancy publisher. Accounts are synthetic and verified in
the Auth emulator, not by actual email delivery. Restarting emulators without
export/import loses local data; reseed to recreate it. Re-running seed preserves
existing preferences and room metadata/status, but restores these demo accounts
and their access flags. Do not run seed while evaluating revoked-access cases.

## Rooms acceptance criteria (F2, C1)

- Authenticated campus/demo users see a schematic map and room list.
- Filters use room capacity and amenities, including no-match boundaries.
- Occupancy source is labeled simulated everywhere.
- Full means occupancy at least capacity; unavailable is a separate flag.
- Reports older than five minutes are stale, exactly five minutes is current.
- Missing, negative, or implausibly future reports are unknown.
- Cached data is labeled and report age remains visible.
- Only the authorized publisher can call the server controls. Clients cannot
  write room metadata or occupancy directly, even if their UI is changed.

Seed contains five rooms: available, full, stale, missing and unavailable.
Open a room as student 1 and publish fresh/full/stale/unknown/unavailable.
Confirm another app instance receives each status. Close the publisher or
stop publishing and observe timestamps aging; there is no automatic sensor.
The floor plan is a synthetic schematic, not an official campus map.

## Group acceptance criteria (F3, C2)

- Discovery is by a stable saved course ID, with newest groups first.
- Create validates name and capacity 2–12, and checks the user's saved course.
- Repeating the same owner/course/name/capacity returns the same group.
- Join checks capacity and creates membership/count in one server transaction.
- Duplicate joins do not increase the count.
- Members can leave. Only owners remove others. Owners cannot leave or remove
  themselves until an ownership-transfer/deletion workflow is implemented.
- Membership lives in groups/{groupId}/members/{uid}. Clients cannot forge it.
- Only members list other members; a user can check their own membership.
- Failed requests show an error and allow retry. Callable timeout is 15 seconds;
  a timed-out request might still complete. Create/join/remove are idempotent
  for the same inputs, and Firestore listeners show the eventual state.

The backend does authorization and validation again because Admin SDK writes
bypass rules. All transaction reads occur before writes. Counters are protected
against simultaneous joins. Group names and member display names are demo data;
email and contact preferences are not copied into the group.

## Server architecture

Flutter screens -> shared callable adapter -> Functions -> campus service ->
Firestore transaction -> room/group listeners.

The campus service is shared by callables and emulator integration tests.
Functions are in us-east1, use Node 22, minInstances 0 and maxInstances 2.
Live deployment is postponed until a billing decision. These callables do not
replace the two required Firestore notification triggers; those are still due
with chat/session notifications.

Production requires functions configuration, deployed group indexes/rules,
explicit publisher approval, and a permitted billing plan. No deployment is
performed by the setup script. Existing private-preferences rules are retained.
The groups courseId/createdAt index is merged without deleting other indexes.

## Automated verification

With the long-running emulators stopped, from project root:

```bash
firebase emulators:exec --config firebase.local.json --project demo-focusnflow --only firestore "npm --prefix tests/firestore test && npm --prefix functions run test:emulator"
```

The rule test files run serially because each clears the emulator database.
They cover private preferences plus read/write denial for shared room/group
records and member-only access. Server tests cover simultaneous final-seat
joins, duplicates, owner removal, member exit, invalid inputs and authorization.
Server tests invoke the service layer, not the callable transport. The device
demo must still verify Firebase token/callable wiring and visible error states.
Flutter tests add exact room-capacity and report-age boundaries.

Before push 3: record actual analysis/test output and normal, denied, boundary,
offline/reconnect results. Pending evidence is not a passing result. The earlier
test dependency audit findings remain open until separately reviewed.

## Repeatable device check

1. Sign in locally as student 1. Confirm all five seeded room states and filters.
2. Create a CS101 group with capacity 2. Repeat the same create: one group.
3. Sign out; use student 2 and join. Count becomes 2. Repeat join: count stays 2.
4. Student 3 cannot join the full group. Student 2 can leave, freeing a seat.
5. Student 1 removes a joined member. That member loses member-list access.
6. Stop local Functions; a join/publish request fails visibly. Restart and retry.
7. Disconnect a loaded room view; cached data/age are visible. Reconnect and
   confirm a fresh published report. A sign-out/cold start has stricter demo
   access checks and can require a server connection.

A later two-instance recording is still needed for live cross-client updates.
Chat, scheduling and shared timer behavior are not part of this package.

Sources for SDK behavior:
- https://firebase.google.com/docs/functions/callable
- https://firebase.google.com/docs/firestore/manage-data/transactions
- https://firebase.google.com/docs/emulator-suite/connect_and_prototype
