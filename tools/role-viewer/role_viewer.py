"""Local authenticated viewer; role text stays in memory, not in files/logs."""
import argparse,json,secrets,shlex,subprocess,threading,time,webbrowser
from http.server import ThreadingHTTPServer,BaseHTTPRequestHandler
from pathlib import Path
from urllib.parse import parse_qs,urlsplit

REMOTE='/home/ecs-user/aitoy-role-viewer/20261018/roles_reader.py'
ROOT=Path(__file__).resolve().parent
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--host',default='aitoy')
parser.add_argument('--identity')
parser.add_argument('--port',type=int,default=18012)
parser.add_argument('--no-browser',action='store_true')
args=parser.parse_args()
token=secrets.token_urlsafe(32)
ssh=['ssh','-T','-o','BatchMode=yes','-o','ConnectTimeout=8','-o','LogLevel=ERROR']
if args.identity:ssh+=['-i',args.identity]
ssh+=[args.host]
cache_lock=threading.Lock()
cache={'time':0,'result':None}

def cloud(operation,role=None):
    command='python3 '+shlex.quote(REMOTE)+' '+operation
    if role:command+=' --id '+shlex.quote(role)
    run=subprocess.run(ssh+[command],capture_output=True,text=True,encoding='utf-8',
        timeout=20,creationflags=subprocess.CREATE_NO_WINDOW if hasattr(subprocess,'CREATE_NO_WINDOW') else 0)
    if run.returncode:raise RuntimeError('SSH或云端只读查询失败，请检查 ssh aitoy 是否能免交互登录')
    data=json.loads(run.stdout)
    if not data.get('ok'):raise RuntimeError('云端查询失败')
    return data['result']

class Handler(BaseHTTPRequestHandler):
    def log_message(self,*unused):pass
    def reply(self,status,data,kind='application/json; charset=utf-8'):
        if isinstance(data,dict):data=json.dumps(data,ensure_ascii=False).encode('utf-8')
        self.send_response(status)
        self.send_header('Content-Type',kind)
        self.send_header('Cache-Control','no-store')
        self.send_header('X-Content-Type-Options','nosniff')
        self.send_header('Referrer-Policy','no-referrer')
        self.send_header('Content-Security-Policy',"default-src 'self'; script-src 'self'; style-src 'self'; connect-src 'self'; frame-ancestors 'none'")
        self.send_header('Content-Length',str(len(data)))
        self.end_headers();self.wfile.write(data)
    def do_GET(self):
        url=urlsplit(self.path)
        assets={'/':('index.html','text/html; charset=utf-8'),'/app.js':('app.js','text/javascript; charset=utf-8'),'/style.css':('style.css','text/css; charset=utf-8')}
        if url.path in assets:
            name,kind=assets[url.path];self.reply(200,(ROOT/name).read_bytes(),kind);return
        if self.headers.get('Authorization')!='Bearer '+token:
            self.reply(401,{'error':'请通过启动脚本打开页面，以建立本机会话'});return
        try:
            if url.path=='/api/roles':
                with cache_lock:
                    if time.monotonic()-cache['time']>30:
                        cache['result']=cloud('list');cache['time']=time.monotonic()
                    data=cache['result']
                self.reply(200,{'roles':data});return
            if url.path=='/api/role':
                role=parse_qs(url.query).get('id',[''])[0]
                import re
                if not re.fullmatch(r'[A-Za-z0-9_-]{1,32}',role):
                    self.reply(400,{'error':'无效角色ID'});return
                result=cloud('role',role)
                self.reply(200 if result else 404,{'role':result});return
            self.reply(404,{'error':'不存在的接口'})
        except (RuntimeError,ValueError,subprocess.TimeoutExpired):
            self.reply(502,{'error':'云端读取失败，请检查SSH连接；没有修改任何配置'})
    def do_POST(self):self.reply(405,{'error':'此入口仅支持查看'})
    do_PUT=do_POST
    do_DELETE=do_POST
    do_PATCH=do_POST

server=ThreadingHTTPServer(('127.0.0.1',args.port),Handler)
url=f'http://127.0.0.1:{server.server_port}/#access_token={token}'
if args.no_browser:
    # A private automation harness may fetch the capability via an inherited pipe.
    import os
    fd=os.environ.get('AITOY_VIEWER_TEST_FD')
    if fd:
        with open(fd,'w',encoding='utf-8') as out:json.dump({'url':url,'token':token},out)
else:
    webbrowser.open(url)
print(f'角色查看器已启动：http://127.0.0.1:{server.server_port}/ （请使用自动打开的页面）',flush=True)
print('只读；不修改角色、设备绑定或记忆。保留本窗口，Ctrl+C关闭。',flush=True)
try:server.serve_forever()
except KeyboardInterrupt:pass
finally:server.server_close()
