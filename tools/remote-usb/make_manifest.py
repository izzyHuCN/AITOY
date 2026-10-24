"""Prepare a flash manifest from an actual build and an actual remote probe."""
import argparse
import hashlib
import json
from pathlib import Path

p=argparse.ArgumentParser(description=__doc__)
p.add_argument('--build-dir',required=True)
p.add_argument('--probe',required=True)
p.add_argument('--output',required=True)
a=p.parse_args()
build=Path(a.build_dir).resolve()
probe=json.loads(Path(a.probe).read_text(encoding='utf-8-sig'))
if not probe.get('ok'):
    raise SystemExit('Probe must be a successful, real cloud probe response')
actual=probe['result']
if actual.get('protected'):
    raise SystemExit('Protected board: refusing manifest generation')
args=json.loads((build/'flasher_args.json').read_text(encoding='utf-8-sig'))
settings=args['flash_settings']
compiled_chip=args.get('extra_esptool_args',{}).get('chip')
if compiled_chip!=actual['chip']:
    raise SystemExit('Build target does not match the physical chip')
segments=[]
for address,file in args['flash_files'].items():
    path=(build/file).resolve()
    if not path.is_relative_to(build):
        raise SystemExit('Build flash file escapes build folder; inspect it explicitly')
    data=path.read_bytes()
    if int(address,16)+len(data)>actual['flash_size_bytes']:
        raise SystemExit('Build flash image exceeds physical flash')
    segments.append({'address':address,'file':str(path),'sha256':hashlib.sha256(data).hexdigest()})
out=Path(a.output)
if out.exists():
    raise SystemExit('Output already exists; choose a new path')
manifest={'expected_mac':actual['mac'],'chip':actual['chip'],
    'flash_size_bytes':actual['flash_size_bytes'],'flash_mode':settings['flash_mode'],
    'flash_freq':settings['flash_freq'],'segments':segments}
out.write_text(json.dumps(manifest,ensure_ascii=False,indent=2),encoding='utf-8')
print('Created',out,'for',actual['mac'],'segments',len(segments))
