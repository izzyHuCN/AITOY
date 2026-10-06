# -*- coding: utf-8 -*-
"""AITOY 本地联调小工具：登录智控台拿 token（SM2 + 图形验证码）。

⚠️ 临时脚本，放在 _tmp（不进仓库、不进任何交接文档）。密码从命令行参数传，不落盘。

用法:
  python dev_login.py captcha
      → 拉验证码图存 C:/AITOY/_tmp/captcha.png（+ uuid 存 captcha_uuid.txt）
  python dev_login.py login <uuid> <code> <username> <password>
      → SM2 加密登录（04 前缀 + C1C3C2，与 App 的 api_client.login 同款约定）
      → token 存 C:/AITOY/_tmp/token.txt

对齐事实（2026-09-30 真机联调 + App 源码）：
  - 明文 = 验证码 + 密码（拼接）
  - password 字段 = "04" + SM2(C1C3C2)
  - body = { username, password, captchaId }
"""
import json
import sys
import uuid as uuidlib

import requests
from gmssl import sm2
from PIL import Image

BASE = 'http://127.0.0.1:8002/xiaozhi'
TMP = 'C:/AITOY/_tmp'


def cmd_captcha():
    u = str(uuidlib.uuid4())
    r = requests.get(f'{BASE}/user/captcha', params={'uuid': u}, timeout=15)
    r.raise_for_status()
    gif_path = f'{TMP}/captcha.gif'
    png_path = f'{TMP}/captcha.png'
    with open(gif_path, 'wb') as f:
        f.write(r.content)
    Image.open(gif_path).convert('RGB').save(png_path)
    with open(f'{TMP}/captcha_uuid.txt', 'w') as f:
        f.write(u)
    print('uuid:', u)
    print('png:', png_path, 'raw bytes:', len(r.content))


def cmd_login(u, code, username, password):
    cfg = requests.get(f'{BASE}/user/pub-config', timeout=15).json()
    pk = cfg['data']['sm2PublicKey']
    pk_clean = pk[2:] if pk.lower().startswith('04') else pk
    # gmssl 3.2：mode 是构造参数（1=C1C3C2）；encrypt 只吃 data、返回 bytes、**不带 04 前缀**
    crypt = sm2.CryptSM2(private_key='', public_key=pk_clean, mode=1)
    plain = (code + password).encode('utf-8')
    enc_bytes = crypt.encrypt(plain)
    enc = enc_bytes.hex() if isinstance(enc_bytes, (bytes, bytearray)) else str(enc_bytes)

    # 期望 C1C3C2：x+y(128) + c3(64) + c2(2n)；「04 前缀」按长度判断后补齐
    base_len = 128 + 64 + len(plain) * 2
    if len(enc) == base_len:
        ct = '04' + enc
    elif len(enc) == base_len + 2:
        ct = enc
    else:
        print(f'WARN: 密文长度 {len(enc)} 意外（期望 {base_len} 或 {base_len + 2}），按前缀猜')
        ct = enc if enc.lower().startswith('04') else '04' + enc

    r = requests.post(
        f'{BASE}/user/login',
        json={'username': username, 'password': ct, 'captchaId': u},
        timeout=15,
    )
    j = r.json()
    print(json.dumps(j, ensure_ascii=False)[:500])
    token = (j.get('data') or {}).get('token') or j.get('token')
    if token:
        with open(f'{TMP}/token.txt', 'w') as f:
            f.write(token)
        print('TOKEN SAVED, length =', len(token))


if __name__ == '__main__':
    cmd = sys.argv[1] if len(sys.argv) > 1 else ''
    if cmd == 'captcha':
        cmd_captcha()
    elif cmd == 'login':
        cmd_login(sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5])
    else:
        print(__doc__)
