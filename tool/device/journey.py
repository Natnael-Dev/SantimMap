"""Drives the real release app on an emulator, as a person would.

Upgrades from 1.1.0, sends invented bank messages, waits for the daily message
at 21:30 and restarts the phone. Usage: journey.py OLD_APK NEW_APK SHOTS_DIR
"""
import os, re, subprocess, sys, time
import xml.etree.ElementTree as ET

OLD, NEW, SHOTS = sys.argv[1:4]
APP = 'app.santimmap'
os.makedirs(SHOTS, exist_ok=True)


def adb(*a, check=True, timeout=120):
    r = subprocess.run(['adb', *a], capture_output=True, text=True, timeout=timeout)
    if check and r.returncode:
        raise SystemExit(f'adb {a}: {r.stdout}{r.stderr}')
    return r.stdout


def sh(cmd, **k):
    return adb('shell', cmd, **k)


def shot(name):
    with open(f'{SHOTS}/{name}.png', 'wb') as f:
        f.write(subprocess.run(['adb', 'exec-out', 'screencap', '-p'], capture_output=True).stdout)


def nodes():
    sh('rm -f /sdcard/w.xml; uiautomator dump /sdcard/w.xml', check=False)
    x = sh('cat /sdcard/w.xml', check=False)
    try:
        return [(n.get('content-desc') or n.get('text') or '', n.get('bounds')) for n in ET.fromstring(x).iter('node')]
    except ET.ParseError:
        return []


def words():
    return '\n'.join(t for t, _ in nodes() if t)


def find(text, wait=40):
    end = time.time() + wait
    while time.time() < end:
        hits = [b for t, b in nodes() if text in t]
        if hits:
            # The smallest box that has the words is the control itself.
            boxes = [tuple(map(int, re.findall(r'-?\d+', b))) for b in hits]
            return min(boxes, key=lambda b: (b[2] - b[0]) * (b[3] - b[1]))
        time.sleep(1)
    shot('failed')
    raise SystemExit(f'not on screen: {text!r}\n--- screen:\n{words()}')


def tap(text):
    a, b, c, d = find(text)
    sh(f'input tap {(a + c) // 2} {(b + d) // 2}')
    time.sleep(1.5)


def ok(name, good, detail=''):
    print(('PASS ' if good else 'FAIL ') + name, detail, flush=True)
    if not good:
        shot('failed')
        raise SystemExit(1)


def sms(text, sender='127'):
    adb('emu', 'sms', 'send', sender, text)
    time.sleep(1)


def paid(n, amount, balance):
    return (f'Dear xyz You have paid ETB {amount} for goods purchased from 1234 - Example Store {n}. '
            f'Your transaction number is EXA000000{n}. Your current balance is ETB {balance}.')


def clock(hms):
    """Sets the time of day in Ethiopia, on the phone's own date."""
    day = sh('date +%m%d').strip()
    year = sh('date +%Y').strip()
    h, m, s = hms.split(':')
    sh(f'date {day}{h}{m}{year}.{s}')
    sh('am broadcast -a android.intent.action.TIME_SET', check=False)
    time.sleep(2)


def told():
    d = sh('dumpsys notification --noredact', check=False)
    mine = [b for b in d.split('NotificationRecord(')[1:] if f'pkg={APP}' in b]
    return [m for b in mine for m in re.findall(r'android\.title=\w+ \((.*?)\)\n', b)]


def alarm():
    d = sh('dumpsys alarm', check=False)
    return 'app.santimmap.DAILY' in d


def ready():
    adb('wait-for-device')
    end = time.time() + 240
    while time.time() < end:
        if sh('getprop sys.boot_completed', check=False).strip() == '1':
            time.sleep(8)
            return
        time.sleep(2)
    raise SystemExit('the phone did not start')


adb('root', check=False)
time.sleep(4)
adb('wait-for-device')
api = int(sh('getprop ro.build.version.sdk'))
sh('settings put global auto_time 0; settings put global auto_time_zone 0', check=False)
sh('setprop persist.sys.timezone Africa/Addis_Ababa')
sh('cmd alarm set-timezone Africa/Addis_Ababa', check=False)
clock('14:00:00')

adb('install', OLD)
for p in ['READ_SMS', 'RECEIVE_SMS'] + (['POST_NOTIFICATIONS'] if api >= 33 else []):
    sh(f'pm grant {APP} android.permission.{p}')
sms(paid(1, '100.00', '900.00'))
sh(f'am start -W -n {APP}/.MainActivity')
tap('Read my bank messages')
tap('Continue')
find('All accounts')
shot('01-old-version')
ok('1.1.0 reads a message', '100' in words())

print(adb('install', '-r', NEW))
sh(f'am start -W -n {APP}/.MainActivity')
find('All accounts')
shot('02-upgraded')
ok('the payment is still there after the update', '100' in words(), sh(f'dumpsys package {APP} | grep versionName').strip())
perms = sh(f'dumpsys package {APP}')
ok('no internet permission on the phone', 'android.permission.INTERNET' not in perms)
print('journey so far is fine on API', api)
