# Delivery checklist

Owner: William Davis. Undergraduate track.
Leave items unchecked until implemented and verified.

## Features and challenges

- [ ] F1 Email/password, Google sign in, reset, verified campus access, private preferences
- [ ] F2 Room map/list, capacity/amenity filters, simulated feed, stale/unknown states
- [ ] F3 Groups, capacity transactions, duplicate prevention, owner removal/member exit
- [ ] F4 Member-only chat, server ordering, pending/failure states and deletion tombstones
- [ ] F5 Session proposals, revisions, acceptance, availability and conflict checks
- [ ] F6 Server-controlled shared timer, revision checks, pause/resume and reconnect
- [ ] F7 Explainable planner, deadline-first baseline and fixed evaluation
- [ ] C1 Occupancy changes, capacity boundary, staleness and publisher outage
- [ ] C2 Stable course IDs, duplicate joins, invalid courses and private data denial
- [ ] C3 Adjacent/overlapping sessions, concurrent acceptance and stale revisions
- [ ] C4 Two-client timer comparison, clock changes, stale commands and reconnect

## Required services

- [ ] Authentication and role-based access
- [ ] Firestore, schema, composite indexes and tested security rules
- [ ] Storage, upload progress, image size/type checks and tested rules
- [ ] FCM topics, private alerts, foreground/background/cold-start deep links
- [ ] At least two Firestore-triggered Cloud Functions, with event deduplication
- [ ] Remote Config live toggle and fetch-failure defaults
- [ ] Analytics custom events and dashboard funnel
- [ ] Crashlytics readable test-crash report
- [ ] Featured AI Logic, baseline, fixed cases, metrics, failure and fallback
- [ ] Optional stretch only: App Check

## Evidence

- [ ] Linked issues and attributable commits for every feature/challenge
- [ ] Acceptance criteria and repeatable verification scripts
- [ ] Authorized, invalid/unauthorized, boundary and service-failure cases
- [ ] Actual expected-versus-observed results, including limitations
- [ ] Architecture, security and reproducible setup documentation
- [ ] AI log with accepted/rejected suggestions, sources and verification
- [ ] Review source and staged files for secrets before each push

## Presentation and submission

- [ ] Proposal wireframes compared with final screens and navigation
- [ ] FOC-U1: rooms, group scheduling, timer, conflict, reconnect, stale occupancy, membership
- [ ] FOC-U2: study sequence versus deadline-first, conflicts, balance, uncovered work, fallback
- [ ] UG-03: personally owned Flutter-to-Firestore data flow
- [ ] Visible question IDs, code/diagrams, GitHub links and reproducible results
- [ ] PowerPoint accessible from README
- [ ] Release APK installed and tested; environment and installation instructions documented
- [ ] 20–25 minute video with live explanation, evidence and limitations
- [ ] Repository, video, deck and APK access checked signed out or as grader
- [ ] Repository URL and video URL submitted in iCollege
