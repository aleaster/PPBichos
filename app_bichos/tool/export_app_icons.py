"""Export the approved master icon to the existing platform resource sizes.

Usage: python tool/export_app_icons.py [path/to/master.png]
Requires Pillow. No Flutter dependencies or service configuration are changed.
"""
from pathlib import Path
import json
import sys

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
MASTER = ROOT / 'assets' / 'branding' / 'beetle_icon.png'
source = Path(sys.argv[1]) if len(sys.argv) > 1 else MASTER
with Image.open(source) as original:
    icon = original.convert('RGB')
if icon.width != icon.height:
    raise ValueError('The master icon must be square.')
MASTER.parent.mkdir(parents=True, exist_ok=True)
icon.save(MASTER)

outputs = {}
for density, size in [('mdpi', 48), ('hdpi', 72), ('xhdpi', 96),
                      ('xxhdpi', 144), ('xxxhdpi', 192)]:
    outputs[ROOT / f'android/app/src/main/res/mipmap-{density}/ic_launcher.png'] = size

for platform in ['ios', 'macos']:
    folder = ROOT / platform / 'Runner/Assets.xcassets/AppIcon.appiconset'
    for entry in json.loads((folder / 'Contents.json').read_text())['images']:
        if 'filename' in entry:
            size = round(float(entry['size'].split('x')[0]) * float(entry['scale'].rstrip('x')))
            outputs[folder / entry['filename']] = size

outputs[ROOT / 'web/favicon.png'] = 32
for size in [192, 512]:
    for name in ['Icon', 'Icon-maskable']:
        outputs[ROOT / f'web/icons/{name}-{size}.png'] = size

for path, size in outputs.items():
    icon.resize((size, size), Image.Resampling.LANCZOS).save(path)
    with Image.open(path) as check:
        assert check.size == (size, size)
        assert check.mode == 'RGB'

ico = ROOT / 'windows/runner/resources/app_icon.ico'
sizes = [(n, n) for n in [16, 24, 32, 48, 64, 128, 256]]
icon.save(ico, format='ICO', sizes=sizes)
with Image.open(ico) as check:
    assert check.ico.sizes() == set(sizes)
print(f'Validated {len(outputs)} PNG resources and Windows ICO ({len(sizes)} sizes).')
