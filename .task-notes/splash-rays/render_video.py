"""The splash videos with look A's rays, on the timing of the videos they replace.

Usage: python3 render_video.py <repo root> <today's embx_splash_hd.mp4> <output folder>
The crown and lettering are the app's logo, with the shine from today's frames.
The rays are look A from render_stills.py, turned and faded frame by frame as today's are.
"""
import subprocess
import sys
import tempfile

import cv2
import numpy as np

repo, source, out = sys.argv[1:4]
sys.argv = ['', repo, tempfile.mkdtemp()]
here = f'{repo}/.task-notes/splash-rays'
code = open(f'{here}/render_stills.py').read().split('# B: many fine beams')[0]
stills = {}
exec(code.replace(
    "f'{repo}/android/app/src/main/res/raw/embx_splash_hd.mp4'", repr(source)), stills)

W, H = 1920, 1080
FPS, MEASURED_AT, DEGREES_A_SECOND = 60, 204, 3.0
alpha, logo, radius = (stills[k] for k in ('alpha', 'logo', 'radius'))
reader = subprocess.Popen(['ffmpeg', '-v', 'error', '-i', source, '-f', 'rawvideo',
                           '-pix_fmt', 'rgb24', '-'], stdout=subprocess.PIPE)
frames = []
while len(raw := reader.stdout.read(W * H * 3)) == W * H * 3:
    frames.append(np.frombuffer(raw, np.uint8).reshape(H, W, 3))

ring = (radius > 380) & (radius < 480)
solid = alpha[..., 0] > 0.98
rays = np.array([f.max(axis=2)[ring].mean() for f in frames])
crown = np.array([f.max(axis=2)[solid].mean() for f in frames])


def over_time(level):
    """Today's fade in and out, without the wobble of single beams."""
    level = cv2.GaussianBlur(level.astype(np.float32)[None], (0, 0), 1.5)[0]
    return np.clip(level / np.median(level[90:205]), 0, 1)


rays, crown = over_time(rays), over_time(crown)
rays[0] = rays[-1] = 0

line = stills['line'].astype(np.float32)
padded = np.r_[line, line[:8]][None]
clear = stills['clear']
falloff = (stills['fade_a'] * 0.95 * clear).astype(np.float32)
glow = (0.10 * stills['glow'] * clear).astype(np.float32)
angle = stills['angle'].astype(np.float32)
row = np.zeros_like(angle)
grain = stills['grain'][..., 0]
tint = np.array([196, 128, 38], np.float32)
pale = np.array([255, 214, 150], np.float32)
covered = alpha[..., 0] > 0
cover = alpha[covered]
artwork = logo[..., 2::-1][covered]
still = cv2.GaussianBlur(frames[MEASURED_AT], (0, 0), 1)[covered].astype(np.float32)
SHINE = range(140, 180)


def encoder(name, size, rate, args):
    return subprocess.Popen(
        ['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', size,
         '-r', str(rate), '-i', '-', '-c:v', 'libx264', '-preset', 'slow', '-pix_fmt',
         'yuv420p', *args, '-movflags', '+faststart', f'{out}/{name}'], stdin=subprocess.PIPE)


full = encoder('embx_splash_hd.mp4', '1920x1080', 60,
               ['-profile:v', 'high', '-level', '4.2', '-crf', '14', '-maxrate', '8M', '-bufsize', '8M'])
small = encoder('embx_splash.mp4', '1280x720', 30,
                ['-profile:v', 'main', '-level', '3.1', '-crf', '14', '-maxrate', '3M', '-bufsize', '3M'])
for i, frame in enumerate(frames):
    turned = (angle + DEGREES_A_SECOND * (i - MEASURED_AT) / FPS) % 360 * 10
    light = (cv2.remap(padded, turned, row, cv2.INTER_LINEAR) * falloff + glow) * rays[i]
    lift = np.clip(light - 0.55, 0, 1)
    noise = grain * np.minimum(light * 20, 1)
    picture = cv2.merge([light * (tint[c] + (pale[c] - tint[c]) * lift) + noise for c in range(3)])
    picture = np.clip(picture + 0.5, 0, 255).astype(np.uint8)
    lit = artwork
    if i in SHINE:
        shine = cv2.GaussianBlur(frame, (0, 0), 1)[covered].astype(np.float32) - still
        lit = artwork + np.clip(shine - 3, 0, None) * (cover > 0.5)
    opacity = cover * crown[i]
    picture[covered] = np.clip(picture[covered] * (1 - opacity) + lit * opacity, 0, 255)
    full.stdin.write(picture.tobytes())
    if i % 2 == 0:
        small.stdin.write(cv2.resize(picture, (1280, 720), interpolation=cv2.INTER_AREA).tobytes())
for e in (full, small):
    e.stdin.close()
    if e.wait():
        sys.exit('encoding failed')
