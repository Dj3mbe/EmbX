# Opens Theme Colors over and over, in gold and in the rainbow
def threads(name):
    pid = sh(f'pidof {PKG}').strip()
    open(f'{OUT}/{name}.txt', 'w').write(sh(f'top -H -b -n 1 -p {pid} | head -25') + sh(f'debuggerd -b {pid}') if pid else 'not running')
    open(f'{OUT}/{name}.log', 'w').write(sh("logcat -d -v time flutter:V AndroidRuntime:E DEBUG:F libc:F '*:W'"))
RAINBOW = {'embx_accent_color': 'rainbow', 'embx_selected_color': 'graphite'}
results = []
for n, (name, look) in enumerate([('rainbow', RAINBOW)] * 10, 1):
    BAD = 0; sh('logcat -c'); start('tv', '1920x1080', 320, prefs=look); BAD = 0
    if n == 1: shot('tv-rainbow-home'); do('push', route='/item/201'); time.sleep(3); do('settle', seconds=8); shot('tv-rainbow-show'); do('go', route='/home'); time.sleep(2)
    do('push', route='/settings'); time.sleep(1); do('settle', seconds=8); BAD = 0
    opened = tap('Appearance', 'text') and tap('Theme Colors', 'text'); BAD = 0
    time.sleep(3); began = time.time(); d = do('dump'); BAD = 0
    ok = not d.get('error') and any('Loading spinner' in i['label'] for i in d.get('items', []))
    results.append(f'{n} {name} {"ok" if ok else "FAILED"}')
    print('THEME', results[-1], f'opened {opened} {time.time() - began:.0f}s', d.get('error'), flush=True)
    if d.get('error') == 'timeout':
        for c in ('adb devices', 'pgrep -af qemu-system', 'free -m', 'sudo dmesg | tail -25', 'ls -la /tmp/android-*/* | tail', 'tail -5 out/emulator.log'):
            print('##', c, subprocess.run(c, shell=True, capture_output=True, text=True).stdout[:3000], flush=True)
        sys.exit('the app stopped answering')
    if not ok: threads(f'{n}-{name}-a'); time.sleep(8); threads(f'{n}-{name}-b')
    open(f'{OUT}/{n}-{name}.png', 'wb').write(adb('exec-out', 'screencap', '-p'))
print('THEMES', results, flush=True)
