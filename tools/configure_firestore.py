"""Merge Firestore settings without deleting FlutterFire configuration."""
import json
from pathlib import Path

root = Path(__file__).resolve().parent.parent
path = root / 'firebase.json'
config = json.loads(path.read_text()) if path.exists() else {}
existing = config.get('firestore')
if isinstance(existing, list):
    raise SystemExit('Multiple-database configuration found. Stop for manual review.')
firestore = dict(existing or {})
firestore.update({'rules': 'firestore.rules', 'indexes': 'firestore.indexes.json'})
config['firestore'] = firestore
emulators = config.setdefault('emulators', {})
emulators.setdefault('firestore', {'port': 8080})
emulators.setdefault('ui', {'enabled': True, 'port': 4000})
emulators.setdefault('singleProjectMode', True)
path.write_text(json.dumps(config, indent=2) + '\n')
indexes = root / 'firestore.indexes.json'
if not indexes.exists():
    indexes.write_text(json.dumps({'indexes': [], 'fieldOverrides': []}, indent=2) + '\n')
print('Firestore configuration merged. Existing FlutterFire settings preserved.')

ignore = root / '.gitignore'
text = ignore.read_text() if ignore.exists() else ''
for entry in ['node_modules/', '__pycache__/', '.firebase/', 'firestore-debug.log', 'ui-debug.log', 'firebase-debug*.log']:
    if entry not in text.splitlines():
        text += '\n' + entry
ignore.write_text(text.rstrip() + '\n')
marker = '## Authentication verified; preferences package supplied'
notes = {
    'docs/progress.md': '\n' + marker + '\nWilliam confirmed email verification, sign out, password sign in and Google sign in on Android. Six auth widget tests passed. Preferences and campus authorization tests are pending.\n',
    'AI_Usage_Log.md': '\n' + marker + '\nAuthentication suggestions were accepted after device checks. Analyzer brace suggestions were applied locally. New AI-assisted code: private preferences, campus/demo access, Firestore rules and tests. Review and verification pending for this update. No credentials were required to generate it.\n',
}
for relative, note in notes.items():
    log = root / relative
    log.parent.mkdir(parents=True, exist_ok=True)
    previous = log.read_text() if log.exists() else ''
    if marker not in previous:
        log.write_text(previous + note)
print('Dependency caches excluded from Git; progress and AI logs appended without replacing history.')
