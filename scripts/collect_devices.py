#!/usr/bin/env python3
"""Incremental, read-only device collection; private data stays outside Git."""
import argparse
import datetime as dt
import fcntl
import hashlib
from html.parser import HTMLParser
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import urllib.parse
import urllib.request

PRIVATE = Path.home() / 'container-data/cpap-monitor-candidate/standard-20260919'

def ensure_card_wifi(ssid, wifi_interface, default_interface):
    """Reconnect the user-approved saved card network only when unreachable."""
    try:
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
        with opener.open('http://192.168.4.1', timeout=5):
            return
    except OSError:
        pass
    route = subprocess.run(['/sbin/route', '-n', 'get', 'default'], capture_output=True, text=True, timeout=10)
    if route.returncode or not any(
        line.strip() == f'interface: {default_interface}' for line in route.stdout.splitlines()
    ):
        raise RuntimeError('Card unreachable; Wi-Fi reconnect deferred because Ethernet is not the default route')
    joined = subprocess.run(['/usr/sbin/networksetup', '-setairportnetwork', wifi_interface, ssid], capture_output=True, text=True, timeout=30)
    if joined.returncode or 'Error' in joined.stdout:
        raise RuntimeError('Could not reconnect saved card Wi-Fi network')

class Listing(HTMLParser):
    def __init__(self):
        super().__init__()
        self.links = []
        self.link = None
        self.line = ''
    def handle_starttag(self, tag, attrs):
        if tag == 'a':
            self.link = dict(attrs).get('href')
            self.label = ''
    def handle_data(self, data):
        if self.link is not None:
            self.label += data
        else:
            self.line += data
    def handle_endtag(self, tag):
        if tag == 'a' and self.link is not None:
            self.links.append((self.link, self.label.strip(), self.line.strip().split('\n')[-1]))
            self.link = None
            self.line = ''

def atomic_write(path, content):
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    fd, name = tempfile.mkstemp(dir=path.parent)
    try:
        with os.fdopen(fd, 'wb') as out:
            out.write(content)
            out.flush()
            os.fsync(out.fileno())
        os.replace(name, path)
    finally:
        if os.path.exists(name):
            os.unlink(name)

def validate(name, data):
    if not data or data.lstrip().lower().startswith((b'<!doctype', b'<html')):
        raise ValueError('Empty file or HTML received instead of recording')
    if name.lower().endswith('.edf'):
        if len(data) < 256 or data[:8].strip() != b'0':
            raise ValueError('Invalid EDF header')
        header, records, signals = int(data[184:192]), int(data[236:244]), int(data[252:256])
        if signals <= 0 or header != 256 * (signals + 1) or len(data) < header:
            raise ValueError('Incomplete EDF header')
        samples = sum(int(data[256 + signals * 216 + i * 8:256 + signals * 216 + (i + 1) * 8]) for i in range(signals))
        record_bytes = samples * 2
        if record_bytes <= 0 or (len(data) - header) % record_bytes:
            raise ValueError('Incomplete EDF record')
        if records >= 0 and len(data) != header + records * record_bytes:
            raise ValueError('EDF length does not match header')
    if name.lower().endswith('.json'):
        json.loads(data)

def collect_card(args, state):
    base = args.card_url.rstrip('/')
    def read(href):
        url = urllib.parse.urljoin(base + '/', href)
        if urllib.parse.urlsplit(url).netloc != urllib.parse.urlsplit(base).netloc:
            raise ValueError('Card link points to another host')
        # No ambient HTTP proxy for a private device.
        with urllib.request.build_opener(urllib.request.ProxyHandler({})).open(url, timeout=15) as response:
            data = response.read(64 * 1024 * 1024 + 1)
            if len(data) > 64 * 1024 * 1024:
                raise ValueError('Card file exceeds size limit')
            expected = response.headers.get('Content-Length')
            if expected is not None and len(data) != int(expected):
                raise ValueError('Incomplete HTTP download')
            return data
    def listing(href):
        parser = Listing()
        parser.feed(read(href).decode('gb18030', errors='replace'))
        return parser.links
    downloaded = 0
    files = state.setdefault('files', {})
    cutoff = (dt.date.today() - dt.timedelta(days=args.days)).strftime('%Y%m%d')
    def walk(href, relative, depth=0):
        nonlocal downloaded
        if depth > 3:
            raise ValueError('Unexpected card directory depth')
        entries = listing(href)
        if not entries:
            raise ValueError('Card returned no directory entries')
        for link, name, stamp in entries:
            if name in ('.', '..') or not name or '/' in name or '\\' in name:
                continue
            if link.startswith('dir?'):
                if relative == Path('.') and name not in ('DATALOG', 'SETTINGS'):
                    continue
                if relative == Path('DATALOG') and (not re.fullmatch(r'\d{8}', name) or name < cutoff):
                    continue
                walk(link, relative / name, depth + 1)
            elif '/download?' in link or link.startswith('download?'):
                if relative == Path('.') and name.lower() not in ('str.edf', 'journal.jnl', 'identification.json', 'identification.crc'):
                    continue
                destination = args.card_dir / relative / name
                if destination.parent.exists():
                    destination = next((p for p in destination.parent.iterdir() if p.name.lower() == name.lower()), destination)
                key = str(relative / name)
                previous = files.get(key, {})
                if previous.get('stamp') == stamp and destination.is_file() and hashlib.sha256(destination.read_bytes()).hexdigest() == previous.get('sha256'):
                    continue
                data = read(link)
                validate(name, data)
                digest = hashlib.sha256(data).hexdigest()
                if destination.exists():
                    old = destination.read_bytes()
                    old_digest = hashlib.sha256(old).hexdigest()
                    if old_digest != digest:
                        atomic_write(args.state_dir / 'revisions' / relative / (name + '.' + old_digest), old)
                atomic_write(destination, data)
                files[key] = {'stamp': stamp, 'sha256': digest, 'bytes': len(data)}
                downloaded += 1
    walk('dir?dir=A:', Path('.'))
    return {'status': 'ok', 'downloaded': downloaded}

def collect_ring(args, state):
    binary = args.state_dir / 'bin/o2ring-info'
    download = args.state_dir / 'bin/o2ring-download'
    if not binary.exists() or not download.exists():
        raise RuntimeError('Compile O2Ring tools before enabling collection')
    probe = [str(binary), args.ring]
    if args.sync_ring_clock:
        probe.extend(['--sync-time', args.ring_serial])
    result = subprocess.run(probe, capture_output=True, text=True, timeout=55)
    atomic_write(args.state_dir / 'o2ring-last-probe.txt', (result.stdout + result.stderr).encode())
    if result.returncode:
        if result.returncode == 3:
            return {'status': 'unavailable', 'downloaded': 0}
        if 'not in standby; refusing to set the clock during a recording.' in result.stderr:
            return {'status': 'recording', 'clock': 'deferred', 'downloaded': 0}
        raise RuntimeError('O2Ring probe or clock sync failed; see private probe log')
    count = 0
    fingerprints = state.setdefault('ring_sha256', {})
    for session in re.findall(r'^\s+([0-9]{14})\s*$', result.stdout, flags=re.M):
        output = args.state_dir / 'o2ring' / (session + '.vld')
        previous = output.read_bytes() if output.exists() else b''
        previous_digest = hashlib.sha256(previous).hexdigest()
        if previous and fingerprints.get(session) == previous_digest:
            continue
        output.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
        with tempfile.TemporaryDirectory(dir=output.parent) as directory:
            staging = Path(directory) / output.name
            transfer = subprocess.run(
                [str(download), args.ring, session, str(staging)],
                capture_output=True, timeout=100,
            )
            if transfer.returncode or not staging.is_file():
                raise RuntimeError('O2Ring transfer failed')
            data = staging.read_bytes()
            if len(data) < 26 or data[:2] != b'\x03\x00':
                raise ValueError('Invalid O2Ring VLD3 header')
            digest = hashlib.sha256(data).hexdigest()
            if output.exists() and previous_digest != digest:
                backup = args.state_dir / 'revisions' / 'o2ring' / (output.name + '.' + previous_digest)
                atomic_write(backup, previous)
            os.replace(staging, output)
            fingerprints[session] = digest
        count += 1
    clock = 'measured'
    if args.sync_ring_clock:
        clock = 'synced' if 'Clock sync verified' in result.stdout else 'within_tolerance'
    return {'status': 'ok', 'clock': clock, 'downloaded': count}

def notify_operational_failure(message):
    """Prefer Studio delivery; retain Mini fallback. Never print message/output."""
    commands = [
        ['/Users/titocr/code/infrastructure/scripts/send-discord-notification.py'],
        ['ssh', '-o', 'BatchMode=yes', '-o', 'ConnectTimeout=8', 'bluetardis',
         '/Users/titocr/media-center-25/scripts/send-monitor-notification.sh'],
    ]
    for index, command in enumerate(commands):
        try:
            sent = subprocess.run(command, input=message, text=True,
                                  capture_output=True, timeout=25)
            if sent.returncode == 0:
                return True
        except (OSError, subprocess.TimeoutExpired):
            pass
        if index == 0:
            print('Studio notification unavailable; trying Mini fallback')
    return False


def main():
    os.umask(0o077)
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--card-url', default='http://192.168.4.1')
    parser.add_argument('--card-dir', type=Path, default=PRIVATE / 'card')
    parser.add_argument('--state-dir', type=Path, default=PRIVATE / 'collection')
    parser.add_argument('--days', type=int, default=14)
    parser.add_argument('--reconnect-card-wifi', metavar='SSID')
    parser.add_argument('--wifi-interface', default='en1')
    parser.add_argument('--default-route-interface', default='en0')
    parser.add_argument('--ring', metavar='DEVICE')
    parser.add_argument('--ring-serial')
    parser.add_argument('--sync-ring-clock', action='store_true')
    parser.add_argument('--skip-ring', action='store_true')
    parser.add_argument('--notify', action='store_true')
    args = parser.parse_args()
    if args.reconnect_card_wifi and args.card_url != 'http://192.168.4.1':
        parser.error('--reconnect-card-wifi requires the default ez Share URL')
    if args.sync_ring_clock and (not args.ring or not args.ring_serial or args.skip_ring):
        parser.error('--sync-ring-clock requires an enabled ring and --ring-serial')
    args.state_dir.mkdir(parents=True, exist_ok=True, mode=0o700)
    with (args.state_dir / 'collector.lock').open('a') as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            print('Collection already running')
            return
        state_path = args.state_dir / 'state.json'
        state = json.loads(state_path.read_text()) if state_path.exists() else {}
        results = {}
        def collect_card_connected():
            if args.reconnect_card_wifi:
                ensure_card_wifi(args.reconnect_card_wifi, args.wifi_interface, args.default_route_interface)
            return collect_card(args, state)
        for device, operation in [('ezshare', collect_card_connected), ('o2ring', lambda: collect_ring(args, state))]:
            if device == 'o2ring' and (args.skip_ring or not args.ring):
                continue
            try:
                results[device] = operation()
            except Exception as error:
                results[device] = {'status': 'error', 'error_type': type(error).__name__}
                print(f'{device}: {type(error).__name__}; check private collection state', flush=True)
        failures = [device for device, result in results.items() if result['status'] == 'error']
        signature = ','.join(failures)
        streak = state.get('failure_streak', 0) + 1 if signature and signature == state.get('failure_signature') else int(bool(signature))
        state.update(last_run=dt.datetime.now().astimezone().isoformat(), results=results, failure_signature=signature, failure_streak=streak)
        if args.notify and signature and streak >= 3 and state.get('alerted_signature') != signature:
            # Generic operational status only; no filenames, dates or health readings.
            message = f'CPAP collector: persistent collection failure ({signature}). Check the private collector log on the Mac Studio.'
            if notify_operational_failure(message):
                state['alerted_signature'] = signature
            else:
                print('Discord delivery failed; will retry next run')
        if not signature:
            state.pop('alerted_signature', None)
        atomic_write(state_path, json.dumps(state, indent=2).encode())
        print(json.dumps(results), flush=True)
        if failures:
            raise SystemExit(1)

if __name__ == '__main__':
    main()
