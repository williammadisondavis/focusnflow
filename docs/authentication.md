# Authentication implementation and verification

Owner: William Davis. F1 is in progress, not complete.

## Current behavior

Firebase initialization has a loading state and a retry screen on failure.
AuthGate listens to userChanges through an injected repository. Signed-out
users see the login form. Unverified accounts see verification controls.
Verified accounts see the development navigation. Sign out removes access.
Passwords and tokens are not written to logs, Firestore, or Analytics.
The Google adapter uses google_sign_in 7 initialization and authenticate.

This package does not grant or implement campus roles. Any verified email
can currently open the development navigation. Campus-domain verification,
server-enforced roles, private preferences and Firestore security tests are
still required before F1 is complete. There are no data reads/writes here.
A Flutter screen gate alone is not a backend authorization boundary.

## Configuration

- Project: focusnflow-42310
- Android package: com.williamdavis.focusnflow
- Enable Email/Password and Google in Authentication.
- Register Android signing SHA-1 and SHA-256 fingerprints.
- Refresh configuration after enabling Google and adding fingerprints.
- Keep the locally generated firebase_options.dart and google-services.json.
- Google setup requires a web OAuth client in google-services.json.
- A different signing key for the final APK requires its own fingerprints.

## Repeatable manual checks

Use an email inbox you control. Never commit passwords or inbox screenshots
that disclose private messages. Fixed fake test addresses are widget data,
not actual Firebase demo accounts.

| ID | Action | Expected | Observed |
| --- | --- | --- | --- |
| AUTH-01 | Clean launch while signed out | Sign-in form; no study navigation | Pending |
| AUTH-02 | Submit invalid email and 5-character password | Validation; no request | Pending |
| AUTH-03 | Register with matching password and real test inbox | Verification screen; email received | Pending |
| AUTH-04 | Relaunch before verification | Verification gate remains | Pending |
| AUTH-05 | Open email link, return, tap I verified my email | Home opens after refreshed account/token | Pending |
| AUTH-06 | Profile: sign out; sign in with correct password | Returns to login then Home | Pending |
| AUTH-07 | Use incorrect password | Generic sign-in failure, no Home | Pending |
| AUTH-08 | Reset password using email field | Neutral confirmation; real email arrives when appropriate | Pending |
| AUTH-09 | Complete Google sign in | Home for verified Google account | Pending |
| AUTH-10 | Cancel Google account selection | Recoverable message; stays signed out | Pending |
| AUTH-11 | Disconnect emulator network; attempt password sign in | Error, no Home; reconnect and retry works | Pending |
| AUTH-12 | Relaunch after successful verified sign in | Session restored; Home opens | Pending |
| AUTH-13 | Confirm all five tabs then sign out | Navigation works; signed-out access removed | Pending |

The six widget tests inject a fake repository. They exercise UI gating,
invalid inputs, a six-character boundary, registration mismatch and failure
recovery. They do not verify actual Firebase, OAuth, email delivery, persisted
sessions, or network behavior. The manual checks cover those integrations.

## Verification status and sources

Package prepared with ChatGPT assistance. Suggested code and tests await
William's local analysis, test run, review and device checks. No execution
results are claimed for this package. The generation environment has no
Flutter or Dart executable. Record actual results in the progress and AI logs
before push 2; complete campus restrictions and preferences first.

References used for API behavior (adapted implementation):
- https://firebase.google.com/docs/auth/flutter/password-auth
- https://firebase.google.com/docs/auth/flutter/manage-users
- https://firebase.google.com/docs/auth/flutter/federated-auth
- https://pub.dev/packages/google_sign_in
