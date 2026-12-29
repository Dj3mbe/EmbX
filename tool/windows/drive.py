"""Uses the installed Windows app as a person would, against the made-up server
in tool/pictures, and saves a picture after each step. $1: EmbX.exe, $2: output folder."""
import ctypes, pathlib, subprocess, sys, time
from ctypes import wintypes
from PIL import ImageGrab
from steps import STEPS

user32 = ctypes.windll.user32
user32.SetProcessDPIAware()
KEYS = {'enter': 0x0D, 'esc': 0x1B, 'tab': 0x09, 'space': 0x20, 'back': 0x08, 'left': 0x25, 'up': 0x26, 'right': 0x27, 'down': 0x28, 'f11': 0x7A}
out = pathlib.Path(sys.argv[2]); out.mkdir(exist_ok=True)
app = subprocess.Popen([sys.argv[1]])


def window():
    return user32.FindWindowW(None, 'EmbX')


def client():
    rect, at = wintypes.RECT(), wintypes.POINT(0, 0)
    user32.GetClientRect(window(), ctypes.byref(rect)); user32.ClientToScreen(window(), ctypes.byref(at))
    return at.x, at.y, rect.right, rect.bottom


def press(vk, shift=False):
    for code, up in ([(0x10, 0)] if shift else []) + [(vk, 0), (vk, 2)] + ([(0x10, 2)] if shift else []):
        user32.keybd_event(code, user32.MapVirtualKeyW(code, 0), up | (1 if 0x25 <= code <= 0x28 else 0), 0); time.sleep(.03)


def move(x, y):
    left, top, width, height = client()
    user32.SetCursorPos(int(left + x * width), int(top + y * height)); time.sleep(.2)


def do(step):
    match step:
        case ('wait', seconds): time.sleep(seconds)
        case ('key', name, *times):
            for _ in range(times[0] if times else 1): press(KEYS[name]); time.sleep(.25)
        case ('type', text):
            for c in text: code = user32.VkKeyScanW(ord(c)); press(code & 0xFF, bool(code & 0x100))
        case ('move', x, y): move(x, y)
        case ('click', x, y): move(x, y); user32.mouse_event(2, 0, 0, 0, 0); time.sleep(.05); user32.mouse_event(4, 0, 0, 0, 0)
        case ('wheel', turns): user32.mouse_event(0x800, 0, 0, ctypes.c_ulong(turns * 120), 0)
        case ('size', width, height): user32.SetWindowPos(window(), None, 20, 20, width, height, 4)
        case ('shot', name): ImageGrab.grab().save(out / f'{name}.png')


start = time.time()
while not (window() and user32.IsWindowVisible(window())):
    if app.poll() is not None: sys.exit(f'EmbX closed itself while starting, code {app.returncode}')
    if time.time() - start > 60: ImageGrab.grab().save(out / 'no-window.png'); sys.exit('no window after 60 seconds')
    time.sleep(.2)
print(f'window after {time.time() - start:.1f}s', flush=True)
user32.SetForegroundWindow(window())
for n, step in enumerate(STEPS):
    do((step[0], f'{n:02d}-{step[1]}') if step[0] == 'shot' else step)
    if app.poll() is not None: sys.exit(f'EmbX closed at step {n} {step}, code {app.returncode}')
    if user32.IsHungAppWindow(window()): print(f'not responding at step {n} {step}', flush=True)
print('still running at the end', flush=True)
app.kill()
