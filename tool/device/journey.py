"""Drives the real release app on an emulator, as a person would.

Upgrades from 1.1.0, sends invented bank messages, hides amounts, waits for the
daily message at 21:30, restarts the phone and lets it miss an evening.
Usage: journey.py OLD_APK NEW_APK SHOTS_DIR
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


def swipe(up=True):
    a, b = (1500, 700) if up else (700, 1500)
    sh(f'input swipe 500 {a} 500 {b} 400')
    time.sleep(1)


def find(text, wait=40, scroll=False):
    end = time.time() + wait
    while time.time() < end:
        hits = [b for t, b in nodes() if text in t]
        if hits:
            # The smallest box that has the words is the control itself.
            boxes = [tuple(map(int, re.findall(r'-?\d+', b))) for b in hits]
            return min(boxes, key=lambda b: (b[2] - b[0]) * (b[3] - b[1]))
        swipe() if scroll else time.sleep(1)
    fail(f'not on screen: {text!r}\n--- screen:\n{words()}')


def tap(text, scroll=False):
    a, b, c, d = find(text, scroll=scroll)
    sh(f'input tap {(a + c) // 2} {(b + d) // 2}')
    time.sleep(1.5)


def fail(why):
    shot('failed')
    log = sh('logcat -d -b crash,main,system', check=False).splitlines()
    mine = [x for x in log if APP in x or 'AndroidRuntime' in x or ' flutter ' in x or 'DEBUG   :' in x]
    raise SystemExit(why + '\n--- log:\n' + '\n'.join(mine[-60:]))


def ok(name, good, detail=''):
    print(('PASS ' if good else 'FAIL ') + name, detail, flush=True)
    if not good:
        fail(name)


def sms(text, sender='127'):
    """Sends a message and waits until the phone has stored it."""
    count = lambda: sh('content query --uri content://sms/inbox --projection _id', check=False).count('Row:')
    before = count()
    adb('emu', 'sms', 'send', sender, text)
    end = time.time() + 60
    while time.time() < end:
        if count() > before:
            return
        time.sleep(1)
    raise SystemExit('the phone did not store the message')


def paid(n, amount, balance):
    return (f'Dear xyz You have paid ETB {amount} for goods purchased from 1234 - Example Store {n}. '
            f'Your transaction number is EXA000000{n}. Your current balance is ETB {balance}.')


DAY = '28'  # A Monday in December 2026, so the week and the month hold every payment.


def clock(hms, day=None):
    """Sets the clock of the phone, in Ethiopian time. Android tells the apps itself."""
    global DAY
    DAY = day or DAY
    h, m, s = hms.split(':')
    sh(f'date 12{DAY}{h}{m}2026.{s}')
    time.sleep(2)


def told():
    """(title, text, time shown) of each notification of the app."""
    d = sh('dumpsys notification --noredact', check=False)
    out = []
    for b in d.split('NotificationRecord(')[1:]:
        if f'pkg={APP}' not in b:
            continue
        t = re.search(r'android\.title=\w+ \((.*)\)', b)
        x = re.search(r'android\.text=\w+ \((.*)\)', b)
        w = re.search(r'mCreationTimeMs=(\d+)', b)
        if t and (t[1], x and x[1], w and w[1]) not in out:
            out.append((t[1], x and x[1], w and w[1]))
    return out


def daily(words, wait=100):
    end = time.time() + wait
    while time.time() < end:
        hits = [n for n in told() if n[0] == words]
        if hits:
            return hits[0]
        time.sleep(1)
    # Not the end: the steps after this one do not need it.
    bad.append(f'no message {words!r}')
    print('MISS', bad[-1], 'shown:', told(), 'now', sh('date'))
    state('while it is missing')
    return None


def state(when):
    """What Android and the app have planned, to see why a message did or did not come."""
    print(f'--- plan {when}:', sh('date').strip(), 'bucket', sh(f'am get-standby-bucket {APP}', check=False).strip())
    print(sh(f'cat /data/data/{APP}/shared_prefs/daily.xml', check=False))
    lines = sh('dumpsys alarm', check=False).splitlines()
    for i, x in enumerate(lines):
        if 'app.santimmap.DAILY' in x or (APP in x and 'uota' in x):
            print('\n'.join(y[:200] for y in lines[max(0, i - 2):i + 5]))
    print(sh(f"sqlite3 /data/data/{APP}/databases/santimmap.db \"SELECT k, v FROM kv WHERE k IN ('dailyTold', 'daily', 'dailyAt', 'cursor')\"", check=False))
    print('payments', stored('1'), '---')


bad = []


def stored(where):
    """How many payments the app has, read from its database without the app."""
    return int(sh(f'sqlite3 /data/data/{APP}/databases/santimmap.db "SELECT count(*) FROM txs WHERE {where}"').strip() or 0)


def alarm():
    return 'app.santimmap.DAILY' in sh('dumpsys alarm', check=False)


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
tap('Continue', scroll=True)
find('All accounts')
shot('01-old-version')
ok('1.1.0 reads a message', '100' in words())

print(adb('install', '-r', NEW))
time.sleep(10)  # Android ends the old version and tells the new one about the update.
try:
    print(sh(f'am start -W -n {APP}/.MainActivity', timeout=60))
except subprocess.TimeoutExpired:
    fail('the new version does not start after the update')
find('All accounts')
shot('02-upgraded')
ok('the payment is still there after the update', '100' in words(), sh(f'dumpsys package {APP} | grep versionName').strip())
perms = sh(f'dumpsys package {APP}')
ok('no internet permission on the phone', 'android.permission.INTERNET' not in perms)

# Hidden amounts, on the real screens.
tap('Hide amounts: This week')
find('Show amounts: This week')
ok('week can be hidden alone', 'Hide amounts: This month' in words() and 'Hide amounts: All accounts' in words())
shot('03-week-hidden')
tap('Show amounts: This week')

# The daily message, with the app closed.
sh('input keyevent KEYCODE_HOME')
time.sleep(3)
clock('21:29:35')
ok('an alarm is set', alarm())
early = [n for n in told() if 'spent' in n[0]]
ok('nothing is said before 21:30', not early, str(early))
first = daily("You've spent 100 ETB today.")
at = sh("date +%H:%M:%S").strip()
ok('the daily message comes at 21:30', '21:30:00' <= at <= '21:31:00', f'seen at {at}: {first[0]!r}')
ok('it holds today\'s spending only', first[1] in (None, '', 'null'), str(first))
sh('cmd statusbar expand-notifications', check=False)
time.sleep(2)
shot('04-daily')
sh('cmd statusbar collapse', check=False)
clock('21:29:50')
time.sleep(40)
again = daily("You've spent 100 ETB today.")
ok('it comes once a day, also when the clock is set back', again == first and sum('spent' in n[0] for n in told()) == 1, str(told()))

# A message that comes while the app is closed.
clock('22:10:00')
sms(paid(2, '50.00', '850.00'))
end = time.time() + 90
while time.time() < end and stored('amount = 5000') == 0:
    time.sleep(2)
ok('a payment is read while the app is closed', stored('amount = 5000') == 1, f"{stored('1')} payments stored")

# The phone is off at 21:30 and starts later.
adb('reboot')
time.sleep(10)
ready()
adb('root', check=False)
time.sleep(4)
adb('wait-for-device')
end = time.time() + 90
while time.time() < end and not alarm():
    time.sleep(3)
ok('the alarm is back after a restart', alarm())
# An emulator forgets its time zone when it restarts. A phone does not.
sh('setprop persist.sys.timezone Africa/Addis_Ababa')
sh('cmd alarm set-timezone Africa/Addis_Ababa', check=False)
clock('14:00:00', '29')
# The jumps of the clock make Android forget that the app was ever opened, and then
# it holds everything back for a day. On a phone an opened app is at worst "rare".
sh(f'am set-standby-bucket {APP} rare')
sms(paid(3, '30.00', '820.00'))
time.sleep(25)
state('in the afternoon')
clock('22:05:00')
time.sleep(5)
state('just after coming back')
missed = daily("You've spent 30 ETB today.", 150)
if missed:
    ok('an evening that was missed is told the same evening', True, f'seen at {sh("date +%H:%M:%S").strip()}')

# Hiding all accounts also hides the daily message.
sh(f'am start -W -n {APP}/.MainActivity')
tap('Hide amounts: All accounts')
find('Show amounts: All accounts')
seen = words()
ok('no amount is on the screen', not re.search(r'\d[\d,.]* birr|\d,\d{3}|\d\.\d{2}', seen), seen.replace('\n', ' | '))
shot('05-all-hidden')
sh('input keyevent KEYCODE_HOME')
time.sleep(3)
clock('21:29:45', '30')
if daily("Open SantimMap to see today's spending."):
    ok('the daily message holds no amount while hidden', not any(re.search(r'spent \d', n[0]) for n in told()), str(told()))

# A damaged database. Android itself deletes such a file, so this needs a real Android.
sh(f'am force-stop {APP}')
db = f'/data/data/{APP}/databases/santimmap.db'
pages = int(sh(f'stat -c %s {db}')) // 4096
sh(f'dd if=/dev/urandom of={db} bs=4096 seek=2 count=1 conv=notrunc')
sh(f'am start -W -n {APP}/.MainActivity')
time.sleep(6)
saved = stored('1')
files = sh(f'ls /data/data/{APP}/databases')
ok('a damaged file is kept and replaced', 'santimmap.db.damaged' in files and 'santimmap.db\n' in files, f'{pages} pages, {saved} payments: ' + files.replace('\n', ' '))
seen = words()
ok('the app opens with a damaged file', 'All accounts' in seen or 'Read my bank messages' in seen, seen.replace('\n', ' | '))
shot('06-damaged')
ok('the payments are there again', saved == 3, str(saved))

crash = [x for x in sh('logcat -d -b crash', check=False).splitlines() if APP in x]
ok('nothing crashed', not crash, '\n'.join(crash))
if bad:
    raise SystemExit('not right: ' + '; '.join(bad))
print('the whole journey is fine on API', api)
