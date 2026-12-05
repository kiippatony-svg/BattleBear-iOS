from pathlib import Path
import re
choices=[]
for app in Path('/Applications').glob('Xcode*.app'):
 m=re.search(r'Xcode[_-](\d+)(?:\.(\d+))?',app.name)
 if m and int(m[1])>=26 and 'beta' not in app.name.lower():choices.append(((int(m[1]),int(m[2] or 0)),app))
if not choices:raise SystemExit('Xcode 26+ not available on this runner. Select a current macOS runner image.')
Path('/tmp/battlebear-xcode-path').write_text(str(max(choices,key=lambda c:c[0])[1]/'Contents/Developer'))
