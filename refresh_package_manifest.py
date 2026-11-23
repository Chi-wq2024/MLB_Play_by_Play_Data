"""Refresh existing package entries and the verified SQL migration files.

Run this from the actual project after copying in the SQL update. It updates
file metadata only and does not execute SQL or connect to either database.
"""
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path


def refresh(root):
    root = Path(root).resolve()
    if not (root / 'project_config.py').is_file():
        raise FileNotFoundError('Copy this script into the project root beside project_config.py.')
    manifest = root / 'package_manifest.json'
    old = json.loads(manifest.read_text(encoding='utf-8')) if manifest.is_file() else {}
    paths = {entry['path'] for entry in old.get('files', [])}
    paths.update({
        'app_mlb.py', 'app_game_viewer.py', 'mysql_query_validation.ipynb',
        'mysql_index_experiments.ipynb', 'SQL_MIGRATION_NOTES.md',
        'SQL_MIGRATION_OFFLINE_RESULTS.txt', 'refresh_package_manifest.py',
    })
    paths.update(str(path.relative_to(root))
                 for path in (root / 'sql' / 'verified').rglob('*') if path.is_file())
    records, missing = [], []
    for relative in sorted(paths):
        path = (root / relative).resolve()
        if not path.is_relative_to(root) or path == manifest:
            continue
        if not path.is_file():
            missing.append(relative)
            continue
        data = path.read_bytes()
        records.append(dict(path=relative, bytes=len(data), sha256=hashlib.sha256(data).hexdigest()))
    report = {
        'created_at_utc': datetime.now(timezone.utc).isoformat(),
        'previous_created_at_utc': old.get('created_at_utc'),
        'scope': 'Existing package paths plus verified SQL migration files; not a full repository inventory.',
        'missing_previous_paths': missing,
        'files': records,
    }
    manifest.write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    return report


if __name__ == '__main__':
    result = refresh(Path(__file__).resolve().parent)
    print('Updated package_manifest.json:', len(result['files']), 'files')
    for path in result['missing_previous_paths']:
        print('Not present; omitted:', path)
