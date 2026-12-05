import json,subprocess
from pathlib import Path
runtime=json.loads(subprocess.check_output(['xcrun','simctl','list','devices','available','--json']))['devices']
phones=[d for r,group in sorted(runtime.items(),reverse=True) if 'iOS' in r for d in group if d['name'].startswith('iPhone')]
if not phones:raise SystemExit('No iPhone simulator available')
Path('/tmp/battlebear-simulator-id').write_text(phones[0]['udid'])
