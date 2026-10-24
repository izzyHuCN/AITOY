"""Bounded paid smoke test; long-duration real synthesis is deliberately excluded."""
import argparse
import subprocess
import sys
from pathlib import Path

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--allow-paid', action='store_true')
    parser.add_argument('--devices', type=int, default=1)
    parser.add_argument('--turns', type=int, default=1)
    parser.add_argument('--port', type=int, default=18000)
    parser.add_argument('--host', default='127.0.0.1')
    parser.add_argument('--dry-run', action='store_true')
    args = parser.parse_args()
    if not 1 <= args.devices <= 10 or not 1 <= args.turns <= 3:
        parser.error('limited to 1..10 devices and 1..3 turns per device')
    if not args.dry_run and not args.allow_paid:
        parser.error('paid calls disabled by default; explicit --allow-paid required')
    script = Path(__file__).resolve().parents[2] / '_tmp/cloud-expo-20261015/cloud-deploy/loadtest/run_load_cloud.py'
    command = [sys.executable, str(script), '--devices', str(args.devices), '--turns', str(args.turns),
               '--host', args.host, '--port', str(args.port)]
    if args.dry_run:
        command.append('--dry-run')
    print(f'Budgeted smoke: max {args.devices * args.turns} logical turns; provider guard must also be deployed.', flush=True)
    try:
        return subprocess.run(command, timeout=600).returncode
    except subprocess.TimeoutExpired:
        print('Stopped after 600s. Existing supplier charges are not refunded.', file=sys.stderr)
        return 124

if __name__ == '__main__':
    sys.exit(main())
