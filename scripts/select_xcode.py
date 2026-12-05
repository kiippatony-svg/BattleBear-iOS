from pathlib import Path
import plistlib, re
choices=[]
for app in Path('/Applications').glob('Xcode*.app'):
    if 'beta' in app.name.lower(): continue
    try:
        version=plistlib.loads((app/'Contents/Info.plist').read_bytes())['CFBundleShortVersionString']
        n=tuple(int(x) for x in re.findall(r'\d+',version))
        if n and n[0]>=26: choices.append((n,app))
    except (OSError,ValueError,KeyError): continue
if not choices: raise SystemExit('Xcode 26+ not available on this runner. Select a current macOS runner image.')
Path('/tmp/battlebear-xcode-path').write_text(str(max(choices,key=lambda c:c[0])[1]/'Contents/Developer'))
