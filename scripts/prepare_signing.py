#!/usr/bin/env python3
"""Run only on an ephemeral macOS Actions runner, with credentials in environment secrets."""
import base64,datetime,os,plistlib,re,secrets,subprocess
from pathlib import Path

def run(*args):
    try:
        return subprocess.check_output(args,stderr=subprocess.STDOUT)
    except subprocess.CalledProcessError as exc:
        # The command or its output can contain private signing data.
        raise SystemExit(f"Signing tool failed: {args[0]} {args[1]} (exit {exc.returncode})") from None
root=Path(__file__).resolve().parents[1]
tmp=Path(os.environ['RUNNER_TEMP'])
team=os.environ['APPLE_TEAM_ID'];bundle=os.environ['BUNDLE_ID_PREFIX'];group=os.environ['APP_GROUP_ID']
assert re.fullmatch(r'[A-Z0-9]{10}',team),'Set APPLE_TEAM_ID'
assert re.fullmatch(r'[A-Za-z0-9.-]+',bundle) and '.' in bundle,'Set BUNDLE_ID_PREFIX'
assert re.fullmatch(r'group\.[A-Za-z0-9.-]+',group),'Set APP_GROUP_ID'
profile_dirs=[Path.home()/'Library/MobileDevice/Provisioning Profiles',
              Path.home()/'Library/Developer/Xcode/UserData/Provisioning Profiles']
for profile_dir in profile_dirs: profile_dir.mkdir(parents=True,exist_ok=True)
uuids={};profiles={}
for kind,suffix in [('APP',''),('BROADCAST','.broadcast')]:
 data=base64.b64decode(os.environ[f'IOS_{kind}_PROFILE_BASE64'],validate=True)
 src=tmp/f'{kind}.mobileprovision';src.write_bytes(data);src.chmod(0o600)
 profile=plistlib.loads(run('security','cms','-D','-i',str(src)))
 ent=profile['Entitlements'];assert team in profile['TeamIdentifier'],'Profile Team mismatch'
 assert ent['application-identifier']==team+'.'+bundle+suffix,'Profile Bundle ID mismatch'
 assert group in ent.get('com.apple.security.application-groups',[]),'App Group absent from profile'
 assert not ent.get('get-task-allow',False) and 'ProvisionedDevices' not in profile,'Use App Store distribution profiles'
 assert profile['ExpirationDate']>datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None),'Profile expired'
 uuid=profile['UUID'];assert re.fullmatch(r'[A-Fa-f0-9-]+',uuid)
 for profile_dir in profile_dirs:
  destination=profile_dir/f'{uuid}.mobileprovision';destination.write_bytes(data);destination.chmod(0o600)
 uuids[f'IOS_{kind}_PROFILE_UUID']=uuid;profiles[bundle+suffix]=uuid
p12=tmp/'distribution.p12';p12.write_bytes(base64.b64decode(os.environ['IOS_DISTRIBUTION_P12_BASE64'],validate=True));p12.chmod(0o600)
keychain=tmp/'battlebear-signing.keychain-db';password=secrets.token_urlsafe(32)
run('security','create-keychain','-p',password,str(keychain));run('security','set-keychain-settings','-lut','21600',str(keychain));run('security','unlock-keychain','-p',password,str(keychain))
run('security','import',str(p12),'-P',os.environ['IOS_CERTIFICATE_PASSWORD'],'-A','-t','cert','-f','pkcs12','-k',str(keychain))
run('security','set-key-partition-list','-S','apple-tool:,apple:','-k',password,str(keychain))
run('security','list-keychains','-d','user','-s',str(keychain))
assert b'Apple Distribution' in run('security','find-identity','-v','-p','codesigning',str(keychain)),'No valid Apple Distribution identity in P12'
(root/'Config/Local.xcconfig').write_text(f'BUNDLE_ID_PREFIX = {bundle}\nAPP_GROUP_ID = {group}\nDEVELOPMENT_TEAM = {team}\n')
export={'method':'app-store-connect','teamID':team,'signingStyle':'manual','signingCertificate':'Apple Distribution','provisioningProfiles':profiles,'uploadSymbols':True,'manageAppVersionAndBuildNumber':False}
(tmp/'ExportOptions.plist').write_bytes(plistlib.dumps(export))
with open(os.environ['GITHUB_ENV'],'a') as f:
 f.write('IOS_MANUAL_SIGNING=1\n')
 for k,v in uuids.items():f.write(k+'='+v+'\n')
print('Signing inputs validated; app and extension profiles installed. No credential values printed.')
