"""Compares two sets of pictures. $1: before, $2: after, $3: where the changes go."""
import json, os, pathlib, sys
import numpy as np
from PIL import Image, ImageChops
before, after, out = map(pathlib.Path, sys.argv[1:4]); out.mkdir(parents=True, exist_ok=True)
STATUS = {'phone': 110, 'tv': 40}  # Android's own icons
MOVING = ('player', 'playback', 'subtitle', 'audio')
LIMIT = 0.0005


def words(folder, name):
    items = json.loads((folder / f'{name}.json').read_text()).get('items', [])
    return sorted([i['kind'], i['label'], i['rect']] for i in items if not any(c.isdigit() for c in i['label']))


def alike(a, b):
    """The page behind the player shifts a pixel or two with the width of its clock."""
    return len(a) == len(b) and all(x[:2] == y[:2] and max(abs(p - q) for p, q in zip(x[2], y[2])) <= 4 for x, y in zip(a, b))


def changed(name):
    if any(m in name for m in MOVING): return not alike(words(before, name), words(after, name)), 'what is on it'
    a, b = (Image.open(f / f'{name}.png').convert('RGB') for f in (before, after))
    if a.size != b.size: return True, 'size'
    diff = np.asarray(ImageChops.difference(a, b)).max(axis=2)[STATUS[name.split('-')[0]]:]
    share = float((diff > 24).mean())
    if share > LIMIT:
        pair = Image.new('RGB', (a.width * 2 + 20, a.height), 'white'); pair.paste(a, (0, 0)); pair.paste(b, (a.width + 20, 0))
        pair.save(out / f'{name}.jpg', quality=88)
    return share > LIMIT, f'{share:.2%} of the picture'


names = [sorted(f.stem for f in d.glob('*.png')) for d in (before, after)]
missing = set(names[0]) ^ set(names[1])
rows, tv = [], []
for name in names[1]:
    if name in missing: rows.append((name, 'new', '')); continue
    is_new, how = changed(name)
    rows.append((name, 'CHANGED' if is_new else 'same', how))
    if is_new and name.startswith('tv-'): tv.append(name)
gone = sorted(missing - set(names[1]))
rows += [(name, 'MISSING', '') for name in gone]
report = '\n'.join(['| Screen | Result | |', '|---|---|---|', *(f'| {n} | {r} | {h} |' for n, r, h in rows)])
report += f"\n\nTV screens changed: {', '.join(tv) or 'none'}\n"
(out / 'report.md').write_text(report); print(report)
if 'GITHUB_STEP_SUMMARY' in os.environ: open(os.environ['GITHUB_STEP_SUMMARY'], 'a').write(report)
sys.exit(1 if tv or gone or not names[1] else 0)
