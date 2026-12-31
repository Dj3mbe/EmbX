"""Opens TV Home over and over and counts the starts that hang. Run by shoot.py; needs a rooted emulator.
A hung app's threads are written down twice, so what it waits on can be told from what is only slow."""
TIMES = int(os.environ.get('TIMES') or 40)
# Every other machine leaves the title artwork out, to tell the two apart
ARTWORK = int(os.environ.get('SHARD') or 1) % 2 == 1
hung = []

def threads(name):
    pid = sh(f'pidof {PKG}').strip()
    text = sh(f'top -H -b -n 1 -p {pid} | head -25') + sh(f'debuggerd -b {pid}') if pid else 'not running'
    open(f'{OUT}/{name}.txt', 'w').write(text)

for n in range(1, TIMES + 1):
    BAD = 0; clock()
    sh(f'am force-stop {PKG}'); sh(f'pm clear {PKG}'); sh(f'pm grant {PKG} android.permission.POST_NOTIFICATIONS')
    if n == 1: sh('wm size 1920x1080'); sh('wm density 320'); sh('settings put global hide_error_dialogs 1')
    post('/shots/config', {'signIn': True, 'prefs': {
        'pref_crash_reports_enabled': False, 'embx_setup_done': True, 'pref_setup_done': True,
        'pref_interface_layout': 'tv', 'embx_home_title_art': ARTWORK}})
    time.sleep(3); sh('logcat -c'); began = time.time()
    sh(f'monkey -p {PKG} -c android.intent.category.LAUNCHER 1'); time.sleep(8)
    ok = not do('settle', seconds=12, timeout=45).get('error')
    if ok:
        # Home itself, not only an app that answers
        time.sleep(1); d = do('dump', timeout=30)
        ok = any(i['label'] == 'Continue Watching' for i in d.get('items', []))
    if not ok:
        hung.append(n); threads(f'hung-{n}-a'); time.sleep(10); threads(f'hung-{n}-b')
        open(f'{OUT}/hung-{n}.log', 'w').write(sh("logcat -d -v time flutter:V AndroidRuntime:E DEBUG:F libc:F '*:W'"))
        open(f'{OUT}/hung-{n}.png', 'wb').write(adb('exec-out', 'screencap', '-p'))
    elif n == 1: shot('starts-home')
    print(f'start {n}: {"ok" if ok else "HUNG"} {time.time() - began:.0f}s', flush=True)
print(f'STARTS {TIMES} hung {len(hung)} {hung} artwork {ARTWORK}', flush=True)
