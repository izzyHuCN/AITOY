import hashlib, os, io, time, sys

ROOT = 'C:/AITOY/esp-spot/example/xiaozhi_wakeword_up/'
FILES = [
    'build/xiaozhi.bin', 'build-en/xiaozhi.bin', 'build-console/xiaozhi.bin', 'build-console-en/xiaozhi.bin',
    'sdkconfig', 'sdkconfig.en', 'sdkconfig.console', 'sdkconfig.console-en', 'dependencies.lock',
    'build-test/xiaozhi.bin', 'build-test-v0/xiaozhi.bin', 'build-test-v1/xiaozhi.bin',
    'build-test-v1b/xiaozhi.bin', 'build-test-v2/xiaozhi.bin', 'build-test-v2s/xiaozhi.bin',
    'build-test-s2/xiaozhi.bin', 'build-test-s3/xiaozhi.bin', 'build-test-s4/xiaozhi.bin',
    'build-test-loud/xiaozhi.bin', 'build-test-custom/xiaozhi.bin',
]

rows = []
for f in FILES:
    p = os.path.join(ROOT, f)
    if not os.path.exists(p):
        rows.append((f, 'MISSING', '0', ''))
        continue
    st = os.stat(p)
    h = hashlib.md5(open(p, 'rb').read()).hexdigest()
    rows.append((f, time.strftime('%Y-%m-%d %H:%M:%S', time.localtime(st.st_mtime)), str(st.st_size), h))

out = sys.argv[1]
with io.open(out, 'w', encoding='utf-8', newline='\r\n') as fh:
    for r in rows:
        fh.write('\t'.join(r) + '\n')
for r in rows:
    print('\t'.join(r))
