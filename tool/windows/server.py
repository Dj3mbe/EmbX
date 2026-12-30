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


exec(compile(code, str(source), 'exec'))
