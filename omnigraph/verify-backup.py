import hashlib
import json
from pathlib import Path
import subprocess
import tarfile
import tempfile

RUNTIME_ROOT = Path('/home/leon/.local/share/agile-company-knowledge')
IMAGE = 'agile-company-knowledge/omnigraph:0.15.1-edge-b125d97'

archive = max((RUNTIME_ROOT / 'backups').glob('cluster-*.tar.gz'), key=lambda p: p.stat().st_mtime_ns)
with tempfile.TemporaryDirectory(prefix='restore-check-', dir=RUNTIME_ROOT) as directory:
    with tarfile.open(archive) as backup:
        backup.extractall(directory, filter='data')
    exported = subprocess.run([
        'docker', 'run', '--rm', '--network', 'none', '--user', '1000:1000',
        '-v', str(Path(directory) / 'cluster') + ':/data:ro',
        '--entrypoint', 'omnigraph', IMAGE,
        'export', '--target', 'file:///data', '--graph', 'knowledge',
    ], text=True, capture_output=True, check=True)
    rows = sorted(json.dumps(json.loads(line), sort_keys=True, ensure_ascii=False) for line in exported.stdout.split('\n') if line.strip())
    digest = hashlib.sha256('\n'.join(rows).encode()).hexdigest()
    print(json.dumps({'archive': str(archive), 'restored_records': len(rows), 'canonical_sha256': digest}))
