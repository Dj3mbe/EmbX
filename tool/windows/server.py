"""The made-up server of tool/pictures, printing what the app reports while it plays."""
import json, pathlib, sys, time
source = pathlib.Path(__file__).parent.parent / 'pictures' / 'server.py'
sys.path.insert(0, str(source.parent))
code = source.read_text(encoding='utf-8')
quiet = "        if p.startswith('/Sessions/') or method == 'POST': return self.out({})\n"
assert code.count(quiet) == 1
code = code.replace(quiet, "        if p.startswith('/Sessions/Playing'): report(p, body)\n" + quiet)
video = "p, re.I) and '/Subtitles/' not in p: "
assert code.count(video) == 1
code = code.replace(video, video + "asked(self.headers.get('Range')); ")


def stamp(): return time.strftime('%M:%S')


def report(path, body):
    d = json.loads(body or b'{}')
    print(f"   {stamp()} server: {path.rsplit('/', 1)[1]} {d.get('EventName', '')} at {(d.get('PositionTicks') or 0) / 1e7:.1f}s paused={d.get('IsPaused')}", flush=True)


def asked(what): print(f'   {stamp()} server: film from {what}', flush=True)


# More libraries, as a real server has, so the top bar has groups to fill.
views = "VIEWS = [('4', 'Movies', 'movies'), ('7756', 'TV Shows', 'tvshows'), ('5000', 'Collections', 'boxsets')]\n"
assert code.count(views) == 1
code = code.replace(views, """VIEWS = [('5000', 'Collections', 'boxsets'), ('4', 'Movies', 'movies'), ('3342', 'Movies (4K/DV/HDR)', 'movies'), ('4571', 'Movies (Anime)', 'movies'),
         ('4918', 'Movies (Kids)', 'movies'), ('6', 'Movies (Remux)', 'movies'), ('6001', 'Playlists', 'playlists'), ('6002', 'Sports (PPV)', 'homevideos'),
         ('6003', 'Sports (Replay)', 'homevideos'), ('7756', 'TV Shows', 'tvshows'), ('7757', 'TV Shows (Anime)', 'tvshows'), ('7758', 'TV Shows (Kids)', 'tvshows')]
""")

# A cast that runs past the window.
assert code.count("'People': CAST") == 2
code = code.replace("'People': CAST", "'People': [{**p, 'Id': p['Id'] if n < len(CAST) else f'{p[\"Id\"]}{n}'} for n, p in enumerate(CAST * 3)]")

exec(compile(code, str(source), 'exec'))
