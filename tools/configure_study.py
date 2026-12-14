"""Add study indexes and ignore local emulator exports."""
import json
from pathlib import Path

root = Path(__file__).resolve().parent.parent
path = root / 'firestore.indexes.json'
data = json.loads(path.read_text()) if path.exists() else {'indexes': [], 'fieldOverrides': []}
indexes = [
    {'collectionGroup': 'notifications', 'queryScope': 'COLLECTION', 'fields': [
        {'fieldPath': 'recipientUid', 'order': 'ASCENDING'},
        {'fieldPath': 'groupId', 'order': 'ASCENDING'},
        {'fieldPath': 'createdAt', 'order': 'DESCENDING'}]},
    {'collectionGroup': 'bookings', 'queryScope': 'COLLECTION', 'fields': [
        {'fieldPath': 'groupId', 'order': 'ASCENDING'}, {'fieldPath': 'endAt', 'order': 'ASCENDING'}]},
]
for index in indexes:
    if index not in data.setdefault('indexes', []):
        data['indexes'].append(index)
path.write_text(json.dumps(data, indent=2) + '\n')
ignore = root / '.gitignore'
text = ignore.read_text() if ignore.exists() else ''
if '.local-data/' not in text.splitlines():
    ignore.write_text(text.rstrip() + '\n.local-data/\n')
print('Study indexes merged. Local emulator exports excluded from Git.')
