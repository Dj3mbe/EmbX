"""The made-up server of tool/pictures, printing what the app reports while it plays."""
import hashlib, http.server, json, pathlib, ssl, sys, threading, time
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
    print(f"   {stamp()} server: {path.rsplit('/', 1)[1]} {d.get('EventName', '')} of {d.get('ItemId')} {d.get('MediaSourceId')} at {(d.get('PositionTicks') or 0) / 1e7:.1f}s paused={d.get('IsPaused')}", flush=True)


def asked(what): print(f'   {stamp()} server: film from {what}', flush=True)


# More libraries, as a real server has, so the top bar has groups to fill.
views = "VIEWS = [('4', 'Movies', 'movies'), ('7756', 'TV Shows', 'tvshows'), ('5000', 'Collections', 'boxsets')]\n"
assert code.count(views) == 1
code = code.replace(views, """VIEWS = [('5000', 'Collections', 'boxsets'), ('4', 'Movies', 'movies'), ('3342', 'Movies (4K/DV/HDR)', 'movies'), ('4571', 'Movies (Anime)', 'movies'), ('7', 'Movies (Non-English)', 'movies'),
         ('4918', 'Movies (Kids)', 'movies'), ('6', 'Movies (Remux)', 'movies'), ('6001', 'Playlists', 'playlists'), ('6002', 'Sports (PPV)', 'homevideos'),
         ('6003', 'Sports (Replay)', 'homevideos'), ('7756', 'TV Shows', 'tvshows'), ('7757', 'TV Shows (Anime)', 'tvshows'), ('7758', 'TV Shows (Kids)', 'tvshows')]
""")

# A cast that runs past the window.
assert code.count("'People': CAST") == 2
code = code.replace("'People': CAST", "'People': [{**p, 'Id': p['Id'] if n < len(CAST) else f'{p[\"Id\"]}{n}'} for n, p in enumerate(CAST * 3)]")

# A film and a show in 4K with an HD copy each in another library, which only
# their shared id leads to, a film in 4K alone, and a trailer.
queue = "RESUME, NEXTUP = "
assert code.count(queue) == 1
code = code.replace(queue, """
def widen(item):
    item.update(Width=3840, Height=2160)
    for s in item['MediaSources']: s['Name'] = '4K'; s['MediaStreams'][0].update(Width=3840, Height=2160, DisplayTitle='4K H264')
for i in ('103', '205'):
    ITEMS[i]['ProviderIds'] = {'Tvdb': f'9{i}'}
    for item in [x for x in ITEMS.values() if x['Id'] == i or x['Id'].startswith(i + 's')]:
        copy = json.loads(json.dumps(item).replace(f'"{i}', f'"hd{i}').replace(f'"ms{i}', f'"mshd{i}')); ITEMS[copy['Id']] = copy
        if 'MediaSources' in item: widen(item)
widen(ITEMS['110'])
ITEMS['103']['RemoteTrailers'] = [{'Url': 'https://www.youtube.com/watch?v=Way9Dexny3w', 'Name': 'Trailer'}]
""" + queue)
match = "if g('anyprovideridequals'): l = []"
assert code.count(match) == 1
code = code.replace(match, """if g('anyprovideridequals'): return [x for x in ITEMS.values() if x['Type'] in types and {f'{k.lower()}.{v}' for k, v in x['ProviderIds'].items()} & set(g('anyprovideridequals').split(','))]
    if not parent.startswith('hd'): l = [x for x in l if not x['Id'].startswith('hd')]""")

# Every film and show known to TMDB, as on a real server.
code = code.replace(queue, '''
for item in ITEMS.values():
    if item['Type'] in ('Movie', 'Series'): item['ProviderIds'].setdefault('Tmdb', item['Id'].removeprefix('hd'))
''' + queue)

# Films with a file of their own, and what the server says of it.
ITEMS_WITH_MARKS = '102'
OWN = {'104': ('stereo', 'aac', 2, None), '105': ('surround', 'ac3', 6, None), '108': ('lossless', 'truehd', 6, None), '109': ('hdr', 'aac', 2, 'HDR10'),
       '107': ('tall', None, 0, None), '112': ('wide', None, 0, None)}
SUBTITLES = [('eng', 'English', 'srt'), ('ger', 'German', 'ass'), ('spa', 'Spanish', 'PGSSUB'), ('fre', 'French', 'srt')]
films = "return self.file(VIDEO, 'video/x-matroska')"
assert code.count(films) == 1
code = code.replace(films, "return self.file(own(p.split('/')[2]), 'video/x-matroska')")
code = code.replace(queue, """
for i, (_, codec, channels, hdr) in OWN.items():
    for s in [ITEMS[i], *ITEMS[i]['MediaSources']]:
        if not codec:
            s.pop('DefaultAudioStreamIndex', None); s['MediaStreams'] = [s['MediaStreams'][0]] + [{'Index': n, 'Type': 'Subtitle', 'Codec': kind, 'Language': short, 'DisplayLanguage': name, 'DisplayTitle': f'{name} ({kind.upper()})',
                'IsTextSubtitleStream': kind != 'PGSSUB', 'SupportsExternalStream': kind != 'PGSSUB', 'IsExternal': False, 'IsDefault': False, 'IsForced': False} for n, (short, name, kind) in enumerate(SUBTITLES, 1)]
            continue
        picture, sound = s['MediaStreams'][:2]; s['MediaStreams'] = [picture, sound]
        sound.update(Codec=codec, Channels=channels, ChannelLayout='5.1' if channels == 6 else 'stereo', DisplayTitle=f'English {codec.upper()} {"5.1" if channels == 6 else "stereo"} (Default)')
        if hdr: picture.update(Codec='hevc', VideoRange='HDR', VideoRangeType=hdr, BitDepth=10, Profile='Main 10', DisplayTitle='1080p HEVC HDR10', ColorTransfer='smpte2084', ColorPrimaries='bt2020', ColorSpace='bt2020nc')
""" + queue)


# An intro and credits, for the marks under the timeline.
code = code.replace(queue, f"""
ITEMS['{ITEMS_WITH_MARKS}']['Chapters'] = [{{'Name': n, 'StartPositionTicks': int(m * MIN), 'MarkerType': k}} for n, m, k in
    (('Start', 0, 'Chapter'), ('Intro', 20, 'IntroStart'), ('Middle', 35, 'IntroEnd'), ('Turn', 60, 'Chapter'), ('Credits', 85, 'CreditsStart'))]
""" + queue)


def own(item):
    path = pathlib.Path(sys.argv[1], f'{OWN[item][0]}.mkv') if item in OWN else None
    return str(path) if path and path.exists() else sys.argv[2]


# A server that takes its time, while the walk asks for one.
answer = "try: self.route(method)"
assert code.count(answer) == 1
code = code.replace(answer, "try: hold(); self.route(method)")


def hold():
    if pathlib.Path('slow').exists(): time.sleep(1.5)


# Next Up that fails or comes late, while the walk asks for it.
answers = "        if p == '/Shows/NextUp':\n"
assert code.count(answers) == 1
code = code.replace(answers, answers + "            if next_up(): return self.out({}, 500)\n")


def next_up():
    how = pathlib.Path('nextup').read_text() if pathlib.Path('nextup').exists() else ''
    print(f'   {stamp()} server: Next Up asked, {how or "answers"}', flush=True)
    if how == 'late': time.sleep(12)
    return how == 'fails'


# The trailer's stream, and a stand-in for YouTube that hands it out.
stream = "        if p == '/System/Ping'"
assert code.count(stream) == 1
code = code.replace(stream, """        if p.startswith('/hls_variant/'):
            print(f'   {stamp()} server: trailer {p}', flush=True)
            return self.file(ART + p, 'video/mp2t' if p.endswith('.ts') else 'application/vnd.apple.mpegurl')
""" + stream)


class Outside(http.server.BaseHTTPRequestHandler):
    """YouTube, the app's helper with the server's own art in place of TMDB's, and
    GitHub with the versions that github.json gives its releases."""
    def log_message(self, *a): pass

    def do_GET(self):
        if self.path.startswith(('/art/', '/season/', '/ratings/', '/segments/')):
            print(f'   {stamp()} server: helper asked for {self.path}', flush=True)
            title = f"http://127.0.0.1:8096/Items/{self.path.rsplit('/', 1)[1]}/Images"
            told = json.dumps({'backdrop': f'{title}/Backdrop', 'logo': f'{title}/Logo', 'tmdbScore': 7.5}).encode() if self.path.startswith('/art/') else b'{}'
            self.send_response(200); self.send_header('Content-Type', 'application/json'); self.send_header('Content-Length', str(len(told))); self.end_headers()
            return self.wfile.write(told)
        print(f'   {stamp()} server: GitHub asked for {self.path}', flush=True)
        tag, installer = self.path.split('/')[-2 if self.path.endswith('.exe') else -1], pathlib.Path('EmbX-Windows-Setup.exe')
        version = json.loads(pathlib.Path('github.json').read_text()).get(tag)
        if not version: self.send_response(404); self.send_header('Content-Length', '0'); return self.end_headers()
        whole = installer.read_bytes() if self.path.endswith('.exe') else json.dumps({
            'name': f"EmbX {'Windows test' if tag == 'windows-test' else 'for Windows'} {version}", 'html_url': '',
            'assets': [{'name': installer.name, 'digest': 'sha256:' + hashlib.sha256(installer.read_bytes()).hexdigest(),
                        'browser_download_url': f'https://github.com/Dj3mbe/EmbX/releases/download/{tag}/{installer.name}'}]}).encode()
        self.send_response(200); self.send_header('Content-Length', str(len(whole))); self.end_headers(); self.wfile.write(whole)

    def do_POST(self):
        self.rfile.read(int(self.headers.get('Content-Length') or 0))
        told = json.dumps({'playabilityStatus': {'status': 'OK'}, 'videoDetails': {'title': 'Trailer', 'lengthSeconds': '40', 'author': 'Sample'},
                           'streamingData': {'hlsManifestUrl': 'http://127.0.0.1:8096/hls_variant/master.m3u8'}}).encode()
        self.send_response(200); self.send_header('Content-Type', 'application/json'); self.send_header('Content-Length', str(len(told))); self.end_headers(); self.wfile.write(told)


if pathlib.Path('youtube.pem').exists():
    outside = http.server.ThreadingHTTPServer(('127.0.0.1', 443), Outside)
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); context.load_cert_chain('youtube.pem')
    outside.socket = context.wrap_socket(outside.socket, server_side=True)
    threading.Thread(target=outside.serve_forever, daemon=True).start()

exec(compile(code, str(source), 'exec'))
