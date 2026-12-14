"""Start all local services, restoring and exporting local demo data."""
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parent.parent
command = ['firebase', 'emulators:start', '--config', 'firebase.local.json',
           '--project', 'demo-focusnflow', '--only', 'auth,firestore,functions,storage',
           '--export-on-exit', '.local-data']
if (root / '.local-data/firebase-export-metadata.json').exists():
    command += ['--import', '.local-data']
process = subprocess.Popen(command, cwd=root)
try:
    raise SystemExit(process.wait())
except KeyboardInterrupt:
    print('\nWaiting for the emulator to save local demo data...')
    raise SystemExit(process.wait())
