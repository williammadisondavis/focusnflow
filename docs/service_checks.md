# Remaining service checks

This package adds local Storage and live-project controls. Implementation does
not establish console receipt or push delivery. Mark each result only after
checking the actual service. Live Functions and Storage deployment have not
been authorized; the project is still using the no-cost/local path.

## Storage

The local server now starts Storage on 9199. Profile > Upload demo avatar sends
PNG bytes with progress, then downloads them through authenticated getData.
Gallery selection supports PNG/JPEG/WebP up to 5 MB. Owner-only verified-user
rules protect the path. No public download URL is exposed. Retry is available
after an upload error. This needs a device check plus invalid/unauthorized
Storage emulator checks; image upload is not covered by Firestore rules tests.

## Live mode

Run without USE_FIREBASE_EMULATORS to use the existing live project. Sign in
with the already-approved account. Profile contains service controls. The
live shared backend remains undeployed, so do not claim room/group workflows
are working live. Do not send real private data through demo workflows.

- Remote Config: create boolean seasonal_theme, publish false/true and use
  Refresh Remote Config theme. Teal/indigo is the visible change. Fetch failure
  retains the last setting or false default. Local mode does not fetch it.
- Analytics: custom room_view, group_join, session_accept, focus_complete and
  profile_view requests. No emails, chat/task titles or contact data are logged.
  Use DebugView to check receipt; configure the intended funnel in Analytics.
  A local screen or SDK request is not evidence of dashboard receipt.
- Crashlytics: Force test crash deliberately closes the live app. Restart it,
  then check the report and readable stack in the console. Collection is set
  only in live mode. Obfuscation/symbol upload and captured-report evidence are
  still required for a build using obfuscation.
- FCM: Enable notifications requests permission and stores a token privately.
  One android-current token document per user is supported in this version.
  Course topics are opt-in and carry general announcements only. Server group
  alerts use member tokens, not topics. Foreground messages show an in-app
  notice; background/cold-start taps reopen the group/tab after a server
  membership check. The Cloud Functions push-delivery trigger is supplied,
  but is not deployed or verified on the local-only plan. No device push is
  sent from the emulator. Existing in-app alert records are a separate feature.

Delivery leases prevent concurrent sends; a crash after FCM accepts a message
can still cause a duplicate on retry. Partial FCM failures are counted, not
automatically retried per device. Invalid token cleanup and persistent
client-side notification deduplication are still improvements to make.

## Short installation sequence

Add firebase_storage, image_picker, firebase_remote_config, firebase_analytics,
firebase_crashlytics and firebase_messaging. Run configure_services.py and rerun
flutterfire configure for the live Android app so Crashlytics Gradle setup is
included. Format/analyze/test before launching either mode.

The final report must distinguish SDK code supplied, local behavior verified,
live behavior verified and items still unverified. This package does not turn
the earlier dependency audit findings into a clean audit.
