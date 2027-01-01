"""Where the app's own player library puts subtitles when it's asked to move them.
$1: the player library, $2: a folder to make the films in."""
import ctypes, sys, time

import numpy as np

from subtitled import films

sys.stdout.reconfigure(encoding='utf-8', errors='replace')
library = ctypes.CDLL(sys.argv[1])
P, S = ctypes.c_void_p, ctypes.c_char_p
library.mpv_create.restype = library.mpv_get_property_string.restype = library.mpv_wait_event.restype = P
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
        library.mpv_initialize(self.player)
        self.context = P(); library.mpv_render_context_create(ctypes.byref(self.context), self.player, params((1, S(b'sw'))))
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


tall, wide = films(sys.argv[2])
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
