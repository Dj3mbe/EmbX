"""Where the app's own player library puts subtitles when it's asked to move them.
$1: the player library, $2: a folder to make the films in."""
import ctypes, os, struct, subprocess, sys, time

import numpy as np

sys.stdout.reconfigure(encoding='utf-8', errors='replace')
library = ctypes.CDLL(sys.argv[1])
P, S = ctypes.c_void_p, ctypes.c_char_p
library.mpv_create.restype = library.mpv_get_property_string.restype = P
for call, kinds in dict(initialize=[P], set_option_string=[P, S, S], set_property_string=[P, S, S], get_property_string=[P, S], command_string=[P, S], terminate_destroy=[P], render_context_create=[P, P, P], render_context_render=[P, P], render_context_update=[P], render_context_free=[P], wait_event=[P, ctypes.c_double]).items():
    getattr(library, f'mpv_{call}').argtypes = kinds
library.mpv_render_context_update.restype = ctypes.c_uint64


class Param(ctypes.Structure): _fields_ = [('kind', ctypes.c_int), ('data', P)]


def params(*pairs): return (Param * (len(pairs) + 1))(*(Param(kind, ctypes.cast(data, P)) for kind, data in pairs), Param(0, None))


class Player:
    def __init__(self, film, size, **options):
        self.size = size; self.player = library.mpv_create()
        for key, value in {'vo': 'libmpv', 'config': 'no', 'ao': 'null', 'osd_level': '0', 'pause': 'yes', 'start': '2', 'sid': 'no', 'hwdec': 'no', 'sub_margin_y': '29', 'sub_font_size': '46', 'sub_ass_override': 'no', **options}.items():
            library.mpv_set_option_string(self.player, key.replace('_', '-').encode(), value.encode())
        print('starts with', library.mpv_initialize(self.player))
        self.context = P(); print('draws with', library.mpv_render_context_create(ctypes.byref(self.context), self.player, params((1, S(b'sw')))))
        self.pixels = ctypes.create_string_buffer(size[0] * size[1] * 4)
        library.mpv_command_string(self.player, f'loadfile "{film}"'.replace('\\', '/').encode()); self.wait(2)

    def draw(self):
        (width, height), stride = self.size, ctypes.c_size_t(self.size[0] * 4)
        area = (ctypes.c_int * 2)(width, height)
        library.mpv_render_context_render(self.context, params((17, area), (18, S(b'rgb0')), (19, ctypes.pointer(stride)), (20, self.pixels)))
        return np.frombuffer(self.pixels, np.uint8).reshape(height, width, 4)[:, :, :3].astype(int)

    def wait(self, seconds):
        until = time.time() + seconds
        while time.time() < until:
            while ctypes.c_int.from_address(library.mpv_wait_event(self.player, 0)).value: pass
            if library.mpv_render_context_update(self.context) & 1: self.draw()
            time.sleep(.002)

    def set(self, key, value):
        began = time.perf_counter()
        if library.mpv_set_property_string(self.player, key.encode(), str(value).encode()) < 0: print(f'  {key}={value} was refused')
        return (time.perf_counter() - began) * 1000

    def get(self, key):
        found = library.mpv_get_property_string(self.player, key.encode())
        return ctypes.string_at(found).decode() if found else None

    def look(self): self.wait(.4); return self.draw()
    def close(self): library.mpv_render_context_free(self.context); library.mpv_terminate_destroy(self.player)


def bands(picture, color=(255, 255, 255)):
    hit = np.abs(picture - np.array(color)).sum(2) < 90; found = []
    for y in np.where(hit.any(1))[0]:
        if found and y - found[-1][1] < 12: found[-1][1] = y
        else: found.append([y, y])
    return ' '.join(f'{top / len(picture):.3f}-{(bottom + 1) / len(picture):.3f}' for top, bottom in found) or 'none'


def clock(seconds, mark): return f'{seconds // 3600:02}:{seconds // 60 % 60:02}:{seconds % 60:02}{mark}'


def picture_subtitle(path, width, height, top):
    w, h = width // 2, height // 12; x = (width - w) // 2; line = b''
    for color, run in ((1, w // 3), (0, w // 3), (1, w - w // 3 * 2)): line += bytes([0, (0xC0 if color else 0x40) | run >> 8, run & 255]) + (b'\1' if color else b'')
    body, data = struct.pack('>HH', w, h) + (line + b'\0\0') * h, b''
    for number, start in enumerate(range(1, 118, 5)):
        for shown, at in ((1, start), (0, start + 4)):
            def part(kind, inside): return b'PG' + struct.pack('>IIBH', at * 90000, 0, kind, len(inside)) + inside
            data += part(0x16, struct.pack('>HHBHBBBB', width, height, 0x10, number * 2 + 1 - shown, 0x80, 0, 0, shown) + (struct.pack('>HBBHH', 0, 0, 0, x, top) if shown else b''))
            data += part(0x17, struct.pack('>BBHHHH', 1, 0, x, top, w, h))
            if shown: data += part(0x14, bytes([0, 0, 1, 235, 128, 128, 255])) + part(0x15, struct.pack('>HBB', 0, 0, 0xC0) + struct.pack('>I', len(body))[1:] + body)
            data += part(0x80, b'')
    with open(path, 'wb') as file: file.write(data)


STYLED = '''[Script Info]
ScriptType: v4.00+
PlayResX: 1280
PlayResY: 720

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: D,Arial,48,&H00FFFFFF,&H000000FF,&H00000000,&H80000000,0,0,0,0,100,100,0,0,1,2,2,2,10,10,30,1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
'''


def films(folder):
    os.makedirs(folder, exist_ok=True); at = lambda name: os.path.join(folder, name)
    for name, text in (('one.srt', 'Subtitle line one\nand line two'), ('two.srt', 'Second language')):
        with open(at(name), 'w') as file:
            for number, start in enumerate(range(1, 118, 5), 1): file.write(f"{number}\n{clock(start, ',000')} --> {clock(start + 4, ',000')}\n{text}\n\n")
    with open(at('styled.ass'), 'w') as file:
        file.write(STYLED)
        for start in range(1, 118, 5):
            for text in ('Styled line one\\Nand line two', '{\\an8\\1c&H00FFFF&}Top line', '{\\pos(300,360)\\1c&HFFFF00&\\fs30}SIGN', '{\\pos(1000,680)\\1c&HFF00FF&\\fs30}SIGN LOW'):
                file.write(f"Dialogue: 0,{clock(start, '.00')},{clock(start + 4, '.00')},D,,0,0,0,,{text}\n")
    for name, height in (('tall', 1080), ('wide', 804)):
        picture_subtitle(at(f'{name}.sup'), 1920, height, height * 17 // 20)
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'lavfi', '-i', f'testsrc2=s=1920x{height}:r=24:d=120,eq=brightness=-0.5:contrast=0.5', '-i', at('one.srt'), '-i', at('styled.ass'), '-i', at(f'{name}.sup'), '-i', at('two.srt'), *(part for n in range(5) for part in ('-map', str(n))), '-c:v', 'libx264', '-preset', 'ultrafast', '-c:s', 'copy', at(f'{name}.mkv')], check=True)
    return at('tall.mkv'), at('wide.mkv')


tall, wide = films(sys.argv[2]); print('films made')
for film, size, name in ((tall, (1280, 720), '16:9'), (wide, (1280, 536), 'wide film, no bars'), (wide, (1280, 720), 'wide film, bars drawn by the player')):
    player = Player(film, size); print(f"==== {name}, {player.get('mpv-version')}")
    for sid, kind, ways in ((1, 'text', ('no',)), (2, 'styled', ('no', 'yes', 'scale', 'force')), (3, 'picture', ('no',))):
        player.set('sid', sid); still = None
        for way in ways:
            player.set('sub-ass-override', way)
            for place in (100, 80, 70.5):
                player.set('sub-pos', place); seen = player.look()
                if place == 100 and still is None: still = seen
                same = f', {np.abs(seen - still).max()} off the first' if place == 100 else ''
                print(f"  {kind:8}{way:6}{place:5}: {bands(seen)}" + (f' | low sign {bands(seen, (255, 0, 255))} | top {bands(seen, (255, 255, 0))}' if sid == 2 else '') + same, flush=True)
        player.set('sub-ass-override', 'no'); player.set('sub-pos', 100)
    player.set('sid', 1); player.set('secondary-sid', 4)
    for first, second in ((100, 85), (80, 65), (80.5, 65.5)):
        player.set('sub-pos', first); player.set('secondary-sub-pos', second); print(f'  two      {first} and {second}: {bands(player.look())}')
    player.close()

print('==== while it plays')
player = Player(tall, (1280, 720), pause='no'); player.wait(3)
for sid, kind in ((1, 'text'), (2, 'styled'), (3, 'picture')):
    player.set('sid', sid); player.set('sub-ass-override', 'no'); player.wait(2)
    for key, values in (('sub-pos', (80, 100) * 5), ('sub-ass-override', ('scale', 'no') * 5)):
        before = [player.get(name) for name in ('frame-drop-count', 'decoder-frame-drop-count')]; took = []
        for value in values: took.append(player.set(key, value)); player.wait(.4)
        print(f"  {kind:8}{key}: at most {max(took):.1f} ms, frames dropped {before} then {[player.get(name) for name in ('frame-drop-count', 'decoder-frame-drop-count')]}", flush=True)
player.close()
