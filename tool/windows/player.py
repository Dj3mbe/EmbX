"""The app's own player library, asked to pass sound through as the app asks it.
$1: libmpv-2.dll, $2: a film, $3: what to try."""
import ctypes, sys, time

sys.stdout.reconfigure(encoding='utf-8', errors='replace')
library = ctypes.CDLL(sys.argv[1])
library.mpv_create.restype = ctypes.c_void_p
library.mpv_get_property_string.restype = ctypes.c_void_p
library.mpv_wait_event.restype = ctypes.c_void_p
for call, kinds in (('initialize', 'p'), ('set_option_string', 'pss'), ('set_property_string', 'pss'), ('get_property_string', 'ps'), ('command_string', 'ps'), ('request_log_messages', 'ps'), ('terminate_destroy', 'p')):
    getattr(library, f'mpv_{call}').argtypes = [{'p': ctypes.c_void_p, 's': ctypes.c_char_p}[kind] for kind in kinds]
library.mpv_wait_event.argtypes = [ctypes.c_void_p, ctypes.c_double]


class Event(ctypes.Structure): _fields_ = [('id', ctypes.c_int), ('error', ctypes.c_int), ('user', ctypes.c_uint64), ('data', ctypes.c_void_p)]
class Line(ctypes.Structure): _fields_ = [('prefix', ctypes.c_char_p), ('level', ctypes.c_char_p), ('text', ctypes.c_char_p)]


def run(name, wanted, then=()):
    print(f'==== {name}: {wanted}', flush=True)
    player = library.mpv_create(); began = time.time()
    for key, value in {'vo': 'null', 'config': 'no', 'osc': 'no', 'load-scripts': 'no', 'ytdl': 'no', **wanted}.items(): library.mpv_set_option_string(player, key.encode(), value.encode())
    library.mpv_request_log_messages(player, b'v'); library.mpv_initialize(player); library.mpv_command_string(player, f'loadfile "{sys.argv[2]}"'.replace('\\', '/').encode())
    steps = [(2, None), *then, (then[-1][0] + 2 if then else 4, None)]
    while steps:
        event = Event.from_address(library.mpv_wait_event(player, .1))
        if event.id == 2:
            line = Line.from_address(event.data)
            if line.prefix.decode().startswith(('ao', 'cplayer', 'ad', 'af')) and b'Set property' not in line.text and b'option' not in line.text: print(f'  {time.time() - began:4.1f} [{line.prefix.decode()}] {line.text.decode(errors='replace').strip()[:190]}', flush=True)
        if time.time() - began > steps[0][0]:
            _, step = steps.pop(0)
            if step: print(f'  {time.time() - began:4.1f} > {step}', flush=True); library.mpv_command_string(player, step.encode())
            said = []
            for key in ('time-pos', 'audio-pts', 'core-idle', 'current-ao', 'audio-params/format', 'audio-out-params/format', 'audio-out-params/channels', 'pause', 'paused-for-cache', 'aid', 'eof-reached'):
                found = library.mpv_get_property_string(player, key.encode()); said.append(f"{key}={ctypes.string_at(found).decode() if found else '-'}")
            print(f'  {time.time() - began:4.1f} ' + ' '.join(said), flush=True)
    library.mpv_terminate_destroy(player)


WAYS = {
    'refused': lambda: (
        run('left alone', {'audio-spdif': 'ac3'}),
        run('put right while it plays', {'audio-spdif': 'ac3'}, [(2.5, 'set audio-spdif ""'), (2.6, 'set aid no'), (2.7, 'set aid 1')])),
    'downmix': lambda: (
        run('asked for stereo', {'audio-channels': 'stereo'}),
        run('mixed first', {'audio-channels': 'stereo'}, [(.1, 'af add @embx-downmix:format:channels=stereo'), (4, 'af remove @embx-downmix')])),
}
WAYS[sys.argv[3]]()
