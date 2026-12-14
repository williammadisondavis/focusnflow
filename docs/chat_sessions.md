# Chat and sessions

Package supplied for local testing. Device and emulator outcomes must be
recorded after running the checks. This update keeps the live project on Spark.

## Start

Stop Flutter with q, then stop the local Firebase server with Control+C.
Unpack the update and run tools/configure_study.py. Existing indexes are kept.
Restart with python3 tools/start_local.py. The first restart may reset the old
local sample data, since the previous start command did not export it. Run the
local seeder to restore the demo accounts and two-member CS101 Study Group.

The new start script exports local data to .local-data on shutdown and restores
it on later starts. That directory is ignored by Git. This is emulator data,
not live Firebase data. The same local accounts/password are retained.

Groups > Open study group contains Chat, Sessions and Alerts.

## Chat (F4)

Only current members can read/send. Messages are ordered by confirmed server
timestamp and document ID; pending writes are shown separately at the bottom.
Blank input and more than 1000 characters are rejected by client and rules.
Only the sender can replace their text with a deletion tombstone. Physical
client deletes and sender spoofing are denied. An offline write can remain
pending until reconnect. A pending-send check uses the same document ID to
avoid creating another message after a delayed acknowledgement.

Cached data is labeled. Removing a member blocks later server reads/writes,
but cannot erase data already seen or cached on that device. Use synthetic
messages on shared demo devices. Only the latest 100 messages are displayed;
older-message pagination is not implemented. Pending drafts are not preserved
across app termination, though Firestore may persist a queued write.

## Sessions (F5, C3)

Members propose a room, dated start and duration. Times are stored as UTC
timestamps and displayed in the device timezone. Server checks use each user's
saved IANA timezone and weekly availability. The local defaults are Monday
09:00–17:00 America/New_York; the form starts at the next Monday 10:00.

Rules deny direct session, booking and schedule-version writes. The server:
- validates membership, a 15–180 minute interval and a 30-day horizon;
- rejects unavailable rooms and rooms smaller than current membership;
- checks the proposer's availability/conflicts when proposing;
- checks each accepting member's availability and other accepted bookings;
- prevents overlapping room reservations when the first member accepts;
- allows adjacent sessions that share an endpoint;
- serializes user and room booking changes with version documents;
- rejects stale revisions and makes repeated acceptance idempotent;
- clears earlier acceptances/reservations when the owner or proposer revises;
- releases a departing/removed member's future bookings.

Proposals are not reservations and do not prove every member can attend.
Each member must accept. The room is reserved once at least one member accepts.
The bounded conflict query rejects safely above 50 upcoming booking records.
One same-day weekly availability interval is supported; overnight sessions and
multiple availability blocks per day are not supported. Time estimates are not
claims about actual campus room occupancy. Session cancellation/declining and
calendar integration are not implemented.

## Firestore triggers

onMessageCreated creates generic member alerts. onSessionChanged creates them
for new proposals and revisions. Both use event/recipient IDs and transaction
checks to avoid duplicate alert records if an event is delivered again. They
recheck current membership before creating each alert and exclude the actor.
The Alerts tab reads only the signed-in recipient's records. Alerts contain
IDs/types, not message text or private availability. Reopening a group always
rechecks membership. These are real local Firestore-triggered functions;
FCM device delivery and external deep links are a later integration.

## Check commands

With the long-running server stopped:

```bash
flutter analyze
flutter test
firebase emulators:exec --config firebase.local.json --project demo-focusnflow --only firestore "npm --prefix tests/firestore test && npm --prefix functions run test:emulator"
```

Rules tests cover chat permissions, whitespace and 1000-character boundaries,
tombstones, removed-member denial, client-authority denial and alert privacy.
Backend tests cover overlaps, adjacency, duplicate acceptance, stale revisions,
concurrent acceptance, room conflicts, availability, member cleanup and alert
deduplication. Pure tests check availability endpoints and timezone offsets.
The tests invoke server logic, not the deployed callable transport or event
subscriptions. The device sequence below is still needed to verify wiring.

## Short device sequence

1. Student 1 opens CS101 Study Group and sends a message.
2. Student 2 sees it, replies, and sees a generic message alert.
3. Student 1 deletes their own message; both see the tombstone.
4. Student 1 proposes Monday 10:00–11:00 in r101 and accepts revision 1.
5. Student 2 accepts. Revise to 11:00–12:00 as student 1: acceptance count resets.
6. Student 2 reviews/accepts the new revision; its Alerts tab shows a revision alert.
7. Try an overlapping accepted session, an unavailable time/room and a stale
   revision. Check that errors explain the rejected action.
8. With loaded chat, disconnect and send once. Observe pending status. Reconnect
   and check the send. Remove that member and confirm subsequent access fails.

Record only what actually ran. Storage uploads, shared timer, device push,
Remote Config and monitoring still need their own work and verification.

References:
- https://firebase.google.com/docs/functions/firestore-events
- https://firebase.google.com/docs/firestore/manage-data/transactions
