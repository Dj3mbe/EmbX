"""A made-up Emby server for the picture rig, plus the queue its driver reads."""
import json, os, re, sys, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, unquote, urlparse
sys.path.insert(0, os.path.dirname(__file__))
from titles import MOVIES, SHOWS, EPISODES, PEOPLE, COLLECTIONS, PLAYLISTS, LONG, LONG_TEXT

ART, VIDEO, PORT = sys.argv[1], sys.argv[2], 8096
SID, UID, MIN = 'shotsserver', 'shotsuser', 600_000_000
LANGS = [('eng', 'English'), ('fre', 'French'), ('spa', 'Spanish'), ('ger', 'German'), ('ita', 'Italian'), ('por', 'Portuguese'),
         ('dut', 'Dutch'), ('swe', 'Swedish'), ('nor', 'Norwegian'), ('dan', 'Danish'), ('fin', 'Finnish'), ('pol', 'Polish'),
         ('cze', 'Czech'), ('hun', 'Hungarian'), ('gre', 'Greek'), ('tur', 'Turkish'), ('ara', 'Arabic'), ('heb', 'Hebrew'),
         ('hin', 'Hindi'), ('jpn', 'Japanese'), ('kor', 'Korean'), ('chi', 'Chinese')]

def streams():
    out = [{'Index': 0, 'Type': 'Video', 'Codec': 'h264', 'Width': 1920, 'Height': 1080, 'RealFrameRate': 23.976, 'AverageFrameRate': 23.976,
            'BitRate': 8_000_000, 'VideoRange': 'SDR', 'DisplayTitle': '1080p H264', 'IsDefault': True, 'AspectRatio': '16:9', 'BitDepth': 8, 'Profile': 'High', 'Level': 41}]
    for n, (c, l) in enumerate(LANGS[:8]):
        out.append({'Index': len(out), 'Type': 'Audio', 'Codec': 'aac', 'Language': c, 'DisplayLanguage': l, 'Channels': 2, 'ChannelLayout': 'stereo',
                    'DisplayTitle': f'{l} AAC stereo' + (' (Default)' if n == 0 else ''), 'IsDefault': n == 0, 'SampleRate': 48000, 'BitRate': 128000})
    for n, (c, l) in enumerate(LANGS):
        out.append({'Index': len(out), 'Type': 'Subtitle', 'Codec': 'srt', 'Language': c, 'DisplayLanguage': l, 'DisplayTitle': f'{l} (SRT)',
                    'IsTextSubtitleStream': True, 'SupportsExternalStream': True, 'IsExternal': False, 'IsDefault': False, 'IsForced': False})
    return out

def source(i, mins):
    return {'Id': f'ms{i}', 'Name': '1080p', 'Path': f'/media/{i}.mkv', 'Container': 'mkv', 'Protocol': 'File', 'Type': 'Default', 'Size': 6_400_000_000,
            'Bitrate': 8_200_000, 'RunTimeTicks': mins * MIN, 'SupportsDirectPlay': True, 'SupportsDirectStream': True, 'SupportsTranscoding': True,
            'IsRemote': False, 'MediaStreams': streams(), 'DefaultAudioStreamIndex': 1, 'Formats': [], 'RequiredHttpHeaders': {}}

ITEMS = {}
def add(d):
    d.setdefault('ServerId', SID); d.setdefault('ProviderIds', {}); d.setdefault('SortName', re.sub(r'^(The|A) ', '', d['Name']).lower())
    d.setdefault('UserData', {'PlaybackPositionTicks': 0, 'PlayCount': 0, 'IsFavorite': False, 'Played': False}); ITEMS[d['Id']] = d
def img(i, logo=True):
    d = {'ImageTags': {'Primary': f'p{i}'}, 'BackdropImageTags': [f'b{i}'], 'PrimaryImageAspectRatio': .6667}
    if logo: d['ImageTags']['Logo'] = f'l{i}'
    return d
CAST = [{'Name': n, 'Id': str(p), 'Role': r, 'Type': t, 'PrimaryImageTag': f'p{p}'} for (p, n, t), r in
        zip(PEOPLE, ['Wren', 'Captain Aldous', 'Dr. Sable', 'The Pilot', 'Iris', 'Old Tom', ''])]
common = lambda y, r, g, o, s: {'ProductionYear': y, 'OfficialRating': r, 'Genres': g, 'GenreItems': [{'Name': x, 'Id': 'g' + x} for x in g], 'Overview': o,
        'CommunityRating': s, 'CriticRating': int(s * 11), 'Studios': [{'Name': 'Lantern House', 'Id': 'st1'}], 'People': CAST, 'Taglines': []}
for n, (i, name, y, k, p, f, r, m, g, o) in enumerate(MOVIES):
    add({'Id': str(i), 'Name': name, 'Type': 'Movie', 'MediaType': 'Video', 'IsFolder': False, 'ParentId': '4', 'RunTimeTicks': m * MIN, 'Width': 1920, 'Height': 1080,
         'PremiereDate': f'{y}-{n % 12 + 1:02d}-14T00:00:00.0000000Z', 'DateCreated': f'2025-12-{24 - n:02d}T10:00:00.0000000Z', 'Container': 'mkv',
         'MediaSources': [source(i, m)], 'MediaStreams': streams(), 'Chapters': [{'Name': f'Chapter {c + 1}', 'StartPositionTicks': c * 12 * MIN, **({'ImageTag': 'c'} if i == 106 else {})} for c in range(8)],
         'RemoteTrailers': [], 'LocalTrailerCount': 0, **common(y, r, g, o, 7.1 + (n * 7 % 17) / 10), **img(i)})
for n, (i, name, y, k, p, f, r, m, g, o) in enumerate(SHOWS):
    add({'Id': str(i), 'Name': name, 'Type': 'Series', 'IsFolder': True, 'ParentId': '7756', 'RunTimeTicks': m * MIN, 'Status': 'Continuing', 'ChildCount': 2, 'RecursiveItemCount': 16,
         'PremiereDate': f'{y}-03-02T00:00:00.0000000Z', 'DateCreated': f'2025-12-{23 - n:02d}T10:00:00.0000000Z', 'RemoteTrailers': [], **common(y, r, g, o, 7.8 + (n * 5 % 13) / 10), **img(i)})
    ITEMS[str(i)]['UserData'] = {'PlaybackPositionTicks': 0, 'PlayCount': 0, 'IsFavorite': n == 0, 'Played': False, 'UnplayedItemCount': 13}
    # The plain one has a single episode, so nothing lies under its picture
    for s in (1,) if k == 'plain' else (1, 2):
        sid = f'{i}s{s}'
        add({'Id': sid, 'Name': f'Season {s}', 'Type': 'Season', 'IsFolder': True, 'SeriesId': str(i), 'SeriesName': name, 'ParentId': str(i), 'IndexNumber': s, 'ChildCount': 8,
             'ProductionYear': y + s - 1, 'SeriesPrimaryImageTag': f'p{i}', 'ParentBackdropItemId': str(i), 'ParentBackdropImageTags': [f'b{i}'], **img(i, False), 'BackdropImageTags': []})
        for e, t in enumerate(EPISODES[:1] if k == 'plain' else EPISODES, 1):
            add({'Id': f'{i}s{s}e{e}', 'Name': t, 'Type': 'Episode', 'MediaType': 'Video', 'IsFolder': False, 'SeriesId': str(i), 'SeriesName': name, 'SeasonId': sid, 'SeasonName': f'Season {s}',
                 'ParentId': sid, 'IndexNumber': e, 'ParentIndexNumber': s, 'RunTimeTicks': (m - e % 4) * MIN, 'PremiereDate': f'{y + s - 1}-0{e}-09T00:00:00.0000000Z', 'ProductionYear': y + s - 1,
                 'Overview': f'{t}: a storm warning comes in an hour late, and the crew has to choose which call to answer first.', 'OfficialRating': r, 'CommunityRating': 8.0 + e / 10,
                 'DateCreated': f'2025-12-{10 + e:02d}T10:00:00.0000000Z', 'ImageTags': {'Primary': f'e{e}'}, 'PrimaryImageAspectRatio': 1.7778, 'BackdropImageTags': [], 'SeriesPrimaryImageTag': f'p{i}',
                 'ParentBackdropItemId': str(i), 'ParentBackdropImageTags': [f'b{i}'], 'ParentLogoItemId': str(i), 'ParentLogoImageTag': f'l{i}', 'ParentThumbItemId': None, 'Container': 'mkv',
                 'MediaSources': [source(f'{i}s{s}e{e}', m)], 'MediaStreams': streams(), 'People': CAST, 'Genres': g, 'Chapters': []})
for i, name, t in PEOPLE:
    add({'Id': str(i), 'Name': name, 'Type': 'Person', 'IsFolder': False, 'PremiereDate': f'19{60 + i % 30}-04-18T00:00:00.0000000Z', 'ProductionLocations': ['Halifax, Canada'],
         'Overview': f'{name} started on stage in a converted fish market and has since played pilots, thieves and one very convincing lighthouse. They live by the sea with two dogs and a boat that rarely starts.',
         'ImageTags': {'Primary': f'p{i}'}, 'BackdropImageTags': [], 'PrimaryImageAspectRatio': .6667})
MEMBERS = {}
for i, name, ids in COLLECTIONS:
    MEMBERS[str(i)] = [str(x) for x in ids]
    add({'Id': str(i), 'Name': name, 'Type': 'BoxSet', 'IsFolder': True, 'ChildCount': len(ids), 'Overview': 'Films gathered by hand.', 'ParentId': '5000', 'Genres': [], **img(i, False)})
for i, name, ids in PLAYLISTS:
    MEMBERS[str(i)] = [str(x) for x in ids]
    add({'Id': str(i), 'Name': name, 'Type': 'Playlist', 'MediaType': 'Video', 'IsFolder': True, 'ChildCount': len(ids), 'Overview': 'Films for a wet afternoon.', 'RunTimeTicks': sum(ITEMS[str(x)]['RunTimeTicks'] for x in ids), **img(i, False)})
for i, item in ITEMS.items():
    if i in LONG or item.get('SeriesId') in LONG and item['Type'] == 'Episode': item['Overview'] = LONG_TEXT
VIEWS = [('4', 'Movies', 'movies'), ('7756', 'TV Shows', 'tvshows'), ('5000', 'Collections', 'boxsets')]
for i, n, c in VIEWS:
    add({'Id': i, 'Name': n, 'Type': 'CollectionFolder', 'CollectionType': c, 'IsFolder': True, 'ImageTags': {'Primary': f'v{i}'}, 'BackdropImageTags': [], 'PrimaryImageAspectRatio': 1.7778, 'ChildCount': 12})
# A library as big as a real one, reached by its address alone so that no other page changes.
add({'Id': '6', 'Name': 'Every Movie There Is', 'Type': 'CollectionFolder', 'CollectionType': 'movies', 'IsFolder': True, 'ImageTags': {}, 'BackdropImageTags': [], 'PrimaryImageAspectRatio': 1.7778})
# The one library that filters by language, over the same films as Movies.
add({'Id': '7', 'Name': 'Movies (Non-English)', 'Type': 'CollectionFolder', 'CollectionType': 'movies', 'IsFolder': True, 'ImageTags': {}, 'BackdropImageTags': [], 'PrimaryImageAspectRatio': 1.7778})
add({'Id': '8', 'Name': 'TV Shows (Non-English)', 'Type': 'CollectionFolder', 'CollectionType': 'tvshows', 'IsFolder': True, 'ImageTags': {}, 'BackdropImageTags': [], 'PrimaryImageAspectRatio': 1.7778})
LANGUAGES = ['fre', 'jpn', 'kor', 'spa']
BIG = {}
for n in range(3000):
    art = MOVIES[n * 7 % 12]; first = chr(65 + n * 26 // 3000)
    name = f"{first}{['shen', 'rrow', 'lder', 'mber'][n % 4]} {['Harbour', 'Road', 'Lantern', 'Winter', 'Signal', 'Orchard', 'and the Long Way Home'][n % 7]} {n // 28 + 1}"
    BIG[str(10000 + n)] = {**ITEMS[str(art[0])], 'Id': str(10000 + n), 'Name': name, 'SortName': name.lower(), 'ParentId': '6', 'ProductionYear': 1960 + n % 66, 'PremiereDate': f'{1960 + n % 66}-0{n % 9 + 1}-14T00:00:00.0000000Z',
                           'UserData': {'PlaybackPositionTicks': 0, 'PlayCount': 0, 'IsFavorite': False, 'Played': n % 5 == 0}}
def prog(i, frac, day):
    ITEMS[i]['UserData'] = {'PlaybackPositionTicks': int(ITEMS[i]['RunTimeTicks'] * frac), 'PlayedPercentage': frac * 100, 'PlayCount': 1, 'IsFavorite': False, 'Played': False, 'LastPlayedDate': f'2025-12-{day}T20:00:00.0000000Z'}
prog('201s1e4', .42, 24); prog('106', .61, 23); prog('204s2e2', .18, 22); prog('101', .3, 21)
for i in ('201s1e1', '201s1e2', '201s1e3', '103', '110'): ITEMS[i]['UserData'] = {'PlaybackPositionTicks': 0, 'PlayCount': 1, 'IsFavorite': i == '103', 'Played': True, 'LastPlayedDate': '2025-12-20T20:00:00.0000000Z'}
RESUME, NEXTUP = ['201s1e4', '106', '204s2e2', '101'], ['205s1e3', '203s2e1', '202s1e5', '206s1e1']
POLICY = {'IsAdministrator': False, 'IsDisabled': False, 'EnableAllFolders': True, 'EnableMediaPlayback': True, 'EnableAudioPlaybackTranscoding': True, 'EnableVideoPlaybackTranscoding': True,
          'EnablePlaybackRemuxing': True, 'EnableContentDownloading': False, 'EnableLiveTvAccess': False, 'EnableRemoteAccess': True, 'EnableSubtitleManagement': False}
USER = {'Id': UID, 'Name': 'Sam', 'ServerId': SID, 'HasPassword': True, 'HasConfiguredPassword': True, 'Policy': POLICY,
        'Configuration': {'PlayDefaultAudioTrack': True, 'SubtitleMode': 'Smart', 'OrderedViews': [], 'LatestItemsExcludes': [], 'MyMediaExcludes': [], 'EnableNextEpisodeAutoPlay': True}}
INFO = {'Id': SID, 'ServerName': 'Sample Server', 'Version': '4.9.1.90', 'ProductName': 'Emby Server', 'StartupWizardCompleted': True, 'LocalAddress': '', 'WanAddress': ''}

def page(l, start=0, limit=None): return {'Items': l[start:start + limit] if limit is not None else l[start:], 'TotalRecordCount': len(l), 'StartIndex': start}

def query(q):
    g = lambda k: q.get(k.lower(), [''])[0]
    if g('ids'): return [ITEMS[i] for i in g('ids').split(',') if i in ITEMS]
    parent, types = {'7': '4', '8': '7756'}.get(g('parentid'), g('parentid')), [t for t in g('includeitemtypes').split(',') if t]
    l = list((BIG if parent == '6' else ITEMS).values())
    if parent in MEMBERS: l = [ITEMS[i] for i in MEMBERS[parent]]
    elif parent:
        up = lambda x: x.get('ParentId')
        def under(x):
            p = up(x)
            while p:
                if p == parent: return True
                p = up(ITEMS.get(p, {}))
        l = [x for x in l if (under(x) if g('recursive') == 'true' else up(x) == parent)]
    if types: l = [x for x in l if x['Type'] in types]
    elif not parent: l = [x for x in l if x['Type'] in ('Movie', 'Series', 'Episode', 'BoxSet')]
    if g('listitemids'): l = [x for x in l if g('listitemids') in MEMBERS.get(x['Id'], [])]
    if g('personids'): l = [x for x in l if any(p['Id'] in g('personids').split(',') for p in x.get('People', []))]
    if g('years'): l = [x for x in l if str(x.get('ProductionYear')) in g('years').split(',')]
    if g('audiolanguages'): l = [x for x in l if x['Id'][:3].isdigit() and LANGUAGES[int(x['Id'][:3]) % 4] in g('audiolanguages').split(',')]
    if g('searchterm'): l = [x for x in l if g('searchterm').lower() in x['Name'].lower()]
    if g('genres'): l = [x for x in l if set(g('genres').split('|')) & set(x.get('Genres', []))]
    if g('genreids'): l = [x for x in l if set(g('genreids').split(',')) & {'g' + y for y in x.get('Genres', [])}]
    if g('namestartswith'): l = [x for x in l if x['SortName'].startswith(g('namestartswith').lower())]
    if g('namelessthan'): l = [x for x in l if x['SortName'] < g('namelessthan').lower()]
    if g('isfavorite') == 'true' or 'IsFavorite' in g('filters'): l = [x for x in l if x['UserData'].get('IsFavorite')]
    if 'IsPlayed' in g('filters'): l = [x for x in l if x['UserData'].get('Played')]
    if 'IsResumable' in g('filters'): l = [x for x in l if x['UserData'].get('PlaybackPositionTicks')]
    if g('anyprovideridequals'): l = []
    by = (g('sortby') or 'SortName').split(',')[0]
    key = {'DateCreated': lambda x: x.get('DateCreated', ''), 'PremiereDate': lambda x: x.get('PremiereDate', ''), 'ProductionYear': lambda x: x.get('ProductionYear', 0),
           'CommunityRating': lambda x: x.get('CommunityRating', 0), 'DatePlayed': lambda x: x['UserData'].get('LastPlayedDate', '')}.get(by, lambda x: x['SortName'])
    if parent not in MEMBERS and types != ['Episode']: l = sorted(l, key=key, reverse=g('sortorder').startswith('Desc'))
    return l

QUEUE, DONE, CONFIG, LOCK = [], {}, {}, threading.Condition()

class H(BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'
    def log_message(self, *a): pass
    def body(self): return self.rfile.read(int(self.headers.get('Content-Length') or 0))
    def out(self, d, code=200, ctype='application/json'):
        b = d if isinstance(d, bytes) else json.dumps(d).encode()
        self.send_response(code); self.send_header('Content-Type', ctype); self.send_header('Content-Length', str(len(b))); self.end_headers()
        if self.command != 'HEAD': self.wfile.write(b)
    def file(self, path, ctype):
        size = os.path.getsize(path); a, b, code = 0, size - 1, 200
        m = re.match(r'bytes=(\d+)-(\d*)', self.headers.get('Range') or '')
        if m: a, code = int(m[1]), 206; b = int(m[2]) if m[2] else b
        self.send_response(code); self.send_header('Content-Type', ctype); self.send_header('Accept-Ranges', 'bytes'); self.send_header('Content-Length', str(b - a + 1))
        if code == 206: self.send_header('Content-Range', f'bytes {a}-{b}/{size}')
        self.end_headers()
        if self.command == 'HEAD': return
        with open(path, 'rb') as f:
            f.seek(a); left = b - a + 1
            while left > 0:
                c = f.read(min(1 << 16, left))
                if not c: break
                self.wfile.write(c); left -= len(c)
    def do_HEAD(self): self.do_GET()
    def do_POST(self): self.handle_all('POST')
    def do_DELETE(self): self.body(); self.out({})
    def do_GET(self): self.handle_all('GET')
    def handle_all(self, method):
        try: self.route(method)
        except (BrokenPipeError, ConnectionResetError): pass
        except Exception as e:
            print('ERROR', self.path, repr(e), flush=True)
            try: self.out({'error': repr(e)}, 500)
            except OSError: pass
    def route(self, method):
        u = urlparse(self.path); p = unquote(u.path); q = {k.lower(): v for k, v in parse_qs(u.query).items()}
        if p.startswith('/emby/'): p = p[5:]
        body = self.body() if method == 'POST' else b''
        # The driver's side.
        if p == '/shots/config':
            if method == 'POST': CONFIG.clear(); CONFIG.update(json.loads(body))
            return self.out(CONFIG)
        if p == '/shots/run':
            cmd = json.loads(body); cmd['n'] = time.time_ns()
            with LOCK:
                QUEUE.append(cmd); LOCK.notify_all(); LOCK.wait_for(lambda: cmd['n'] in DONE, timeout=float(cmd.get('timeout', 40)))
            return self.out(DONE.get(cmd['n'], {'error': 'timeout'}))
        if p == '/shots/next':
            with LOCK: LOCK.wait_for(lambda: QUEUE, timeout=5); return self.out(QUEUE.pop(0) if QUEUE else {})
        if p == '/shots/done':
            d = json.loads(body)
            with LOCK: DONE[d['n']] = d; LOCK.notify_all()
            return self.out({})
        m = re.match(r'/Items/([^/]+)/Images/(\w+)', p)
        if m:
            i, t = m[1], m[2]; i = str(101 + (int(i) - 10000) * 7 % 12) if i in BIG else i; ep = re.match(r'(\d+)s\d+e(\d+)$', i); base = re.match(r'\d+', i)
            n = f'{ep[1]}-e{ep[2]}.jpg' if ep and t in ('Primary', 'Thumb') else f"{base[0] if base else i}-{ {'Primary': 'poster.jpg', 'Backdrop': 'backdrop.jpg', 'Logo': 'logo.png', 'Thumb': 'backdrop.jpg', 'Chapter': 'backdrop.jpg'}.get(t, 'none') }"
            f = os.path.join(ART, n)
            return self.file(f, 'image/png' if n.endswith('png') else 'image/jpeg') if os.path.exists(f) else self.out({}, 404)
        if re.match(r'/Videos/[^/]+/.*(stream|\.mkv|\.mp4|\.m3u8)', p, re.I) and '/Subtitles/' not in p: return self.file(VIDEO, 'video/x-matroska')
        if '/Subtitles/' in p: return self.out(b'1\n00:00:01,000 --> 00:59:00,000\nHold the light. They can still see us.\n', ctype='text/plain')
        if p == '/System/Info/Public' or p == '/System/Info': return self.out(INFO)
        if p == '/System/Ping': return self.out(b'Emby Server', ctype='text/plain')
        if p == '/Users/AuthenticateByName': return self.out({'User': USER, 'AccessToken': 'shots', 'ServerId': SID, 'SessionInfo': {}})
        if p == '/Users/Public': return self.out([USER])
        if p == f'/Users/{UID}': return self.out(USER)
        if p == f'/Users/{UID}/Views': return self.out(page([ITEMS[v[0]] for v in VIEWS]))
        start, limit = int(q.get('startindex', ['0'])[0]), (int(q['limit'][0]) if 'limit' in q else None)
        if p == f'/Users/{UID}/Items/Resume': return self.out(page([ITEMS[i] for i in RESUME], start, limit))
        if p == f'/Users/{UID}/Items/Latest':
            l = query({**q, 'recursive': ['true'], 'sortby': ['DateCreated'], 'sortorder': ['Descending'], 'includeitemtypes': [q.get('includeitemtypes', ['Movie,Series'])[0].replace('Episode', 'Series')]})
            return self.out(l[:limit])
        if p == '/Shows/NextUp':
            s = q.get('seriesid', [''])[0]
            return self.out(page([ITEMS[f'{s}s1e4']] if s and f'{s}s1e4' in ITEMS else [ITEMS[i] for i in NEXTUP], start, limit))
        if p == '/Shows/Upcoming': return self.out(page([ITEMS[f'{s[0]}s2e{n + 3}'] for n, s in enumerate(SHOWS)]))
        m = re.match(r'/Shows/([^/]+)/(Seasons|Episodes)$', p)
        if m:
            t = 'Season' if m[2] == 'Seasons' else 'Episode'; l = [x for x in ITEMS.values() if x['Type'] == t and x['SeriesId'] == m[1]]
            if t == 'Episode' and q.get('seasonid', [''])[0]: l = [x for x in l if x['SeasonId'] == q['seasonid'][0]]
            if t == 'Episode' and q.get('season', [''])[0]: l = [x for x in l if str(x['ParentIndexNumber']) == q['season'][0]]
            return self.out(page(l, start, limit))
        if p in (f'/Users/{UID}/Items', '/Items'): return self.out(page(query(q), start, limit))
        m = re.match(rf'(?:/Users/{UID})?/Items/([^/]+)$', p)
        if m: return self.out(ITEMS[m[1]]) if m[1] in ITEMS else self.out({}, 404)
        m = re.match(r'/Playlists/([^/]+)/Items$', p)
        if m: return self.out(page([{**ITEMS[i], 'PlaylistItemId': str(n)} for n, i in enumerate(MEMBERS.get(m[1], []), 1)], start, limit))
        m = re.match(r'/Items/([^/]+)/PlaybackInfo$', p)
        if m:
            i = ITEMS[m[1]]; s = dict(i['MediaSources'][0]); s['DirectStreamUrl'] = f"/Videos/{m[1]}/stream.mkv?Static=true"
            return self.out({'MediaSources': [s], 'PlaySessionId': 'ps1'})
        m = re.match(r'/Items/([^/]+)/Similar$', p)
        if m: t = ITEMS.get(m[1], {}).get('Type', 'Movie'); return self.out(page([x for x in ITEMS.values() if x['Type'] == t and x['Id'] != m[1]], 0, limit or 12))
        if p == '/Genres': return self.out(page([{'Name': g, 'Id': 'g' + g, 'Type': 'Genre', 'ImageTags': {}, 'BackdropImageTags': []} for g in sorted({g for x in ITEMS.values() for g in x.get('Genres', [])})], start, limit))
        if p == '/StreamLanguages': return self.out(page([{'Name': c, 'Id': c} for c in LANGUAGES]))
        if p == '/Persons': t = q.get('searchterm', [''])[0].lower(); return self.out(page([x for x in ITEMS.values() if x['Type'] == 'Person' and t in x['Name'].lower()], start, limit))
        if p.startswith('/DisplayPreferences/'): return self.out({'Id': 'usersettings', 'CustomPrefs': {}, 'Client': 'emby'})
        if p == '/Sessions': return self.out([])
        if p.startswith('/Sessions/') or method == 'POST': return self.out({})
        if re.search(r'/(Intros|LocalTrailers|SpecialFeatures|AdditionalParts|Ancestors)$', p): return self.out([] if not p.endswith(('Intros', 'AdditionalParts')) else page([]))
        if p in ('/Studios', '/Artists', '/Playlists'): return self.out(page([]))
        print('404', method, self.path[:200], flush=True); self.out({}, 404)

print('serving', len(ITEMS), 'items', flush=True)
ThreadingHTTPServer(('0.0.0.0', PORT), H).serve_forever()
