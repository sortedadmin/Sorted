"""Opens the app on the emulator, takes a screenshot and reports crashes."""
import pathlib, re, subprocess, time

PKG = 'com.sortedindia.admin'
out = pathlib.Path('shots'); out.mkdir(exist_ok=True)

def adb(*a):
    return subprocess.run(['adb', *a], capture_output=True).stdout

adb('install', '-r', 'build/app/outputs/flutter-apk/app-release.apk')
adb('logcat', '-c')
adb('shell', 'am', 'start', '-W', '-n', f'{PKG}/.MainActivity')
time.sleep(40)
(out / '1-login.png').write_bytes(adb('exec-out', 'screencap', '-p'))
log = adb('logcat', '-d').decode(errors='ignore').splitlines()
bad = [l[19:260] for l in log if re.search(r'FATAL|E/flutter|E flutter|push:', l)]
if bad:
    print('::notice title=log::' + '%0A'.join(bad[:40]).replace('\r', ''))
alive = adb('shell', 'pidof', PKG).strip()
print('::notice title=alive::app is running' if alive else '::error::app is NOT running after launch')
raise SystemExit(0 if alive else 1)
