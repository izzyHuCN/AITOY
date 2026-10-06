#!/usr/bin/env python3
"""原文件token指纹验证。只做明确允许的接口/打印/旧会话字段转换，不放宽运动表达式。"""
from pathlib import Path
import re,json,hashlib
ROOT=Path(__file__).resolve().parent.parent
DATA=json.loads((ROOT/'tests/motion_fingerprints.json').read_text())
def masked(s):
 return re.sub(r'//[^\n]*|/\*.*?\*/|"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'',lambda m:''.join('\n' if c=='\n' else ' ' for c in m[0]),s,flags=re.S)
def tokens(code):
 code=code.replace("ActionPolicy::HOLD_MID_PWM","120").replace("ActionPolicy::HOLD_LOW_PWM","60")
 code=re.sub(r'//[^\n]*|/\*.*?\*/','',code,flags=re.S).replace('Serial.','Console.')
 code=re.sub(r'\b(?:actionAfterResetRequested|walkAfterResetRequested|turnAfterResetRequested|userSessionActive|holdBrakeDuringWindow)\s*=\s*(?:false|true);','',code)
 code=re.sub(r'digitalWrite\(SLEEP_PIN,\s*HIGH\);\s*delay\(2\);','hw.motor.wake();',code)
 code=re.sub(r'digitalWrite\(SLEEP_PIN,\s*HIGH\);','hw.motor.wake();',code)
 raw=re.findall(r'"(?:\\.|[^"\\])*"|\w+|[^\s]',code)
 out=[]
 for token in raw:
  if token.startswith('"') and out and out[-1].startswith('"'):out[-1]=out[-1][:-1]+token[1:]
  else:out.append(token)
 return out
def function(code,name):
 mask=masked(code)
 match=re.search(r'^[ \t]*(?:(?:static|inline)[ \t]+)?[\w][\w:*&<> \t]*?[ \t*]'+re.escape(name)+r'[ \t]*\([^;{}]*\)[ \t\r\n]*\{',mask,re.M)
 assert match, name+' missing'
 i=mask.index('{',match.start());depth=1;i+=1
 while depth:
  if mask[i]=='{':depth+=1
  elif mask[i]=='}':depth-=1
  i+=1
 return code[match.start():i]
policy=(ROOT/"src/app/ActionPolicy.h").read_text()
assert re.search(r"HOLD_MID_PWM\s*=\s*120",policy) and re.search(r"HOLD_LOW_PWM\s*=\s*60",policy)
for item in DATA['functions']:
 code=(ROOT/item['file']).read_text();digest=hashlib.sha256(json.dumps(tokens(function(code,item['function'])),ensure_ascii=False).encode()).hexdigest()
 assert digest==item['token_sha256'],item['file']+':'+item['function']+' differs from original'
for item in DATA['declarations']:
 code=(ROOT/item['file']).read_text();pattern=r'(?:const )?[\w:*<>]+\s+'+re.escape(item['name'])+r'\s*(?:\[[^=;]*\])?\s*=\s*(?:\{[^;]*\}|[^;]*);'
 assert any(tokens(m.group())==item['tokens'] for m in re.finditer(pattern,code)),item['file']+':'+item['name']+' default changed'
for path in (ROOT/'src/actions').glob('*.h'):
 code=masked(path.read_text())
 for forbidden in ('beginReset','startHoming','startCenterHold','analogRead','digitalWrite','ledcWrite','delay'):
  assert not re.search(r'\b'+forbidden+r'\s*\(',code),str(path)+': '+forbidden
assert 'if (!s.motionAllowed' in (ROOT/'src/hardware/AdcRingFilter.h').read_text()
print(f"PASS: {len(DATA['functions'])} original action functions, {len(DATA['declarations'])} retained field defaults, no duplicate homing/GPIO/ADC/delay in actions")
