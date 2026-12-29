"""Opens the app on the emulator, takes screenshots and reports crashes."""
import pathlib, re, subprocess, time

PKG = 'com.sortedindia.app'
out = pathlib.Path('shots'); out.mkdir(exist_ok=True)

def adb(*a):
    return subprocess.run(['adb', *a], capture_output=True).stdout

def shot(name):
    (out / f'{name}.png').write_bytes(adb('exec-out', 'screencap', '-p'))

def screen():
    adb('shell', 'uiautomator', 'dump', '/sdcard/ui.xml')
    return adb('shell', 'cat', '/sdcard/ui.xml').decode(errors='ignore')

def tap(label):
    for node in re.findall(r'<node [^>]*>', screen()):
        if label in node:
            x1, y1, x2, y2 = map(int, re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', node).groups())
            adb('shell', 'input', 'tap', str((x1 + x2) // 2), str((y1 + y2) // 2))
            time.sleep(6)
            return True
    print(f'::warning::could not find "{label}" on screen')
    return False

adb('install', '-r', 'build/app/outputs/flutter-apk/app-release.apk')
adb('logcat', '-c')
adb('shell', 'am', 'start', '-W', '-n', f'{PKG}/.MainActivity')
time.sleep(60)  # a freshly booted test phone needs a while before Google services work
if 'responding' in screen():
    tap('Wait')
adb('shell', 'am', 'force-stop', PKG)
adb('shell', 'am', 'start', '-W', '-n', f'{PKG}/.MainActivity')
time.sleep(30)
if 'responding' in screen():
    tap('Wait')
shot('1-login')
if tap('Continue as Guest'):
    time.sleep(8)
    shot('2-home')
    if tap('Nana Biriyani'):
        if tap('"Share"'):
            time.sleep(8)
            shot('5-share')
            adb('shell', 'input', 'keyevent', 'BACK'); time.sleep(3)
        adb('shell', 'input', 'keyevent', 'BACK'); time.sleep(3)
    if tap('PRODUCTS'):
        shot('3-categories')
        if tap('Grocery'):
            shot('4-shops')

log = adb('logcat', '-d').decode(errors='ignore').splitlines()
bad = [l[19:260] for l in log if re.search(r'FATAL|E/flutter|E flutter|load failed|push:', l)]
if bad:
    print('::notice title=log::' + '%0A'.join(bad[:40]).replace('\r', ''))
alive = adb('shell', 'pidof', PKG).strip()
print('::notice title=alive::app is running' if alive else '::error::app is NOT running after launch')
raise SystemExit(0 if alive else 1)
