"""Walks the app through its screens on the emulator and saves a picture of each."""
import json, os, subprocess, sys, time, urllib.request
OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
PKG = 'com.bingekings.embx'; HOST = 'http://localhost:8096'

def adb(*a, **k): return subprocess.run(['adb', *a], capture_output=True, timeout=60, **k).stdout
def sh(c): return adb('shell', c).decode(errors='replace')
def post(path, d):
    r = urllib.request.Request(HOST + path, json.dumps(d).encode(), {'Content-Type': 'application/json'})
    return json.load(urllib.request.urlopen(r, timeout=90))
ONLY = set(filter(None, os.environ.get('ONLY', '').split(',')))
def want(*groups): return not ONLY or bool(ONLY & set(groups))
BAD = 0
def do(what, **k):
    global BAD
    r = post('/shots/run', {'do': what, **k})
    if r.get('error'): print('   !', what, k, r['error'], flush=True)
    BAD = BAD + 1 if r.get('error') == 'timeout' else 0
    if BAD > 3: sys.exit('the app stopped answering')
    return r

def clock():
    """Puts the phone's clock back, so both sets show the same times."""
    sh('date 122020412026.05')

def start(layout='phone', size='1080x2340', density=450, prefs=None, sign_in=True):
    print('== start', layout, size, density, flush=True); clock()
    sh(f'am force-stop {PKG}'); sh(f'pm clear {PKG}'); sh(f'pm grant {PKG} android.permission.POST_NOTIFICATIONS')
    sh(f'wm size {size}'); sh(f'wm density {density}'); sh('settings put system accelerometer_rotation 0'); sh('settings put system user_rotation 0')
    sh('settings put secure immersive_mode_confirmations confirmed'); sh('settings put global hide_error_dialogs 1')
    p = {'pref_crash_reports_enabled': False, 'embx_setup_done': True, 'pref_setup_done': True, **(prefs or {})}
    if layout == 'tv': p['pref_interface_layout'] = 'tv'
    post('/shots/config', {'prefs': p, 'signIn': sign_in})
    sh('am broadcast -a com.android.systemui.demo -e command enter')
    sh('am broadcast -a com.android.systemui.demo -e command clock -e hhmm 2041')
    sh('am broadcast -a com.android.systemui.demo -e command battery -e level 100 -e plugged false')
    sh('am broadcast -a com.android.systemui.demo -e command network -e wifi show -e level 4 -e mobile hide')
    sh('am broadcast -a com.android.systemui.demo -e command notifications -e visible false')
    sh('settings put secure icon_blacklist ' + ('clock,wifi,battery,mobile,airplane,vpn' if layout == 'tv' else 'null'))
    # Clearing the app also closes its old window, a moment later, and takes a start that is too quick with it
    time.sleep(4)
    for _ in range(2):
        sh(f'monkey -p {PKG} -c android.intent.category.LAUNCHER 1')
        time.sleep(14)
        if not do('settle', seconds=15, timeout=60).get('error'): break
    time.sleep(3)

def shot(name):
    d = do('dump'); png = adb('exec-out', 'screencap', '-p'); open(f'{OUT}/{name}.png', 'wb').write(png)
    json.dump(d, open(f'{OUT}/{name}.json', 'w'), indent=0)
    print('shot', name, len(png), d.get('route'), [i['label'] for i in d.get('items', []) if i['kind'] == 'text'][:14], flush=True)
    return d

def find(label, kind=None, n=-1, exact=True):
    l = [i for i in do('dump').get('items', []) if (i['label'] == label if exact else label.lower() in i['label'].lower()) and (kind is None or i['kind'] == kind)]
    if not l: print('   ? not found', label, flush=True); return None
    r = l[n]['rect']; return (r[0] + r[2]) // 2, (r[1] + r[3]) // 2
def tap(label, kind=None, n=-1, exact=True, wait=6):
    c = find(label, kind, n, exact)
    if c: sh(f'input tap {c[0]} {c[1]}'); time.sleep(.6); do('settle', seconds=wait)
    return bool(c)
def tap_at(x, y, wait=3): sh(f'input tap {x} {y}'); time.sleep(.4); do('settle', seconds=wait)
def swipe(dy, x=540, y=1500, ms=500): sh(f'input swipe {x} {y} {x} {y - dy} {ms}'); time.sleep(1); do('settle', seconds=5)
def key(k, n=1):
    for _ in range(n): sh(f'input keyevent {k}'); time.sleep(.35)
    do('settle', seconds=4)
def page(route, name, how='push', scrolls=()):
    clock()
    do(how, route=route); time.sleep(1); do('settle', seconds=12); shot(name)
    for i, s in enumerate(scrolls): swipe(s); shot(f'{name}-s{i + 1}')
def turn(sideways):
    sh(f'cmd window user-rotation lock {int(sideways)}')
    time.sleep(8); do('settle', seconds=6)
def back(): do('back'); time.sleep(.5); do('settle', seconds=4)

sh('settings put global auto_time 0')
sh('settings put global sysui_demo_allowed 1'); sh('cmd overlay enable com.android.internal.systemui.navbar.gestural')
for s in ('window', 'transition'): sh(f'settings put global {s}_animation_scale 0')
for k in sh('ime list -s').split(): sh(f'ime disable {k}')  # comes and goes over the search page
exec(open(os.path.join(os.path.dirname(__file__), 'starts.py' if ONLY == {'starts'} else 'plan.py')).read())
