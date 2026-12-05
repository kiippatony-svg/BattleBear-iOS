import os,re,subprocess
from pathlib import Path
key_id=os.environ['ASC_KEY_ID'];issuer=os.environ['ASC_ISSUER_ID'];secret=os.environ['ASC_PRIVATE_KEY']
assert re.fullmatch('[A-Za-z0-9]+',key_id) and re.fullmatch('[A-Za-z0-9-]+',issuer),'Missing App Store Connect API identity'
assert 'PRIVATE KEY' in secret,'Missing ASC_PRIVATE_KEY'
directory=Path(os.environ['RUNNER_TEMP'])/'asc-private-keys';directory.mkdir(mode=0o700,exist_ok=True)
key=directory/f'AuthKey_{key_id}.p8';key.write_text(secret);key.chmod(0o600)
ipas=list(Path('build/export').glob('*.ipa'));assert len(ipas)==1,'Expected one exported IPA'
try:
 subprocess.run(['xcrun','altool','--upload-app','--type','ios','--file',str(ipas[0]),'--apiKey',key_id,'--apiIssuer',issuer],env={**os.environ,'API_PRIVATE_KEYS_DIR':str(directory)},check=True)
finally:key.unlink(missing_ok=True)
