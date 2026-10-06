# 编码/换行转换小工具（只在本项目 _tmp 里用）：
#   python conv.py <文件> utf8bom-lf   -> UTF-8 带 BOM + 只用 LF（.ps1 用）
#   python conv.py <文件> gbk-crlf     -> GBK + CRLF（.bat / .csv 用）
# 关键：先把文件开头的 BOM 剥干净再写，免得叠成两个 BOM（踩过：PS 会因此报语法错）
import sys

path, mode = sys.argv[1], sys.argv[2]
raw = open(path, 'rb').read()
text = None
for enc in ('utf-8-sig', 'utf-8', 'gbk'):
    try:
        text = raw.decode(enc)
        break
    except Exception:
        continue
if text is None:
    raise SystemExit('cannot decode ' + path)
text = text.lstrip('\ufeff').replace('\r\n', '\n').replace('\r', '\n')

if mode == 'utf8bom-lf':
    data = b'\xef\xbb\xbf' + text.encode('utf-8')
elif mode == 'gbk-crlf':
    data = text.replace('\n', '\r\n').encode('gbk')
else:
    raise SystemExit('unknown mode ' + mode)
open(path, 'wb').write(data)

b = open(path, 'rb').read()
bare = b.count(b'\n') - b.count(b'\r\n')
print('{0}: {1} bytes, BOM={2}, CRLF={3}, bareLF={4}'.format(
    path, len(b), b[:3] == b'\xef\xbb\xbf', b.count(b'\r\n'), bare))
