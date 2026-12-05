import os,re
from pathlib import Path
for name in ['IOS_APP_PROFILE_UUID','IOS_BROADCAST_PROFILE_UUID']:
 value=os.environ.get(name,'')
 if re.fullmatch('[A-Fa-f0-9-]+',value):
  for folder in ['Library/MobileDevice/Provisioning Profiles','Library/Developer/Xcode/UserData/Provisioning Profiles']:
   (Path.home()/folder/f'{value}.mobileprovision').unlink(missing_ok=True)
for path in (Path(os.environ['RUNNER_TEMP'])/'asc-private-keys').glob('*.p8'):path.unlink(missing_ok=True)
