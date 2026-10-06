# -*- coding: utf-8 -*-
# Fix + audit: inside an `if ... ( ... )` block every ASCII paren in an echo must be
# escaped as ^( / ^) - an unescaped ")" closes the block early (cmd: "此时不应有 X。").
import sys

p = r'C:\AITOY\build-test-sens.bat'
t = open(p, 'rb').read().decode('gbk')

# --- the actual break: the audit below flags it; fix it by dropping the "()" ---
old = '    echo         看 main' + chr(92) + 'audio' + chr(92) + 'audio_codec.cc 的 Start() 与 config.h 的 DOLL_AUDIO_VOLUME_TAG 是否还在'
new = '    echo         看 main' + chr(92) + 'audio' + chr(92) + 'audio_codec.cc 的 Start 函数与 config.h 的 DOLL_AUDIO_VOLUME_TAG 是否还在'
assert t.count(old) == 1, t.count(old)
t = t.replace(old, new)

# --- audit: any unbalanced/unescaped paren on an echo line inside a paren block ---
lines = t.split(chr(13) + chr(10))
bad = []
for i, l in enumerate(lines, 1):
    s = l
    if s.strip().startswith('echo') and ('(' in s or ')' in s):
        # escaped forms ^( ^) are legal; strip them before looking for raw parens
        stripped = s.replace('^(', '').replace('^)', '')
        if '(' in stripped or ')' in stripped:
            bad.append((i, l))
print('audit: echo lines with RAW parens =', len(bad))
for i, l in bad:
    print('  ', i, l)

open(p, 'wb').write(t.encode('gbk'))
print('fixed line; file rewritten')
