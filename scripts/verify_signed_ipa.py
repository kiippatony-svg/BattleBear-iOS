#!/usr/bin/env python3
"""Check exported IPA bundle IDs and embedded App Group entitlements."""
from pathlib import Path
import os, plistlib, subprocess, tempfile

ipas=list(Path('build/export').glob('*.ipa'))
assert len(ipas)==1,'Expected one signed IPA'
bundle=os.environ['BUNDLE_ID_PREFIX']
group=os.environ['APP_GROUP_ID']
with tempfile.TemporaryDirectory() as temp:
    subprocess.run(['ditto','-x','-k',str(ipas[0]),temp],check=True)
    app=Path(temp)/'Payload'/'BattleBear.app'
    extension=app/'PlugIns'/'BattleBearBroadcast.appex'
    for path,identifier in [(app,bundle),(extension,bundle+'.broadcast')]:
        assert plistlib.loads((path/'Info.plist').read_bytes())['CFBundleIdentifier']==identifier
        raw=subprocess.check_output(['codesign','--display','--entitlements','-','--xml',str(path)],stderr=subprocess.DEVNULL)
        xml=subprocess.check_output(['plutil','-convert','xml1','-o','-','-'],input=raw)
        ent=plistlib.loads(xml)
        assert ent.get('application-identifier')==os.environ['APPLE_TEAM_ID']+'.'+identifier,'Signing application identifier mismatch'
        assert group in ent.get('com.apple.security.application-groups',[]),'Signing App Group missing'
        assert not ent.get('get-task-allow',False),'Expected distribution signing'
        subprocess.run(['codesign','--verify','--strict',str(path)],check=True)
    print('App and extension signatures and matching App Group verified.')
