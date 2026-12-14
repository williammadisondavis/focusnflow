"""Check local Android Firebase config; add release network permission."""
import json
from pathlib import Path

root = Path(__file__).resolve().parent.parent
config_path = root / 'android/app/google-services.json'
if not config_path.exists():
    raise SystemExit('Missing google-services.json. Run flutterfire configure from the project root.')
config = json.loads(config_path.read_text())
if config.get('project_info', {}).get('project_id') != 'focusnflow-42310':
    raise SystemExit('Wrong Firebase project in google-services.json. Stop and check configuration.')
clients = [c for c in config.get('client', []) if c.get('client_info', {}).get(
    'android_client_info', {}).get('package_name') == 'com.williamdavis.focusnflow']
if len(clients) != 1:
    raise SystemExit('Expected one Android client for com.williamdavis.focusnflow.')
oauth = clients[0].get('oauth_client', [])
if not any(c.get('client_type') == 3 for c in oauth):
    raise SystemExit('Google web OAuth client is missing. Download the refreshed google-services.json '
                     'from Firebase settings into android/app, then run this check again.')
manifest_path = root / 'android/app/src/main/AndroidManifest.xml'
manifest = manifest_path.read_text()
if 'android.permission.INTERNET' not in manifest:
    if '<application' not in manifest:
        raise SystemExit('Manifest application element not found; no changes made.')
    manifest = manifest.replace('<application',
        '<uses-permission android:name="android.permission.INTERNET"/>\n    <application', 1)
    manifest_path.write_text(manifest)
    print('Added Internet permission to the main Android manifest for release builds.')
print('Local config matches FocusNFlow and contains a Google web OAuth client.')
print('This checks configuration only. Device sign-in verification is still required.')
