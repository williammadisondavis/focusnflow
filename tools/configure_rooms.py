"""Merge room/group indexes and local Android network settings."""
import json
from pathlib import Path
import re

root = Path(__file__).resolve().parent.parent
path = root / 'firestore.indexes.json'
indexes = json.loads(path.read_text()) if path.exists() else {'indexes': [], 'fieldOverrides': []}
index = {'collectionGroup': 'groups', 'queryScope': 'COLLECTION', 'fields': [
    {'fieldPath': 'courseId', 'order': 'ASCENDING'}, {'fieldPath': 'createdAt', 'order': 'DESCENDING'}]}
if index not in indexes.setdefault('indexes', []):
    indexes['indexes'].append(index)
path.write_text(json.dumps(indexes, indent=2) + '\n')
path = root / 'android/app/src/debug/AndroidManifest.xml'
text = path.read_text()
if 'android:usesCleartextTraffic' not in text:
    if '<application' in text:
        raise SystemExit('Existing debug application settings found; review before changing network settings.')
    text = text.replace('</manifest>', '    <application android:usesCleartextTraffic="true" />\n</manifest>')
    path.write_text(text)
path = root / 'lib/auth/auth_repository.dart'
text = path.read_text()
marker = 'Local demo uses email sign in.'
if marker not in text:
    pattern = r'(Future<void> signInWithGoogle\(\)\s*=>\s*_run\(\(\) async \{)'
    replacement = r"\1\n    if (const bool.fromEnvironment('USE_FIREBASE_EMULATORS')) {\n      throw const AuthFailure('Local demo uses email sign in. Use the live app for Google sign in.');\n    }"
    text, count = re.subn(pattern, replacement, text, count=1)
    if count != 1:
        raise SystemExit('Google method could not be updated. Send the auth repository file for review.')
    path.write_text(text)
print('Group index merged; debug-only emulator traffic enabled; local Google sign in disabled.')

config_path = root / 'firebase.json'
config = json.loads(config_path.read_text()) if config_path.exists() else {}
functions = config.get('functions')
if functions is None:
    config['functions'] = [{'source': 'functions', 'codebase': 'campus'}]
elif not isinstance(functions, list) or not any(item.get('source') == 'functions' for item in functions):
    raise SystemExit('Existing Functions configuration needs review; no deployment was performed.')
config_path.write_text(json.dumps(config, indent=2) + '\n')
print('Functions configuration merged. Nothing was deployed.')
