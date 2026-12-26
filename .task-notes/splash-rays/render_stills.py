"""Stills for the splash rays: today's frame and three replacements, 1920x1080.

Usage: python3 render_stills.py <repo root> <output folder>
Needs ffmpeg, numpy and opencv. Each look is a brightness by angle times a
falloff by distance, so a turning video only shifts `turn` from frame to frame.
"""
import subprocess
import sys

import cv2
import numpy as np

repo, out = sys.argv[1:3]
W, H, CX, CY = 1920, 1080, 960, 540
VIDEO = f'{repo}/android/app/src/main/res/raw/embx_splash_hd.mp4'
LOGO = f'{repo}/assets/images/logo_and_text.png'

raw = subprocess.run(
    ['ffmpeg', '-v', 'error', '-ss', '3.4', '-i', VIDEO, '-frames:v', '1',
     '-f', 'rawvideo', '-pix_fmt', 'bgr24', '-'], capture_output=True, check=True).stdout
today = np.frombuffer(raw, np.uint8).reshape(H, W, 3)


def place_logo():
    """The logo at the size and place it has in today's video."""
    logo = cv2.imread(LOGO, cv2.IMREAD_UNCHANGED)
    gray = cv2.cvtColor(today, cv2.COLOR_BGR2GRAY)
    best = (-1,)
    for size in range(400, 460, 2):
        small = cv2.resize(logo, (size, round(size * logo.shape[0] / logo.shape[1])),
                           interpolation=cv2.INTER_AREA)
        mask = (small[..., 3] > 200).astype(np.uint8) * 255
        score = cv2.matchTemplate(gray, cv2.cvtColor(small[..., :3], cv2.COLOR_BGR2GRAY),
                                  cv2.TM_CCORR_NORMED, mask=mask)
        _, top, _, at = cv2.minMaxLoc(score)
        if top > best[0]:
            best = (top, small, at)
    score, small, (x, y) = best
    print(f'logo {small.shape[1]} px wide at {x},{y}, match {score:.4f}')
    layer = np.zeros((H, W, 4), np.float32)
    layer[y:y + small.shape[0], x:x + small.shape[1]] = small
    return layer


logo = place_logo()
alpha = logo[..., 3:] / 255
# Rays stay dark right around the crown and letters, so none shows in the gaps.
solid = cv2.dilate(alpha[..., 0], cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (31, 31)))
clear = 1 - 0.92 * cv2.GaussianBlur(solid, (0, 0), 14)

yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
dx, dy = xx - CX, yy - CY
radius = np.hypot(dx, dy)
angle = np.degrees(np.arctan2(dy, dx)) % 360
grain = np.random.default_rng(7).normal(0, 0.7, (H, W, 1)).astype(np.float32)


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def beams(centres, widths, strengths):
    """Soft beams, given in degrees; returns brightness for every pixel."""
    turn = np.arange(0, 360, 0.1, dtype=np.float32)
    line = np.zeros_like(turn)
    for c, w, s in zip(centres, widths, strengths):
        d = (turn - c + 180) % 360 - 180
        line += s * np.exp(-0.5 * (d / w) ** 2)
    return sample(line)


def sample(line):
    pos = angle * (len(line) / 360)
    low = np.floor(pos).astype(int)
    f = pos - low
    n = len(line)
    return line[low % n] * (1 - f) + line[(low + 1) % n] * f


def compose(light, colour):
    """Light in 0..1, tinted from [colour] towards pale gold where brightest."""
    light = (light * clear)[..., None]
    pale = np.array([150, 214, 255], np.float32)
    tint = np.array(colour, np.float32)
    picture = light * (tint + (pale - tint) * np.clip(light - 0.55, 0, 1)) + grain * np.minimum(light * 20, 1)
    return np.clip(picture * (1 - alpha) + logo[..., :3] * alpha, 0, 255).astype(np.uint8)


# A: today's own beams, measured halfway out, run to the edge and fade evenly.
line = np.zeros(3600, np.float32)
gray = today.astype(np.float32).max(axis=2)
for r in range(395, 470, 5):
    a = np.radians(np.arange(3600) / 10)
    line += cv2.remap(gray, (CX + r * np.cos(a)).astype(np.float32)[None],
                      (CY + r * np.sin(a)).astype(np.float32)[None], cv2.INTER_LINEAR)[0]
line = cv2.GaussianBlur(np.tile(line, 3)[None], (0, 0), 9)[0][3600:7200]
line = (line - line.min()) / (line.max() - line.min())
fade_a = smoothstep(60, 330, radius) * np.exp(-radius / 900)
glow = np.exp(-(radius / 300) ** 2)
look_a = compose(sample(line) * fade_a * 0.95 + 0.10 * glow, (38, 128, 196))

# B: many fine beams of mixed width over a warm glow.
rng = np.random.default_rng(21)
n = 54
centres = np.arange(n) * 360 / n + rng.uniform(-2.2, 2.2, n)
fine = beams(centres, rng.uniform(0.45, 1.7, n), rng.uniform(0.25, 1.0, n))
wide = beams(np.arange(9) * 40 + rng.uniform(-10, 10, 9), rng.uniform(7, 12, 9), rng.uniform(0.2, 0.4, 9))
fade_b = smoothstep(40, 300, radius) * np.exp(-radius / 620)
look_b = compose((fine * 0.95 + wide) * fade_b + 0.30 * glow, (44, 140, 214))

# C: a sunrise. Beams rise from the crown only, nothing behind the letters.
up = (angle - 270 + 180) % 360 - 180
spread = np.arange(-84, 85, 12) + rng.uniform(-2, 2, 15)
rise = beams((270 + spread) % 360, rng.uniform(1.6, 3.6, 15), rng.uniform(0.5, 1.0, 15))
fan = 1 - smoothstep(58, 104, np.abs(up))
fade_c = smoothstep(40, 300, radius) * np.exp(-radius / 760)
halo = np.exp(-((dx / 520) ** 2 + ((yy - 500) / 270) ** 2))
look_c = compose(rise * fan * fade_c + 0.26 * halo, (42, 136, 210))

looks = [('today', today), ('A-same-rays-smoothed', look_a),
         ('B-fine-rays-and-glow', look_b), ('C-sunrise', look_c)]
for name, picture in looks:
    cv2.imwrite(f'{out}/splash-{name}.png', picture)

titles = ['Today', 'A  Same rays, smoothed', 'B  Fine rays and a glow', 'C  Sunrise']
sheet = np.full((2 * 606 + 12, 1932, 3), 28, np.uint8)
for i, ((_, picture), title) in enumerate(zip(looks, titles)):
    x, y = (i % 2) * 972, (i // 2) * 618
    sheet[y:y + 540, x:x + 960] = cv2.resize(picture, (960, 540), interpolation=cv2.INTER_AREA)
    cv2.putText(sheet, title, (x + 18, y + 582), cv2.FONT_HERSHEY_DUPLEX, 1.0, (235, 235, 235), 1, cv2.LINE_AA)
cv2.imwrite(f'{out}/splash-side-by-side.png', sheet)
