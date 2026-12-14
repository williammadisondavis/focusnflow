import json
from pathlib import Path
root=Path(__file__).resolve().parent.parent
for name in ['firebase.local.json','firebase.json']:
    path=root/name
    config=json.loads(path.read_text())
    config['storage']={'rules':'storage.rules'}
    if name=='firebase.local.json':config.setdefault('emulators',{})['storage']={'port':9199}
    path.write_text(json.dumps(config,indent=2)+'\n')
path=root/'tools/start_local.py'
text=path.read_text().replace("'auth,firestore,functions'","'auth,firestore,functions,storage'")
path.write_text(text)
print('Local Storage enabled on port 9199. No live service was deployed.')

manifest=root/'android/app/src/main/AndroidManifest.xml'
text=manifest.read_text()
for key in ['firebase_analytics_collection_enabled','firebase_crashlytics_collection_enabled','firebase_messaging_auto_init_enabled']:
    if key not in text:
        text=text.replace('</application>',f'    <meta-data android:name="{key}" android:value="false" />\n    </application>')
manifest.write_text(text)
print('Monitoring/push auto-init defaults are off; live mode explicitly enables the required SDKs.')
