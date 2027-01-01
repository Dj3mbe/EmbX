"""Draws the artwork for the made-up titles: posters, backdrops, logos, stills, faces."""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps
sys.path.insert(0, os.path.dirname(__file__))
from titles import MOVIES, SHOWS, EPISODES, PEOPLE, COLLECTIONS, PLAYLISTS

OUT = sys.argv[1]
FONTS = os.path.join(os.path.dirname(__file__), '../../assets/fonts')
FONT = {'Archivo': 'ArchivoNarrow-Bold.ttf', 'Literata': 'Literata-SemiBold.ttf', 'Inter': 'Inter-black.otf',
        'Rajdhani': 'Rajdhani-Bold.ttf', 'Orbitron': 'Orbitron-Bold.ttf'}
# sky top, sky horizon, far land, near land, light
PAL = {
    'noon': ('#8fc4e8', '#fdf3df', '#e9cfa6', '#a8774a', '#fffdf2'),
    'dusk': ('#2b2358', '#f2a27a', '#7d4f7d', '#1d1430', '#ffe2b8'),
    'teal': ('#0a2a3c', '#5fb7b5', '#1f5f6b', '#04141d', '#d9fff4'),
    'ice': ('#9db9d2', '#f4f8fc', '#b7cadb', '#50667d', '#ffffff'),
    'fire': ('#1c0a12', '#ff7a2c', '#7c1f1a', '#14060a', '#ffe08a'),
    'violet': ('#07061a', '#6b3fb5', '#2c1b63', '#06040f', '#e7d9ff'),
    'gold': ('#e8b04a', '#fff0b8', '#c98d2e', '#4d3414', '#fffbe0'),
    'storm': ('#26313a', '#a9b7b9', '#4c5c63', '#10171b', '#eef6f4'),
    'night': ('#050a18', '#27456f', '#14263f', '#03060d', '#dfe9ff'),
    'amber': ('#2a1608', '#e09a3e', '#6d3d17', '#130904', '#ffe9b0'),
    'pink': ('#7fa6d8', '#ffc9cf', '#c98aa8', '#4a3355', '#fff2ea'),
}

def rgb(h): return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)

def ridge(w, rng, base, amp, rough=6, sharp=0.0):
    x = np.linspace(0, 1, w)
    y = np.zeros(w)
    for o in range(1, rough + 1):
        f = 1.4 * 2 ** (o - 1)
        n = np.sin(2 * np.pi * (f * x + rng.random())) + np.sin(2 * np.pi * (f * 1.7 * x + rng.random()))
        if sharp: n = (1 - sharp) * n + sharp * (1 - 2 * np.abs(n / 2)) * 1.6
        y += n / 2 ** o
    return base - amp * y

def scene(kind, pal, w, h, seed, horizon=0.62):
    if kind == 'plain':
        # A portrait on a bright studio wall: nothing in it hides where it fades
        yy, xx = np.mgrid[0:h, 0:w].astype(float)
        glow = np.exp(-((xx / w - .78) ** 2 + (yy / h - .35) ** 2) * 3)[..., None]
        im = Image.fromarray((np.array([95, 150, 215]) * (1 - glow) + np.array([165, 215, 255]) * glow).astype('uint8')); d = ImageDraw.Draw(im)
        cx, s = w * .3, h * .3
        d.ellipse([cx - s * 1.3, h * .82, cx + s * 1.3, h * 1.5], fill='#22304a'); d.rectangle([cx - s * .3, h * .6, cx + s * .3, h * .9], fill='#d9a585')
        d.ellipse([cx - s * .72, h * .1, cx + s * .72, h * .7], fill='#2a1a14'); d.ellipse([cx - s * .6, h * .18, cx + s * .6, h * .78], fill='#e0b08c')
        return im
    rng = np.random.default_rng(seed)
    top, hor, far, near, light = map(rgb, PAL[pal])
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    t = np.clip(yy / (h * horizon), 0, 1)[..., None] ** 1.25
    img = top * (1 - t) + hor * t
    dark = top.sum() < 200
    if dark or kind == 'space':
        n = 900 if kind == 'space' else 260
        sx, sy = rng.integers(0, w, n), (rng.random(n) ** 1.4 * h * (1 if kind == 'space' else .5)).astype(int)
        for a, b in zip(sx, sy): img[b:b + 1 + (a % 5 == 0), a:a + 1 + (a % 5 == 0)] += rng.random() * 190
    cx, cy, r = w * rng.uniform(.58, .78), h * horizon * rng.uniform(.4, .68), min(w, h) * rng.uniform(.06, .11)
    if kind == 'space': cx, cy, r = w * .7, h * .46, min(w, h) * .36
    d = np.hypot(xx - cx, yy - cy)
    if kind == 'space':
        shade = np.clip(((xx - cx) * -.6 + (yy - cy) * -.7) / r * .5 + .45, 0, 1)[..., None]
        band = (np.sin((yy - cy) / r * 9 + np.sin(xx / w * 9) * .6) * .5 + .5)[..., None]
        body = (far * (1 - band) + hor * band) * (.12 + 1.15 * shade)
        img = np.where((d < r)[..., None], body, img + light * .5 * np.exp(-np.clip(d - r, 0, None) / (r * .12))[..., None] * .5)
        ring = np.abs(np.hypot((xx - cx) + (yy - cy) * 1.1, ((yy - cy) - (xx - cx) * .18) * 5) - r * 1.6)
        img += (light * .55) * (np.exp(-(ring / (r * .06)) ** 2) * ((yy - cy) > (xx - cx) * .18 - r * .02))[..., None]
    else:
        img += (light - img) * np.clip(np.exp(-(np.clip(d - r, 0, None) / (r * 2.6))) * .75, 0, 1)[..., None]
        img = np.where((d < r)[..., None], light, img)
        cl = sum(np.sin(xx / w * f * 6 + p + np.sin(yy / h * f * 14 + p)) / f for f, p in zip((1.3, 2.7, 5.1), rng.random(3) * 9))
        img += (light - img) * (np.clip(cl - .45, 0, 1) * .3 * (yy < h * horizon))[..., None]
    layers = 5
    if kind in ('sea',):
        water = yy > h * horizon
        wt = np.clip((yy - h * horizon) / (h * (1 - horizon)), 0, 1)[..., None]
        img = np.where(water[..., None], (hor * .75 + far * .25) * (1 - wt) + near * wt, img)
        gl = np.exp(-((xx - cx) / (r * (1 + 3.5 * wt[..., 0]))) ** 2) * (np.sin(yy * .9 + np.sin(xx * .03) * 3) > .1) * water
        img += light * .45 * gl[..., None]
        img += (np.sin(yy * .35 + np.sin(xx * .012 + yy * .05) * 2.2) * 6 * water)[..., None]
        # headland and lighthouse
        rd = ridge(w, rng, h * horizon + h * .02, h * .1) + np.abs(np.linspace(-.25, 1, w)) * h * .24 - h * .05
        img = np.where((yy > rd[None, :]) [..., None] & (yy < h * horizon + h * .06 )[..., None], near * .9 + far * .1, img)
        im = Image.fromarray(np.clip(img, 0, 255).astype('uint8')); dr = ImageDraw.Draw(im)
        lx, ly = int(w * .16), int(rd[int(w * .16)]); lh = int(h * .22); lw = int(h * .022)
        ink = tuple(int(v) for v in near * .7)
        dr.polygon([(lx - lw, ly + 20), (lx + lw, ly + 20), (lx + lw * .6, ly - lh), (lx - lw * .6, ly - lh)], fill=ink)
        dr.rectangle([lx - lw * .9, ly - lh - lw * .3, lx + lw * .9, ly - lh], fill=ink)
        dr.rectangle([lx - lw * .5, ly - lh - lw * 1.5, lx + lw * .5, ly - lh - lw * .3], fill=tuple(int(v) for v in light))
        dr.polygon([(lx - lw * .7, ly - lh - lw * 1.5), (lx + lw * .7, ly - lh - lw * 1.5), (lx, ly - lh - lw * 2.4)], fill=ink)
        img = np.asarray(im).astype(float)
        beam = np.clip(1 - np.abs((yy - (ly - lh - lw)) - (xx - lx) * -.12) / (6 + np.abs(xx - lx) * .07), 0, 1) * (xx > lx) * np.exp(-np.abs(xx - lx) / (w * .5))
        img += light * (.35 * beam)[..., None]
    elif kind == 'city':
        for i in range(layers):
            f = i / (layers - 1); col = far * (1 - f) + near * f
            im = Image.fromarray(np.clip(img, 0, 255).astype('uint8')); dr = ImageDraw.Draw(im); x = -20
            while x < w:
                bw = int(rng.uniform(.03, .085) * w * (1 + f * .5) * (1.5 if h > w else 1)); bh = rng.uniform(.12, .44) * h * (1 - f * .28)
                y0 = h * (horizon + .12 + f * .2) - bh
                dr.rectangle([x, y0, x + bw, h], fill=tuple(int(v) for v in col))
                if i > 0:
                    s = max(5, int(h * .011))
                    for wy in range(int(y0) + s, h, s * 3):
                        for wx in range(x + s, x + bw - s, s * 2):
                            if rng.random() < .22: dr.rectangle([wx, wy, wx + s * .7, wy + s], fill=tuple(int(v) for v in (light * .85 + col * .15)))
                x += bw + int(rng.uniform(0, .008) * w)
            img = np.asarray(im).astype(float)
            fog = np.clip((yy - h * horizon * .9) / (h * .5), 0, 1)[..., None]
            img = img * (1 - .2 * fog * (1 - f)) + hor * .2 * fog * (1 - f)
    elif kind != 'space':
        sharp = {'peaks': .85, 'snow': .55}.get(kind, 0); amp0 = {'peaks': .15, 'snow': .09, 'desert': .035, 'hills': .055}[kind]
        for i in range(layers):
            f = i / (layers - 1)
            rd = ridge(w, rng, h * (horizon - .02 + f * .3), h * amp0 * (1.1 - f * .4), 6 if sharp else 3, sharp)
            col = far * (1 - f) + near * f
            depth = np.clip((yy - rd[None, :]) / (h * .3), 0, 1)[..., None]
            c = col * (1 - .3 * depth) + hor * .12 * (1 - f)
            if kind in ('peaks', 'snow'):
                snow = (depth[..., 0] < .1 + .06 * np.sin(xx * .05 * (1 + f))) & (i < 4)
                c = np.where(snow[..., None], c * .45 + light * .55, c)
            if kind == 'desert': c = c + (np.sin(yy * .12 + np.sin(xx * .006 + i) * 5) * 5)[..., None]
            img = np.where((yy > rd[None, :])[..., None], c, img)
        im = Image.fromarray(np.clip(img, 0, 255).astype('uint8')); dr = ImageDraw.Draw(im)
        px, s = int(w * (.36 if w > h else .42)), h * .055
        base = h * .8; ink = tuple(int(v) for v in near * .35)
        for k, sc in ((0, 1), (1, .68)):
            x0 = px + k * s * .9; hh = s * 1.9 * sc
            dr.ellipse([x0 - s * .16 * sc, base - hh, x0 + s * .16 * sc, base - hh + s * .36 * sc], fill=ink)
            dr.polygon([(x0 - s * .3 * sc, base), (x0 + s * .3 * sc, base), (x0 + s * .17 * sc, base - hh + s * .33 * sc), (x0 - s * .17 * sc, base - hh + s * .33 * sc)], fill=ink)
        img = np.asarray(im).astype(float)
    img += rng.normal(0, 3.2, (h, w, 1))
    return Image.fromarray(np.clip(img, 0, 255).astype('uint8'))

def wrap(d, text, font, width):
    lines, cur = [], ''
    for word in text.split():
        t = (cur + ' ' + word).strip()
        if d.textlength(t, font=font) > width and cur: lines.append(cur); cur = word
        else: cur = t
    return lines + [cur]

def title_block(im, name, fam, size, y, fill, spacing=1.04, width=.86, shadow=True):
    d = ImageDraw.Draw(im); text = name.upper() if fam != 'Literata' else name
    while True:
        f = ImageFont.truetype(os.path.join(FONTS, FONT[fam]), size); ls = wrap(d, text, f, im.width * width)
        if max(d.textlength(l, font=f) for l in ls) <= im.width * width and len(ls) <= 3: break
        size -= 4
    lh = int(size * spacing); y0 = y - lh * len(ls)
    if shadow:
        sh = Image.new('L', im.size, 0); sd = ImageDraw.Draw(sh)
        for i, l in enumerate(ls): sd.text(((im.width - d.textlength(l, font=f)) / 2, y0 + i * lh), l, font=f, fill=170)
        im.paste((0, 0, 0), mask=sh.filter(ImageFilter.GaussianBlur(size * .16)))
    for i, l in enumerate(ls): d.text(((im.width - d.textlength(l, font=f)) / 2, y0 + i * lh), l, font=f, fill=fill)
    return y0

def logo(name, fam, path, clear=0):
    """[clear] is how much empty room the picture has around the title, as many of TMDB's do."""
    text = name.upper() if fam != 'Literata' else name
    im = Image.new('RGBA', (1000, 420), (255, 255, 255, 0)); title_block(im, name, fam, 190, 400, (255, 255, 255, 255), shadow=False, width=.98)
    ImageOps.expand(im.crop(im.getbbox()), clear, (255, 255, 255, 0)).save(path)

def save(im, name): im.save(os.path.join(OUT, name), quality=88)

os.makedirs(OUT, exist_ok=True)
for (i, name, year, kind, pal, fam, *_rest) in MOVIES + SHOWS:
    save(scene(kind, pal, 1600, 900, i), f'{i}-backdrop.jpg')
    p = scene(kind, pal, 600, 900, i + 50, .55)
    g = np.asarray(p).astype(float); yy = np.linspace(0, 1, 900)[:, None, None]
    p = Image.fromarray((g * (1 - .55 * np.clip((yy - .55) / .45, 0, 1))).astype('uint8'))
    title_block(p, name, fam, 104, 830, (255, 255, 255)); save(p, f'{i}-poster.jpg')
    logo(name, fam, os.path.join(OUT, f'{i}-logo.png'), 90 * (i % 2))
kinds = ['sea', 'city', 'hills', 'sea', 'peaks', 'snow', 'sea', 'desert']; pals = ['teal', 'amber', 'dusk', 'storm', 'fire', 'ice', 'night', 'noon']
for (sid, *_r) in SHOWS:
    for e in range(8): save(scene(kinds[(e + sid) % 8], pals[(e * 3 + sid) % 8], 640, 360, sid * 100 + e), f'{sid}-e{e + 1}.jpg')
skins = ['#8d5a3b', '#e0b08c', '#5b3a29', '#f0cbb0', '#c98f68', '#b9805a', '#7a4a31']; hair = ['#1b1210', '#5a3a1e', '#120d0c', '#a9743a', '#2c1c14', '#777', '#160f0d']
for n, (pid, *_r) in enumerate(PEOPLE):
    pal = list(PAL.values())[n]; w, h = 400, 600; im = Image.new('RGB', (w * 2, h * 2)); d = ImageDraw.Draw(im)
    for y in range(h * 2): d.line([(0, y), (w * 2, y)], fill=tuple(int(v) for v in rgb(pal[0]) * (1 - y / h / 2) + rgb(pal[2]) * y / h / 2))
    d.ellipse([90, 880, 710, 1600], fill=pal[3]); d.rounded_rectangle([335, 700, 465, 940], 60, fill=skins[n])
    d.ellipse([215, 250, 585, 700], fill=hair[n]); d.ellipse([250, 330, 550, 780], fill=skins[n]); d.pieslice([225, 270, 575, 620], 180, 360, fill=hair[n])
    if n % 2 == 0: d.rounded_rectangle([210, 430, 275, 860], 32, fill=hair[n]); d.rounded_rectangle([525, 430, 590, 860], 32, fill=hair[n])
    im = im.resize((w, h), Image.LANCZOS); save(im, f'{pid}-poster.jpg')
for (cid, name, ids) in COLLECTIONS + PLAYLISTS:
    im = Image.new('RGB', (600, 900))
    for k, m in enumerate(ids[:4] if len(ids) > 3 else ids + ids[:1]): im.paste(Image.open(os.path.join(OUT, f'{m}-poster.jpg')).resize((300, 450)), (k % 2 * 300, k // 2 * 450))
    save(im, f'{cid}-poster.jpg'); Image.open(os.path.join(OUT, f'{ids[0]}-backdrop.jpg')).save(os.path.join(OUT, f'{cid}-backdrop.jpg'))
for lid, src in ((4, 105), (7756, 201), (5000, 112)): Image.open(os.path.join(OUT, f'{src}-backdrop.jpg')).save(os.path.join(OUT, f'{lid}-poster.jpg'))
