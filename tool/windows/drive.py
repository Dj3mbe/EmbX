"""Uses the installed Windows app as a person would, against the made-up server
in tool/pictures, and prints the words it reads off the window. $1: EmbX.exe."""
import csv, ctypes, datetime, io, itertools, json, os, pathlib, subprocess, sys, time, urllib.request
from ctypes import wintypes
import numpy
from PIL import Image, ImageChops, ImageGrab, ImageOps, ImageStat
from steps import STEPS
import pages

user32 = ctypes.windll.user32
user32.SetProcessDPIAware()
KEYS = {'enter': 0x0D, 'esc': 0x1B, 'tab': 0x09, 'space': 0x20, 'back': 0x08, 'left': 0x25, 'up': 0x26, 'right': 0x27, 'down': 0x28, 'f11': 0x7A}
missing = []
app = None


def window():
    # By its class, since the title names the film while one plays.
    return user32.FindWindowW('FLUTTER_RUNNER_WIN32_WINDOW', None)


def client():
    rect, at = wintypes.RECT(), wintypes.POINT(0, 0)
    user32.GetClientRect(window(), ctypes.byref(rect)); user32.ClientToScreen(window(), ctypes.byref(at))
    return at.x, at.y, rect.right, rect.bottom


def read_part(area):
    """The words in one part of the window, for a label that comes and goes."""
    picture = grab(); wide, high = picture.size
    left, top, right, bottom = area
    part = picture.crop((int(left * wide), int(top * high), int(right * wide), int(bottom * high)))
    at = wintypes.POINT(); user32.GetCursorPos(ctypes.byref(at))
    print(f'   mouse at {at.x - client()[0]},{at.y - client()[1]} reads ' + ' | '.join(text for text, _, _ in read(part)), flush=True)


def resize(width, height):
    """Gives the page itself this size, whatever the frame around it takes."""
    rect = wintypes.RECT(); user32.GetWindowRect(window(), ctypes.byref(rect))
    _, _, wide, high = client()
    user32.SetWindowPos(window(), None, 10, 10, width + rect.right - rect.left - wide, height + rect.bottom - rect.top - high, 4)


def film():
    """Where the film's own window is against the app's client area."""
    video = user32.FindWindowW('EMBX_VIDEO', None)
    if not video: return 'none'
    rect = wintypes.RECT(); user32.GetWindowRect(video, ctypes.byref(rect))
    left, top, width, height = client()
    under = user32.GetWindow(window(), 2)
    while under and not user32.IsWindowVisible(under): under = user32.GetWindow(under, 2)
    behind = under == video
    return f'{rect.right - rect.left}x{rect.bottom - rect.top} off by {rect.left - left},{rect.top - top}, {"right behind" if behind else "NOT right behind"}'


def press(vk, shift=False):
    for code, up in ([(0x10, 0)] if shift else []) + [(vk, 0), (vk, 2)] + ([(0x10, 2)] if shift else []):
        user32.keybd_event(code, user32.MapVirtualKeyW(code, 0), up | (1 if 0x25 <= code <= 0x28 else 0), 0); time.sleep(.03)


def move(x, y):
    left, top, width, height = client()
    user32.SetCursorPos(int(left + x * width), int(top + y * height)); time.sleep(.2)


def grab():
    left, top, width, height = client()
    return ImageGrab.grab((left, top, left + width, top + height)).convert('RGB')


def words():
    """Every line of text on the window with its middle, as shares of the window."""
    picture = grab()
    lines = read(picture)
    # Dark words on a lit button only show up the other way round.
    for text, x, y in read(ImageOps.invert(picture)):
        if not any(abs(x - a) < .04 and abs(y - b) < .02 for _, a, b in lines): lines.append((text, x, y))
    return sorted(lines, key=lambda line: (round(line[2], 2), line[1]))


def read(picture):
    width, height = picture.size
    picture.convert('L').resize((width * 2, height * 2)).save('window.png')
    table = subprocess.run([r'C:\Program Files\Tesseract-OCR\tesseract.exe', 'window.png', '-', '--psm', '11', '-c', 'thresholding_method=2', 'tsv'], capture_output=True, encoding='utf-8').stdout
    rows = [w for w in csv.DictReader(io.StringIO(table), delimiter='\t', quoting=csv.QUOTE_NONE) if float(w['conf']) > 40 and w['text'].strip()]
    lines = []
    for _, line in itertools.groupby(rows, key=lambda w: (w['block_num'], w['par_num'], w['line_num'])):
        line = list(line); box = [[int(w[k]) for k in ('left', 'top', 'width', 'height')] for w in line]
        right = max(x + w for x, _, w, _ in box); bottom = max(y + h for _, y, _, h in box)
        lines.append((' '.join(w['text'] for w in line), (min(b[0] for b in box) + right) / 4 / width, (min(b[1] for b in box) + bottom) / 4 / height))
    return lines


def show(name):
    picture = grab(); grey = picture.convert('L'); time.sleep(.7)
    moving = ImageStat.Stat(ImageChops.difference(picture, grab()).convert('L')).mean[0]
    print(f'== {time.strftime("%M:%S")} {name}: {picture.width}x{picture.height}, light {ImageStat.Stat(grey).mean[0]:.0f}, moving {moving:.2f}, film window {film()}', flush=True)
    small = list(grey.resize((24, 8)).tobytes())
    for row in range(8): print('   ' + ' '.join(f'{v:3d}' for v in small[row * 24:row * 24 + 24]), flush=True)
    for text, x, y in words(): print(f'   {x:.2f} {y:.2f}  {text}', flush=True)


def colors(*points):
    """The exact color at each point, as shares of the window."""
    picture = grab()
    print('   colors ' + ' '.join(f'{x},{y}={picture.getpixel((int(x * picture.width), int(y * picture.height)))}'.replace(', ', ',') for x, y in points), flush=True)


def specks():
    """Pixels of the one color that comes out white on some screens, and lone
    white pixels, which is what they look like there."""
    picture = grab(); wide, high = picture.size
    data = numpy.asarray(picture).astype(int)
    odd = int((data == (13, 11, 12)).all(axis=2).sum())
    near = [int((data == (13 + a, 11 + b, 12 + c)).all(axis=2).sum()) for a, b, c in ((1, 0, 0), (0, 1, 0), (0, 0, 1), (-1, 0, 0))]
    white = (data == 255).all(axis=2)[1:-1, 1:-1]
    dark = data.max(axis=2) < 90
    lone = white & dark[:-2, 1:-1] & dark[2:, 1:-1] & dark[1:-1, :-2] & dark[1:-1, 2:]
    print(f'   specks: {odd} pixels of 13,11,12, its neighbors {near}, {int(lone.sum())} lone white of {wide * high}', flush=True)


def watch(seconds):
    """How much of the picture changes, twice a second."""
    changes, last = [], grab()
    for _ in range(seconds * 2):
        time.sleep(.5); now = grab()
        changes.append(f'{ImageStat.Stat(ImageChops.difference(last, now).convert("L")).mean[0]:.2f}'); last = now
    print(f'   {time.strftime("%M:%S")} changes: ' + ' '.join(changes), flush=True)


def find(text):
    for _ in range(4):
        seen = words()
        for match in (lambda line: line.lower() == text.lower(), lambda line: text.lower() in line.lower()):
            for line, x, y in seen:
                if match(line): return x, y
        time.sleep(1)
    missing.append(text); print(f'== MISSING "{text}", reads ' + ' | '.join(line for line, _, _ in seen), flush=True)


def do(step):
    match step:
        case ('wait', seconds): time.sleep(seconds)
        case ('key', name, *times):
            print(f'   {time.strftime("%M:%S")} key {name}', flush=True)
            for _ in range(times[0] if times else 1): press(KEYS[name]); time.sleep(.25)
        case ('type', text):
            for c in text: code = user32.VkKeyScanW(ord(c)); press(code & 0xFF, bool(code & 0x100))
        case ('move', x, y): move(x, y)
        case ('press', text):
            if at := find(text): print(f'   presses "{text}" at {at[0]:.2f}, {at[1]:.2f}', flush=True); do(('click', *at))
        case ('calendar',): close(); fill_calendar(); start()
        case ('kids', on): close(); kids(on); start()
        case ('lights', name, x, y): lights(name, x, y)
        case ('lights', name, text):
            if at := find(text): lights(name, *at)
        case ('saved', key): saved(key)
        case ('beside', text, across):
            if at := find(text): do(('click', at[0] + across, at[1]))
        case ('see', text):
            if find(text): print(f'sees "{text}"', flush=True)
        case ('click', x, y): move(x, y); user32.mouse_event(2, 0, 0, 0, 0); time.sleep(.05); user32.mouse_event(4, 0, 0, 0, 0)
        case ('wheel', turns): user32.mouse_event(0x800, 0, 0, ctypes.c_ulong(turns * 120), 0)
        case ('shift wheel', turns): user32.keybd_event(0x10, 0, 0, 0); do(('wheel', turns)); time.sleep(.2); user32.keybd_event(0x10, 0, 2, 0)
        case ('size', width, height): user32.SetWindowPos(window(), None, 20, 20, width, height, 4)
        case ('colors', *points): colors(*points)
        case ('specks',): specks()
        case ('read', *area): read_part(area)
        case ('client', width, height): resize(width, height)
        case ('watch', seconds): watch(seconds)
        case ('place', x, y): user32.SetWindowPos(window(), None, x, y, 0, 0, 5)
        case ('minimize',): user32.ShowWindow(window(), 6)
        case ('restore',): user32.ShowWindow(window(), 9); user32.SetForegroundWindow(window())
        case ('show', name): show(name)
        case ('reopen',): close(); start()
        case ('set', key, value): close(); keep(key, value); start()
        case ('forget', *keys): close(); forget(keys); start()
        case ('bar',): bar()
        case ('drag', *points):
            move(*points[0]); user32.mouse_event(2, 0, 0, 0, 0)
            for point in points[1:]: move(*point)
            user32.mouse_event(4, 0, 0, 0, 0)
        case ('double', x, y):
            move(x, y)
            for flag in (2, 4, 2, 4): user32.mouse_event(flag, 0, 0, 0, 0); time.sleep(.05)
        case ('title',): title()
        case ('marks', y): marks(y)
        case ('older', version): close(); older(version); start()
        case ('updated', version): updated(version)
        case ('slow', on): pathlib.Path('slow').touch() if on else pathlib.Path('slow').unlink(missing_ok=True)
        case ('when', text, seconds): when(text, seconds)
        case ('youtube', video): youtube(video)
        case ('stand in', on): stand_in(on, 'www.youtube.com')
        case ('github', releases): github(releases)
        case ('browser',): browser()
        case ('steady', x, first, second): steady(x, first, second)
        case ('home',): home()
        case ('next up', how): pathlib.Path('nextup').write_text(how)
        case ('line', y): line(y)
        case ('starts', times): starts(times)
        case ('sound', *what): sound(*what)
        case ('hdr', *state): pretend_hdr(*state)
        case ('lines', name, up): lines(name, up)
        case ('open', link): close(); start(link)
        case ('maximize',): user32.ShowWindow(window(), 3)
        case ('page', name, *after): page(name, *after)
        case ('second', film, stream): close(); add_second(film, stream); start()


last_page = None


def page(name, after=False):
    """A title's page in numbers, and what scrolling moved since the last one."""
    global last_page
    picture = grab(); print(f'== {name}: {picture.width}x{picture.height} {pages.measure(picture)}', flush=True)
    if after: print(f'   went up by {pages.moved(last_page, picture)}', flush=True)
    for row in pages.grid(picture): print('   ' + row, flush=True)
    print('   reads ' + ' / '.join(f'{y:.2f} {text}' for text, _, y in read(picture)), flush=True); last_page = picture


def add_second(film, stream):
    """A second subtitle picked for a film earlier, as a phone or tablet can."""
    for file in pathlib.Path(os.environ['APPDATA']).rglob('shared_preferences.json'):
        saved = json.loads(file.read_text(encoding='utf-8'))
        who = f"{saved['flutter.pref_last_server_id']}_{saved['flutter.pref_last_user_id']}"
        saved['flutter.pref_secondary_subtitles_enabled'] = True
        saved[f'flutter.pref_item_secondary_subtitle_selection_{who}_{film}'] = json.dumps({'index': stream, 'ordinal': stream - 1, 'identity': {'Language': 'fre', 'DisplayTitle': 'French (SRT)', 'Codec': 'srt', 'IsExternal': False, 'IsForced': False}})
        file.write_text(json.dumps(saved), encoding='utf-8'); print(f'{file.parent.name}: French second for {film}', flush=True)


def lines(name, up):
    """Where each color of subtitle sits, with the controls up or away."""
    move(.5, .45) if up else time.sleep(7)
    seen, first = {}, None
    for turn in range(9):
        if up: move(.45 + turn % 2 / 50, .4)
        picture = grab(); data = numpy.asarray(picture).astype(int); first = picture if turn == 4 else first
        for color, rgb in (('text', (0, 255, 0)), ('styled', (255, 255, 0)), ('picture', (0, 0, 255)), ('second', (255, 0, 255))):
            rows = numpy.where((numpy.abs(data - rgb).sum(axis=2) < 110).sum(axis=1) > 5)[0]
            if len(rows): seen[color] = f'{rows[0] / len(data):.3f}-{(rows[-1] + 1) / len(data):.3f}'
        time.sleep(.25)
    foot = [f'{y:.2f} {text}' for text, _, y in read(first) if y > .35]
    print(f'== {name}, controls {"up" if up else "away"}: ' + (' '.join(f'{color} {at}' for color, at in seen.items()) or 'no subtitle') + f' | film window {film()} | reads: ' + ' / '.join(foot), flush=True)


def sound(*what):
    done = subprocess.run([sys.executable, str(pathlib.Path(__file__).with_name('sound.py')), *map(str, what)], capture_output=True, text=True, timeout=60)
    print(done.stdout.rstrip() or f'   NO SOUND CHECK: {done.stderr[-600:]}', flush=True)


screen = None


def pretend_hdr(state=None):
    """This machine's screen has no HDR, so Windows' answers about it are swapped
    inside the running app. 0 is a screen with HDR off, 2 one with HDR on, "off"
    is the real screen, and nothing only says how the app left it."""
    global screen
    kernel = ctypes.WinDLL('kernel32', use_last_error=True); memory = ctypes.WinDLL('psapi')
    for call, result in ((kernel.OpenProcess, wintypes.HANDLE), (kernel.VirtualAllocEx, ctypes.c_void_p)): call.restype = result
    kernel.VirtualAllocEx.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.c_size_t, wintypes.DWORD, wintypes.DWORD]
    kernel.VirtualProtectEx.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.c_size_t, wintypes.DWORD, ctypes.POINTER(wintypes.DWORD)]
    kernel.ReadProcessMemory.argtypes = kernel.WriteProcessMemory.argtypes = [wintypes.HANDLE, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_size_t, ctypes.c_void_p]
    pid = wintypes.DWORD(); user32.GetWindowThreadProcessId(window(), ctypes.byref(pid)); held = kernel.OpenProcess(0x1FFFFF, False, pid.value)
    def read_memory(at, size): data = ctypes.create_string_buffer(size); assert kernel.ReadProcessMemory(held, at, data, size, None), at; return data.raw
    def write(at, data): old = wintypes.DWORD(); kernel.VirtualProtectEx(held, at, len(data), 0x40, ctypes.byref(old)); assert kernel.WriteProcessMemory(held, at, bytes(data), len(data), None), at
    if screen is None or screen[0] != pid.value:
        if state is None: return print('   the app was never asked', flush=True)
        modules, needed = (ctypes.c_void_p * 1)(), wintypes.DWORD()
        memory.EnumProcessModules.argtypes = [wintypes.HANDLE, ctypes.c_void_p, wintypes.DWORD, ctypes.c_void_p]; memory.EnumProcessModules(held, modules, 8, ctypes.byref(needed))
        base = modules[0]; head = read_memory(base, 4096); at = int.from_bytes(head[60:64], 'little'); image = read_memory(base, int.from_bytes(head[at + 80:at + 84], 'little'))
        ask, tell = (ctypes.cast(call, ctypes.c_void_p).value for call in (user32.DisplayConfigGetDeviceInfo, user32.DisplayConfigSetDeviceInfo))
        slots = [image.find(call.to_bytes(8, 'little')) for call in (ask, tell)]
        if -1 in slots: return print("   this version never asks Windows about HDR", flush=True)
        page = kernel.VirtualAllocEx(held, None, 4096, 0x3000, 0x40); cell = b'\x49\xBA' + page.to_bytes(8, 'little')
        asked = b'\x83\x39\x0F\x75\x1A' + cell + b'\x41\x8B\x02\x89\x41\x20\xC7\x41\x14\x10\x00\x00\x00\x31\xC0\xC3\x48\xB8' + ask.to_bytes(8, 'little') + b'\xFF\xE0'
        told = b'\x83\x39\x10\x75\x15' + cell + b'\x8B\x41\x14\x01\xC0\x41\x89\x02\x31\xC0\xC3\x31\xC0\xC3'
        write(page + 64, asked); write(page + 256, told); write(base + slots[0], (page + 64).to_bytes(8, 'little')); write(base + slots[1], (page + 256).to_bytes(8, 'little'))
        screen = pid.value, page
    if state is not None: write(screen[1], state.to_bytes(4, 'little')); user32.PostMessageW(window(), 0x7E, 32, 1080 << 16 | 1920)
    print(f"   {time.strftime('%M:%S')} Windows says HDR is {'on' if int.from_bytes(read_memory(screen[1], 4), 'little') == 2 else 'off'}", flush=True)


def home():
    """Back by each page's arrow until one has the top bar, then its Home tab."""
    for _ in range(6):
        if any(line.lower().startswith(('home', 'movies')) and y < .11 and .28 < x < .5 for line, x, y in words()): return do(('click', .33, .07))
        # Settings goes back a page by Esc.
        do(('key', 'esc') if any(line == 'Settings' and x < .2 and y < .14 for line, x, y in words()) else ('click', .04, .052)); time.sleep(3)
    missing.append('a way back to Home'); show('NO WAY HOME')


def when(text, seconds):
    """Whether a text is on the window, over and over for a while."""
    began, seen = time.time(), []
    while time.time() - began < seconds: seen.append(f'{time.time() - began:.0f}s {"yes" if any(text.lower() in line.lower() for line, _, _ in words()) else "no"}')
    print(f'   {text}: ' + ', '.join(seen), flush=True)


def youtube(video):
    """What YouTube answers this machine when asked as the app asks it."""
    visitor = None
    for _ in range(2):
        client = {'clientName': 'VISIONOS', 'clientVersion': '1.02', 'hl': 'en', 'gl': 'US', 'deviceMake': 'Apple', 'deviceModel': 'RealityDevice17,1', 'osName': 'visionOS', 'osVersion': '26.5.23O471'}
        if visitor: client['visitorData'] = visitor
        asked = urllib.request.Request('https://www.youtube.com/youtubei/v1/player?prettyPrint=false', json.dumps({'videoId': video, 'context': {'client': client}, 'contentCheckOk': True, 'racyCheckOk': True}).encode(),
            {'Content-Type': 'application/json', 'User-Agent': 'Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15', 'Origin': 'https://www.youtube.com',
             'X-YouTube-Client-Name': '101', 'X-YouTube-Client-Version': '1.02', **({'X-Goog-Visitor-Id': visitor} if visitor else {})})
        try: told = json.load(urllib.request.urlopen(asked, timeout=10))
        except Exception as error: return print(f'   YouTube: {error!r}', flush=True)
        play = told.get('playabilityStatus', {}); visitor = told.get('responseContext', {}).get('visitorData')
        print(f"   YouTube: {play.get('status')} {play.get('reason', '')}, a stream: {'hlsManifestUrl' in told.get('streamingData', {})}", flush=True)
        if play.get('status') == 'OK': return


def steady(x, first, second):
    """The stretches down the window that change as the mouse goes from one row
    to another. Two rows changing is the highlight; more is the list moving."""
    move(x, first); time.sleep(.6); before = grab()
    move(x, second); time.sleep(.6); change = numpy.asarray(ImageChops.difference(before, grab()).convert('L')).astype(int)
    change = change[:, int(change.shape[1] * (x - .1)):int(change.shape[1] * (x + .14))]
    high, found = change.shape[0], []
    for y in numpy.nonzero((change > 24).sum(axis=1) > 2)[0]:
        if found and y - found[-1][1] < 5: found[-1][1] = y
        else: found.append([y, y])
    print(f'   from {first} to {second} changes down: ' + ' '.join(f'{a / high:.3f}-{b / high:.3f}' for a, b in found), flush=True)


def github(releases):
    """Stands in for GitHub with these releases, "now" being the installed
    version, or lets the app out to the real one."""
    stand_in(releases is not None, 'api.github.com github.com')
    pathlib.Path('github.json').write_text(json.dumps({tag: version() if name == 'now' else name for tag, name in (releases or {}).items()}))


def stand_in(on, site):
    """Sends what the app asks a site to the made-up one, or lets it out."""
    hosts = pathlib.Path(os.environ['SystemRoot'], 'System32/drivers/etc/hosts'); line = f'\n127.0.0.1 {site}'
    text = hosts.read_text().replace(line, ''); hosts.write_text(text + line if on else text)
    subprocess.run(['ipconfig', '/flushdns'], capture_output=True)


def browser():
    """Whether a web browser opened, which is then closed."""
    names = ['msedge.exe', 'chrome.exe', 'firefox.exe']; running = subprocess.run(['tasklist'], capture_output=True, text=True).stdout.lower()
    print('   browsers open: ' + (', '.join(name for name in names if name in running) or 'none'), flush=True)
    for name in names: subprocess.run(['taskkill', '/f', '/im', name], capture_output=True)
    user32.SetForegroundWindow(window())


def keep(key, value):
    """Changes one of the app's saved settings while it is closed."""
    for file in pathlib.Path(os.environ['APPDATA']).rglob('shared_preferences.json'):
        saved = json.loads(file.read_text(encoding='utf-8')); saved[f'flutter.{key}'] = value
        file.write_text(json.dumps(saved), encoding='utf-8'); print(f'{file.parent.name}: {key} = {value}', flush=True)


def lights(name, x, y):
    """What changes under the mouse, and whether it turns into a hand there."""
    move(.5, .003); time.sleep(.6); before, arrow = grab(), cursor()
    move(x, y); time.sleep(.6); change = ImageChops.difference(before, grab()).convert('L').point(lambda v: 255 if v > 14 else 0)
    wide, high = change.size
    near = Image.new('L', change.size); part = [int(max(0, x - .2) * wide), int(max(0, y - .3) * high), int(min(1, x + .2) * wide), int(min(1, y + .3) * high)]
    near.paste(change.crop(part), part[:2]); box = near.getbbox()
    where = 'nothing' if box is None else f'{box[0] / wide:.3f}-{box[2] / wide:.3f} across, {box[1] / high:.3f}-{box[3] / high:.3f} down'
    if box is None: missing.append(f'{name} lighting up')
    print(f'   mouse on {name} at {x:.3f},{y:.3f} lights {where}, pointer {arrow} becomes {cursor()}', flush=True)


class Pointer(ctypes.Structure):
    _fields_ = [('size', wintypes.DWORD), ('flags', wintypes.DWORD), ('cursor', wintypes.HANDLE), ('at', wintypes.POINT)]


def cursor():
    now = Pointer(); now.size = ctypes.sizeof(now); user32.GetCursorInfo(ctypes.byref(now))
    return 'hidden' if not now.flags & 1 else f'{now.cursor:x}'


def fill_calendar():
    """This week and the next for the calendar, as the app keeps them."""
    today = datetime.datetime.combine(datetime.date.today(), datetime.time()); now = datetime.datetime.now().isoformat()
    first = today - datetime.timedelta(days=(today.weekday() + 1) % 7)
    names = {'201': 'Harbour Nine', '202': 'The Long Fields', '203': 'Station Kestrel', '204': 'Foxglove Lane', '205': 'Nightferry'}
    shows = [{'tmdb': i, 'series': i, 'name': name, 'airTime': 1260, 'datesAt': now, 'episodes': [
        {'s': 2, 'e': day + 1, 't': f'Part {day + 1}', 'd': (first + datetime.timedelta(days=day)).isoformat() + '.000Z'} for day in range(14)]} for i, name in names.items()]
    # Enough shows a day to run past the window.
    shows += [{**show, 'tmdb': f'9{n}{show["tmdb"]}', 'name': f'{show["name"]} {n}'} for n in (2, 3) for show in shows]
    for file in pathlib.Path(os.environ['APPDATA']).rglob('shared_preferences.json'):
        (file.parent / 'episode_calendar.json').write_text(json.dumps({'account': 'http://127.0.0.1:8096|shotsuser', 'followedAt': now, 'shows': shows}), encoding='utf-8')


def kids(on):
    """Turns Kids Mode on or off for the account that is signed in."""
    for file in pathlib.Path(os.environ['APPDATA']).rglob('shared_preferences.json'):
        name = next(k for k in json.loads(file.read_text(encoding='utf-8')) if k.startswith('flutter.pref_merge_continue_watching_next_up_'))
        keep('pref_kids_mode' + name.removeprefix('flutter.pref_merge_continue_watching_next_up'), on)


def saved(key):
    """What the app has saved under names that hold this."""
    for file in pathlib.Path(os.environ['APPDATA']).rglob('shared_preferences.json'):
        held = {k[8:]: v for k, v in json.loads(file.read_text(encoding='utf-8')).items() if key in k}
        print(f'   saved {held}', flush=True)


def forget(keys):
    """Takes saved settings out while the app is closed, as if never saved."""
    for file in pathlib.Path(os.environ['APPDATA']).rglob('shared_preferences.json'):
        saved = json.loads(file.read_text(encoding='utf-8'))
        gone = [name for name in saved if any(name.startswith(f'flutter.{key}') for key in keys)]
        for name in gone: del saved[name]
        file.write_text(json.dumps(saved), encoding='utf-8'); print(f'forgot {gone}', flush=True)


def title():
    text = ctypes.create_unicode_buffer(200); user32.GetWindowTextW(window(), text, 200)
    left, top, width, height = client()
    full = (width, height) == (user32.GetSystemMetrics(0), user32.GetSystemMetrics(1))
    print(f'   title "{text.value}", page {width}x{height} at {left},{top}, {"full screen" if full else "a window"}', flush=True)


def version():
    """The version EmbX.exe carries, read off its version block."""
    data = pathlib.Path(sys.argv[1]).read_bytes(); at = data.index('ProductVersion'.encode('utf-16-le'))
    return data[at + 30:at + 80].decode('utf-16-le', 'ignore').strip('\0').split('\0')[0].split('+')[0]


def older(name):
    """Makes the installed copy say it is an older version, for its updater."""
    now = version(); assert len(now) == len(name), now
    file = pathlib.Path(sys.argv[1])
    file.write_bytes(file.read_bytes().replace(now.encode('utf-16-le'), name.encode('utf-16-le')))
    print(f'{now} now says {version()}', flush=True)


class Reopened:
    """The copy an update opened, which this did not start itself."""
    returncode = None
    def poll(self): return None if window() else 1
    def wait(self, seconds): time.sleep(5); return 0
    def kill(self): subprocess.run(['taskkill', '/f', '/im', 'EmbX.exe'])


def updated(older_name):
    """Waits for an update to replace the app and open it again."""
    global app
    began = time.time()
    while app.poll() is None:
        if time.time() - began > 120: missing.append('the app closing to update'); return show('NOT UPDATED')
        time.sleep(.5)
    print(f'closed to update after {time.time() - began:.0f}s', flush=True)
    while not window():
        if time.time() - began > 240: sys.exit('the update did not open EmbX again')
        time.sleep(.5)
    print(f'open again after {time.time() - began:.0f}s, version {version()}', flush=True)
    if version() == older_name: missing.append('a new version')
    app = Reopened(); user32.SetForegroundWindow(window())


def marks(y):
    """The stretches along a line that stand out from what is behind them."""
    line = grab().convert('L'); wide, high = line.size
    row = numpy.asarray(line).astype(int)[int(y * high)]
    behind, found = numpy.median(row), []
    for x in numpy.nonzero(abs(row - behind) > 40)[0]:
        if found and x - found[-1][1] < wide * .012: found[-1][1] = x
        else: found.append([x, x])
    print(f'   marks at {y}: ' + ' '.join(f'{a / wide:.3f}-{b / wide:.3f}' for a, b in found), flush=True)


def line(y):
    """The colors along a line, as one letter for each share of the window."""
    picture = grab().convert('HSV'); wide, high = picture.size; row = ''
    for n in range(120):
        hue, full, light = picture.getpixel((int((n + .5) * wide / 120), int(y * high)))
        row += '.' if light < 70 else 'w' if full < 60 else 'roygcbp'[min(6, int(hue / 255 * 7 + .5) % 7)]
    print(f'   along {y}: {row}', flush=True)


def starts(times):
    """Opens the app over and over, and presses a key on Home each time to see
    that it still answers."""
    frozen = []
    for n in range(1, times + 1):
        close(); start(); time.sleep(6); before = grab()
        press(KEYS['right']); time.sleep(1.2)
        change = ImageStat.Stat(ImageChops.difference(before, grab()).convert('L')).mean[0]
        if user32.IsHungAppWindow(window()) or change < .3: frozen.append(n); show(f'start {n} FROZEN, change {change:.2f}')
    print(f'   opened {times} times, frozen {frozen or "never"}', flush=True)
    if frozen: missing.append('Home answering')


def bar():
    """The color of the window's own title bar."""
    rect = wintypes.RECT(); user32.GetWindowRect(window(), ctypes.byref(rect))
    middle, top = (rect.left + rect.right) // 2, rect.top + 14
    print(f'   title bar {ImageGrab.grab((middle, top, middle + 1, top + 1)).convert("RGB").getpixel((0, 0))}', flush=True)


def start(*link):
    global app
    app = subprocess.Popen([sys.argv[1], *link]); began = time.time()
    while not (window() and user32.IsWindowVisible(window())):
        if app.poll() is not None: sys.exit(f'EmbX closed itself while starting, code {app.returncode}')
        if time.time() - began > 60: sys.exit('no window after 60 seconds')
        time.sleep(.2)
    print(f'window after {time.time() - began:.1f}s', flush=True)
    user32.SetForegroundWindow(window())


def close():
    began = time.time(); user32.PostMessageW(window(), 0x10, 0, 0)
    print(f'closed with code {app.wait(30)} after {time.time() - began:.1f}s', flush=True)


start()
for n, step in enumerate(STEPS):
    do(step)
    if app.poll() is not None: sys.exit(f'EmbX closed at step {n} {step}, code {app.returncode}')
    if user32.IsHungAppWindow(window()): print(f'not responding at step {n} {step}', flush=True)
print('still running at the end', flush=True)
app.kill()
if missing: sys.exit(f'never seen: {missing}')
