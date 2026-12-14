import json
from pathlib import Path
root=Path(__file__).resolve().parent.parent
path=root/'firestore.indexes.json'
data=json.loads(path.read_text())
index={'collectionGroup':'tasks','queryScope':'COLLECTION','fields':[
    {'fieldPath':'completed','order':'ASCENDING'},{'fieldPath':'dueAt','order':'ASCENDING'}]}
if index not in data.setdefault('indexes',[]):
    data['indexes'].append(index)
path.write_text(json.dumps(data,indent=2)+'\n')
print('Planner index merged. Nothing deployed.')
