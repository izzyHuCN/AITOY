"""Cloud-directed ESP flashing using a local USB executor over SSH stdio.

Cloud needs Python's standard library only. The Windows executor needs esptool
4.12.0 and pyserial 3.5. No RFC2217, arbitrary shell jobs, or public listeners.
"""
import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import re
import select
import shlex
import socket
import struct
import subprocess
import sys
import time

MAX_MESSAGE = 64 * 1024 * 1024
PROTECTED = {'d0:cf:13:31:63:d4', 'd0:cf:13:31:64:4c', 'd0:cf:13:31:65:38',
             'd0:cf:13:31:64:48', 'd0:cf:13:31:64:f4'}
SERVER_SCRIPT = '/home/ecs-user/aitoy-remote-usb/20261017/remote_usb.py'


def norm_mac(value):
    value = value.lower().strip()
    if not re.fullmatch(r'(?:[0-9a-f]{2}:){5}[0-9a-f]{2}', value):
        raise ValueError('Invalid MAC; use aa:bb:cc:dd:ee:ff')
    return value


def session_name(value):
    if not re.fullmatch(r'[a-z0-9][a-z0-9_-]{0,30}', value):
        raise ValueError('Session must use 1-31 lowercase letters, digits, _ or -')
    return value


def send(stream, message):
    data = json.dumps(message, ensure_ascii=True, separators=(',', ':')).encode() + b'\n'
    if len(data) > MAX_MESSAGE:
        raise ValueError('Request exceeds transfer limit')
    stream.write(data)
    stream.flush()


def receive(stream):
    line = stream.readline(MAX_MESSAGE + 1)
    if not line:
        raise EOFError('Peer disconnected')
    if len(line) > MAX_MESSAGE or not line.endswith(b'\n'):
        raise ValueError('Invalid or oversized request')
    return json.loads(line)


def socket_path(name):
    folder = Path.home() / '.local/share/aitoy-remote-usb'
    folder.mkdir(parents=True, exist_ok=True, mode=0o700)
    os.chmod(folder, 0o700)
    return folder / (session_name(name) + '.sock')


def broker(name):
    """One serialized control connection, authenticated by the existing SSH login."""
    path = socket_path(name)
    listener = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    bound = False
    try:
        listener.bind(str(path))  # Never remove another active/stale session automatically.
        bound = True
        os.chmod(path, 0o600)
        listener.listen(1)
        while True:
            readable, _, _ = select.select([listener, sys.stdin.buffer], [], [], 30)
            if sys.stdin.buffer in readable:
                raise EOFError('Local executor disconnected')
            if listener not in readable:
                continue
            conn, _ = listener.accept()
            with conn:
                conn.settimeout(7200)
                stream = conn.makefile('rwb')
                try:
                    request = receive(stream)
                    send(sys.stdout.buffer, request)
                    ready, _, _ = select.select([sys.stdin.buffer], [], [], 7200)
                    if not ready:
                        raise TimeoutError('Executor response timeout')
                    response = receive(sys.stdin.buffer)
                    send(stream, response)
                except (EOFError, TimeoutError):
                    raise
                except Exception as exc:
                    send(stream, {'ok': False, 'error': str(exc)})
    finally:
        listener.close()
        if bound:
            path.unlink(missing_ok=True)


def validate_segments(manifest, actual, expected_mac):
    if norm_mac(manifest['expected_mac']) != norm_mac(expected_mac):
        raise ValueError('Manifest MAC differs from the current physical device')
    if expected_mac in PROTECTED:
        raise ValueError('Protected existing/display board: writes refused')
    if manifest['chip'] != actual['chip']:
        raise ValueError('Manifest chip differs from physical chip')
    if manifest['flash_size_bytes'] != actual['flash_size_bytes']:
        raise ValueError('Manifest flash capacity differs from physical capacity')
    if manifest.get('flash_mode') not in ('dio', 'dout', 'qio', 'qout'):
        raise ValueError('Explicit supported flash_mode required')
    if manifest.get('flash_freq') not in ('20m', '26m', '40m', '80m'):
        raise ValueError('Explicit supported flash_freq required')
    segments = []
    for item in manifest['segments']:
        offset = int(item['address'], 0) if isinstance(item['address'], str) else item['address']
        data = base64.b64decode(item['data'], validate=True)
        if not isinstance(offset, int) or offset < 0 or offset % 4096:
            raise ValueError('Each segment address must be nonnegative and sector aligned')
        if not data or offset + len(data) > actual['flash_size_bytes']:
            raise ValueError('Empty segment or segment outside physical flash')
        sha = hashlib.sha256(data).hexdigest()
        if sha != item['sha256'].lower():
            raise ValueError('Segment SHA256 mismatch')
        # esptool erases full sectors; check sector ranges, not just byte ranges.
        segments.append((offset, data, sha, (offset + len(data) + 4095) // 4096 * 4096))
    segments.sort()
    if not segments or len(segments) > 16:
        raise ValueError('Expected 1-16 explicit segments')
    for left, right in zip(segments, segments[1:]):
        if left[3] > right[0]:
            raise ValueError('Segment erase ranges overlap')
    return segments


class Executor:
    def __init__(self, port, allow_write, evidence):
        if os.name == 'nt' and not re.fullmatch(r'COM\d+', port, re.I):
            raise ValueError('Windows executor requires an actual COM port, not a network serial URL')
        self.port = port
        self.allow_write = allow_write
        self.folder = evidence
        self.folder.mkdir(parents=True, exist_ok=True)
        self.backup = None
        import esptool
        import serial
        if esptool.__version__ != '4.12.0' or serial.VERSION != '3.5':
            raise ValueError('Use esptool==4.12.0 and pyserial==3.5 for this package')

    def run(self, label, args, before='default_reset', after='hard_reset', timeout=7200):
        stamp = time.strftime('%Y%m%d-%H%M%S') + '-' + str(time.time_ns() % 1000000000)
        log = self.folder / (stamp + '-' + label + '.log')
        command = [sys.executable, '-m', 'esptool', '--port', self.port,
                   '--baud', '115200', '--before', before, '--after', after, *args]
        env = os.environ.copy()
        env['PYTHONIOENCODING'] = 'utf-8'
        result = subprocess.run(command, capture_output=True, text=True, errors='replace',
                                timeout=timeout, env=env)
        log.write_text(result.stdout + result.stderr, encoding='utf-8')
        if result.returncode:
            raise RuntimeError(f'{label} failed; local private log: {log}')
        return result.stdout

    def status(self):
        from serial.tools import list_ports
        ports = [dict(port=p.device, vid=p.vid, pid=p.pid, serial_number=p.serial_number)
                 for p in list_ports.comports() if p.device.upper() == self.port.upper()]
        return {'port': self.port, 'metadata': ports, 'allow_write': self.allow_write,
                'backup_ready': self.backup is not None, 'serial_opened': False}

    def identity(self, after='hard_reset'):
        out = self.run('identity', ['read_mac'], after=after)
        match = re.search(r'^MAC:\s*((?:[0-9a-f]{2}:){5}[0-9a-f]{2})', out, re.M | re.I)
        if not match:
            raise ValueError('Physical MAC not obtained')
        return norm_mac(match.group(1))

    def probe(self):
        out = self.run('probe', ['flash_id'])
        mac = re.search(r'^MAC:\s*((?:[0-9a-f]{2}:){5}[0-9a-f]{2})', out, re.M | re.I)
        chip = re.search(r'^Chip is (ESP[0-9A-Z-]+)', out, re.M)
        size = re.search(r'Detected flash size:\s*(\d+)(KB|MB)', out)
        if not all((mac, chip, size)):
            raise ValueError('Physical MAC, chip, or flash size unavailable')
        capacity = int(size.group(1)) * (1024 if size.group(2) == 'KB' else 1024 * 1024)
        return {'mac': norm_mac(mac.group(1)), 'chip': chip.group(1).lower().replace('-', ''),
                'flash_size_bytes': capacity, 'features': next((line for line in out.splitlines()
                if line.startswith('Features:')), ''), 'protected': norm_mac(mac.group(1)) in PROTECTED}

    def make_backup(self, mac):
        actual = self.probe()
        if actual['mac'] != norm_mac(mac):
            raise ValueError('Device changed; backup refused')
        folder = self.folder / actual['mac'].replace(':', '') / (time.strftime('%Y%m%d-%H%M%S') + '-' + str(time.time_ns() % 1000000000))
        folder.mkdir(parents=True)
        target = folder / 'original-full.bin'
        self.run('backup', ['read_flash', '0x0', hex(actual['flash_size_bytes']), str(target)])
        if target.stat().st_size != actual['flash_size_bytes']:
            raise ValueError('Backup length mismatch')
        metadata = {**actual, 'path': str(target), 'sha256': hashlib.sha256(target.read_bytes()).hexdigest()}
        (folder / 'backup.json').write_text(json.dumps(metadata, indent=2), encoding='utf-8')
        self.backup = metadata
        return metadata

    def flash(self, manifest):
        if not self.allow_write:
            raise ValueError('Executor started read-only; --allow-write is required for actual flashing')
        actual = self.probe()
        segments = validate_segments(manifest, actual, actual['mac'])
        if not self.backup or self.backup['mac'] != actual['mac']:
            raise ValueError('Full backup of this physical MAC is required in this session')
        backup = Path(self.backup['path'])
        if backup.stat().st_size != actual['flash_size_bytes'] or hashlib.sha256(backup.read_bytes()).hexdigest() != self.backup['sha256']:
            raise ValueError('Backup integrity verification failed')
        security = self.run('security', ['get_security_info'])
        if 'Secure Boot: Disabled' not in security or 'Flash Encryption: Disabled' not in security:
            raise ValueError('Secure boot / encryption state is not explicitly disabled; flashing refused')
        previous = backup.read_bytes()
        replacement = next((d for o, d, s, end in segments if o == 0x8000), None)
        table = replacement if replacement is not None else previous[0x8000:0x9000]
        partitions = []
        for offset in range(0, min(len(table), 4096) - 31, 32):
            magic, typ, subtype, start, size, name, flags = struct.unpack_from('<HBBII16sI', table, offset)
            if magic != 0x50aa: break
            if start < 0x9000 or not size or start + size > actual['flash_size_bytes']:
                raise ValueError('Invalid partition entry')
            partitions.append((typ, start, size))
        if not partitions:
            raise ValueError('Valid existing or replacement partition table required')
        if all(b == 255 for b in previous[:0x9000]):
            if not any(o == 0 for o, d, s, end in segments) or replacement is None:
                raise ValueError('Blank board requires explicit bootloader and partition table; app-only refused')
        from esptool.targets import CHIP_DEFS
        chip_id = CHIP_DEFS[actual['chip']].IMAGE_CHIP_ID
        for offset, data, sha, end in segments:
            if offset == 0:
                if end > 0x8000: raise ValueError('Bootloader overlaps partition table')
            elif offset == 0x8000:
                if end > 0x9000: raise ValueError('Partition table exceeds its sector')
            elif not any(offset == start and end <= start + size for typ, start, size in partitions):
                raise ValueError('Segment must start at a verified partition boundary and fit its erase range')
            if offset == 0 or any(typ == 0 and offset == start for typ, start, size in partitions):
                if len(data) < 24 or data[0] != 0xe9 or struct.unpack_from('<H', data, 12)[0] != chip_id:
                    raise ValueError('Bootloader/app image header does not match the physical chip')
        staging = backup.parent / ('flash-' + str(time.time_ns()))
        staging.mkdir()
        paths = []
        for offset, data, sha, end in segments:
            path = staging / f'{offset:08x}.bin'
            path.write_bytes(data)
            paths.extend([hex(offset), str(path)])
        meta = {k: v for k, v in manifest.items() if k != 'segments'}
        meta['segments'] = [dict(address=hex(o), bytes=len(d), sha256=s) for o, d, s, end in segments]
        (staging / 'manifest.json').write_text(json.dumps(meta, indent=2), encoding='utf-8')
        if self.identity(after='no_reset') != actual['mac']:
            raise ValueError('Physical MAC changed immediately before write')
        backup_used = self.backup
        try:
            out = self.run('flash', ['--chip', actual['chip'], 'write_flash', '--flash_mode', manifest['flash_mode'],
                          '--flash_freq', manifest['flash_freq'], '--flash_size', 'keep', *paths],
                          before='no_reset', after='no_reset')
            if out.count('Hash of data verified.') != len(segments):
                raise ValueError('Not all segment hashes were verified')
            self.run('verify', ['--chip', actual['chip'], 'verify_flash', *paths], before='no_reset', after='no_reset')
        finally:
            self.backup = None  # A second write needs a fresh backup of current content.
            self.run('restart', ['run'], before='no_reset', after='hard_reset', timeout=30)
        return {'mac': actual['mac'], 'verified': True, 'manifest': str(staging / 'manifest.json'),
                'backup': backup_used, 'hardware_acceptance': 'still required'}

    def dispatch(self, request):
        op = request.get('op')
        if op == 'disconnect': return {'disconnecting': True, 'serial_opened': False}
        if op == 'status': return self.status()
        if op == 'probe': return self.probe()
        if op == 'backup': return self.make_backup(request['expected_mac'])
        if op == 'flash': return self.flash(request['manifest'])
        raise ValueError('Unsupported operation; arbitrary commands and erase_chip are not accepted')


def agent(args):
    folder = Path.home() / 'AIToyRemoteUsbEvidence'
    folder.mkdir(exist_ok=True)
    lock = (folder / ('port-' + re.sub(r'[^A-Za-z0-9_-]', '_', args.port) + '.lock')).open('a+b')
    lock.seek(0); lock.write(b'0'); lock.flush(); lock.seek(0)
    if os.name == 'nt':
        import msvcrt
        msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
    else:
        import fcntl
        fcntl.flock(lock.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
    executor = Executor(args.port, args.allow_write, folder)
    name = session_name(args.session)
    command = ['ssh', '-T', '-o', 'BatchMode=yes', '-o', 'ServerAliveInterval=30', '-o', 'ServerAliveCountMax=3']
    if args.identity: command += ['-i', args.identity]
    command += [args.host, 'python3 -u ' + shlex.quote(SERVER_SCRIPT) + ' broker --session ' + name]
    proc = subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                            creationflags=subprocess.CREATE_NO_WINDOW if os.name == 'nt' else 0)
    print(f'Local USB executor: session={name}, port={args.port}, writes={args.allow_write}', flush=True)
    print(f'Private evidence: {folder}. Keep this window open; Ctrl+C disconnects.', flush=True)
    try:
        while True:
            request = receive(proc.stdout)
            op = request.get('op')
            print('Cloud request:', op, flush=True)
            try: response = {'ok': True, 'result': executor.dispatch(request)}
            except Exception as exc: response = {'ok': False, 'error': str(exc)}
            send(proc.stdin, response)
            if op == 'disconnect': break
    except (EOFError, KeyboardInterrupt):
        pass
    finally:
        proc.stdin.close()
        try: proc.wait(timeout=5)
        except subprocess.TimeoutExpired: proc.terminate(); proc.wait(timeout=5)
        lock.close()


def client(args):
    request = {'op': args.command}
    if args.command == 'backup': request['expected_mac'] = norm_mac(args.expected_mac)
    if args.command == 'flash':
        source = Path(args.manifest).resolve()
        manifest = json.loads(source.read_text(encoding='utf-8-sig'))
        for segment in manifest['segments']:
            path = Path(segment.pop('file'))
            if not path.is_absolute(): path = source.parent / path
            data = path.read_bytes()
            if hashlib.sha256(data).hexdigest() != segment['sha256'].lower():
                raise ValueError('Cloud artifact SHA256 differs from manifest')
            segment['data'] = base64.b64encode(data).decode()
        request['manifest'] = manifest
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
        sock.settimeout(7300)
        sock.connect(str(socket_path(args.session)))
        stream = sock.makefile('rwb')
        send(stream, request)
        result = receive(stream)
    print(json.dumps(result, ensure_ascii=False, indent=2))
    if not result.get('ok'): raise SystemExit(1)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='command', required=True)
    ap = sub.add_parser('agent')
    ap.add_argument('--host', default='aitoy')
    ap.add_argument('--port', required=True)
    ap.add_argument('--session', required=True)
    ap.add_argument('--identity')
    ap.add_argument('--allow-write', action='store_true')
    for cmd in ('broker', 'status', 'probe', 'backup', 'flash', 'disconnect'):
        cp = sub.add_parser(cmd)
        cp.add_argument('--session', required=True)
        if cmd == 'backup': cp.add_argument('--expected-mac', required=True)
        if cmd == 'flash': cp.add_argument('--manifest', required=True)
    args = parser.parse_args()
    if args.command == 'agent': agent(args)
    elif args.command == 'broker': broker(args.session)
    else: client(args)


if __name__ == '__main__':
    try: main()
    except (ValueError, OSError, RuntimeError) as exc:
        print('ERROR:', str(exc), file=sys.stderr)
        raise SystemExit(1)
