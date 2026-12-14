"""Collect the already-built APK and tracked source without changing the app."""
from pathlib import Path
import shutil
import subprocess
import zipfile

root=Path(__file__).resolve().parent.parent
apk=root/'build/app/outputs/flutter-apk/app-debug.apk'
if not apk.is_file():
    raise SystemExit('Build the local demo APK first. See README.md.')
destination=Path.home()/'Desktop/FocusNFlow_Submission'
destination.mkdir(parents=True,exist_ok=True)
shutil.copy2(apk,destination/'FocusNFlow_Local_Demo.apk')
tracked=subprocess.check_output(['git','ls-files','-z'],cwd=root).decode().split('\0')
with zipfile.ZipFile(destination/'FocusNFlow_Source.zip','w',zipfile.ZIP_DEFLATED) as bundle:
    for name in tracked:
        path=root/name
        if not name or not path.is_file():
            continue
        if any(part in {'.local-data','node_modules','.git'} for part in path.parts):
            continue
        bundle.write(path,arcname='focusnflow/'+name)
(destination/'READ_FIRST.txt').write_text('The APK uses the Android emulator and local Firebase services. Follow the source README to start the backend. Presentation and recording are separate deliverables.\n')
print('Saved APK and tracked source to:',destination)
print('APK size:',round(apk.stat().st_size/1024/1024,1),'MB')
