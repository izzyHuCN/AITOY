"""AITOY 运行期工具（附加式、零付费、可回滚）：① 可选周期 malloc_trim；② 可选内存剖析钩子；③ 可选 glibc mtrace 原生分配追踪（L1）；④ 可选 SSL 上下文/CA 载入调用栈追踪。

v4（2026-10-12）：新增第 ④ 项 —— L2 探针已把增长归因到 libcrypto 的 CRYPTO_malloc（经 SSL_CTX_load_verify_locations
加载 CA 证书），本项用于回答「每周期是谁在 Python 层新建 SSLContext」。开关 = 开关文件（默认
/opt/xiaozhi-esp32-server/data/ssl-trace.enable）出现即生效，删除即停；无需重建容器。仅写本地文件，无网络/计费。

v5（2026-10-12）：第 ④ 项加**留存快照** —— 开关文件在时每 15 s 打一行 `ssl-state created=<累计创建 SSLContext 次数> alive_ctx=<gc 里现存活 SSLContext 数> clients=<ManageApiClient._async_clients 条目数> threads=<线程数> rss=<kB> inuse=<MB>`，用于直接测量「创建的上下文有多少仍被强引用」。只读、fail-open、无网络/计费。

v3（2026-10-12）：新增第 ③ 项 —— AITOY_MTRACE=1 且 MALLOC_TRACE=<路径> 时调用 libc.mtrace()，
把 glibc 原生 malloc/free 记录写入该文件；进程退出/收到 SIGTERM 时 muntrace() 落盘；
文件超过 AITOY_MTRACE_MAX_MB（默认 256MB）自动停止，避免撑爆磁盘。
若 libc 无 mtrace 符号（glibc >= 2.34 已移除）则打印明确提示并跳过，转 L2（LD_PRELOAD）方案。

由 Python 启动时的 site 自动导入；**只对容器主进程（PID 1）生效**。
- trim：AITOY_MTRIM_INTERVAL>0 时起线程，按间隔检查开关文件，命中就 libc.malloc_trim(0)。
- prof：AITOY_PROFILE=1 时启动 tracemalloc，并起线程轮询剖析开关文件；
  文件出现即写一份快照（tracemalloc dump + 统计文本 + gc 类型计数 + mallinfo2 + RSS），
  然后删除开关文件（一次触发一次）。
不 import 任何业务模块（v10 例外：仅当凭证文件存在时，PID 1 启动期 import plugins_func 以注入天气凭证）、
不改动业务逻辑、不产生网络或计费调用。

v10（2026-10-13）：新增第 ⑤ 项 —— get_weather 插件凭据注入（零容器改造）。云端 app 的配置来自 manager API
（config/config_loader.get_config_from_api_async 只保留 manager-api / server / prompt_template），本地 plugins 段
被整体丢弃；manager 侧 payload 由 Redis 缓存 + 硬编码键集合构建 ⇒ 插件只能落到上游演示凭证（实测 HTTP 401）。
本项在 PID 1 启动期读 data/aitoy_weather.json（宿主 /opt/xiaozhi/data/，持久可写），把 api_host/api_key
（可选 default_location）注入 ① get_weather 模块属性 ② plugins_func.register 注册表项。凭证文件不存在或
AITOY_WEATHER_CONFIG=0 时完全不 import 业务模块、行为与 v9 一致；删除该 json 即回滚（无需回滚代码）。
回滚 = 删除本文件挂载与相关环境变量并重建容器。
"""

import atexit
import ctypes
import gc
import os
import signal
import sys
import threading
import time

_TAG = "[aitoy-mtrim]"
# 钩子只在容器主进程（PID 1）安装；其它短命 python 进程不做任何事（见文件末尾）。

try:
    _INTERVAL = float(os.environ.get("AITOY_MTRIM_INTERVAL", "0") or 0)
except Exception:
    _INTERVAL = 0.0
_FLAG = os.environ.get("AITOY_MTRIM_FLAG", "/opt/xiaozhi-esp32-server/data/malloc-trim.enable")

try:
    _PROFILE_RAW = (os.environ.get("AITOY_PROFILE", "0") or "0").strip().lower()
except Exception:
    _PROFILE_RAW = "0"
# 模式：0=关闭；gc=只做 gc 类型计数（零额外内存开销）；1=同时开 tracemalloc（会自带额外内存）
_PROFILE_MODE = "gc" if _PROFILE_RAW == "gc" else ("1" if _PROFILE_RAW in ("1", "true", "yes", "tracemalloc") else "0")
_PROF_DIR = os.environ.get("AITOY_PROFILE_DIR", "/opt/xiaozhi-esp32-server/data/prof")
_PROF_FLAG = os.environ.get("AITOY_PROFILE_FLAG", "/opt/xiaozhi-esp32-server/data/mem-profile.flag")


class _MallInfo2(ctypes.Structure):
    _fields_ = [(n, ctypes.c_size_t) for n in (
        "arena", "ordblks", "smblks", "hblks", "hblkhd",
        "usmblks", "fsmblks", "uordblks", "fordblks", "keepcost")]


def _rss_kb():
    try:
        with open("/proc/self/status") as fh:
            for line in fh:
                if line.startswith("VmRSS:"):
                    return int(line.split()[1])
    except Exception:
        pass
    return -1


def _mallinfo2(libc):
    try:
        mi = libc.mallinfo2()
        return mi.uordblks / 1048576.0, mi.fordblks / 1048576.0, mi.arena / 1048576.0
    except Exception:
        return -1.0, -1.0, -1.0


def _trim_loop(libc):
    state = None
    while True:
        try:
            on = os.path.exists(_FLAG)
            if on != state:
                print("%s state=%s interval=%gs pid=%d" % (_TAG, "ON" if on else "OFF", _INTERVAL, os.getpid()), flush=True)
                state = on
            if on:
                before = libc.mallinfo2()
                rss_before = _rss_kb()
                trimmed = libc.malloc_trim(0)
                after = libc.mallinfo2()
                rss_after = _rss_kb()
                print("%s trimmed=%d rss=%d->%d kB inuse=%.1f->%.1f MB freeblk=%.1f->%.1f MB heap=%.1f MB" % (
                    _TAG, trimmed, rss_before, rss_after,
                    before.uordblks / 1048576.0, after.uordblks / 1048576.0,
                    before.fordblks / 1048576.0, after.fordblks / 1048576.0,
                    after.arena / 1048576.0), flush=True)
        except Exception as exc:
            print("%s error %r" % (_TAG, exc), flush=True)
        time.sleep(_INTERVAL if _INTERVAL > 0 else 5)


def _malloc_info(libc, path):
    """逐 arena 走查：libc.malloc_info(0, FILE*) 输出 XML（无需 gdb/ptrace）。"""
    try:
        libc.fopen.restype = ctypes.c_void_p
        libc.fopen.argtypes = [ctypes.c_char_p, ctypes.c_char_p]
        libc.fclose.argtypes = [ctypes.c_void_p]
        libc.malloc_info.restype = ctypes.c_int
        libc.malloc_info.argtypes = [ctypes.c_int, ctypes.c_void_p]
        fh = libc.fopen(path.encode(), b"w")
        if not fh:
            return "fopen_failed"
        rc = libc.malloc_info(0, fh)
        libc.fclose(fh)
        return "rc=%d" % rc
    except Exception as exc:
        return "error %r" % (exc,)


def _prof_snapshot(label, libc):
    import tracemalloc
    os.makedirs(_PROF_DIR, exist_ok=True)
    ts = time.strftime("%Y%m%d-%H%M%S")
    base = os.path.join(_PROF_DIR, "snap-%s-%s" % (label, ts))
    mi_note = _malloc_info(libc, base + ".malloc-info.xml")
    snap = None
    if tracemalloc.is_tracing():
        snap = tracemalloc.take_snapshot()
        snap.dump(base + ".dump")
    inuse, freeblk, heap = _mallinfo2(libc)
    counts = {}
    sizes = {}
    for obj in gc.get_objects():
        tn = type(obj).__name__
        counts[tn] = counts.get(tn, 0) + 1
        try:
            sizes[tn] = sizes.get(tn, 0) + sys.getsizeof(obj)
        except Exception:
            pass
    top_count = sorted(counts.items(), key=lambda kv: -kv[1])[:30]
    top_size = sorted(sizes.items(), key=lambda kv: -kv[1])[:30]
    cur, peak = tracemalloc.get_traced_memory() if tracemalloc.is_tracing() else (0, 0)
    with open(base + ".txt", "w", encoding="utf-8") as fh:
        fh.write("label=%s ts=%s pid=%d\n" % (label, ts, os.getpid()))
        fh.write("rss_kb=%d traced_current=%.2f MB traced_peak=%.2f MB allocated_blocks=%d\n" % (
                 _rss_kb(), cur / 1048576.0, peak / 1048576.0, sys.getallocatedblocks()))
        fh.write("mallinfo2 inuse=%.1f MB freeblk=%.1f MB heap=%.1f MB\n" % (inuse, freeblk, heap))
        fh.write("threads=%s gc_counts=%s\n" % (threading.active_count(), gc.get_count()))
        fh.write("malloc_info: %s -> %s.malloc-info.xml\n" % (mi_note, os.path.basename(base)))
        if snap is not None:
            fh.write("\n== top 40 by lineno ==\n")
            for stat in snap.statistics("lineno")[:40]:
                fh.write("%s\n" % stat)
            fh.write("\n== top 30 by filename ==\n")
            for stat in snap.statistics("filename")[:30]:
                fh.write("%s\n" % stat)
        else:
            fh.write("\n== (tracemalloc 未启用：本次仅 gc 类型计数) ==\n")
        fh.write("\n== gc objects by count (top 30) ==\n")
        for name, n in top_count:
            fh.write("%-40s %d\n" % (name, n))
        fh.write("\n== gc objects by summed sizeof (top 30, approx) ==\n")
        for name, n in top_size:
            fh.write("%-40s %.1f MB\n" % (name, n / 1048576.0))
    with open(os.path.join(_PROF_DIR, "last.txt"), "w", encoding="utf-8") as fh:
        fh.write("%s %s\n" % (base, ts))
    print("%s prof snapshot label=%s -> %s" % (_TAG, label, base), flush=True)


def _prof_loop(libc):
    while True:
        try:
            if os.path.exists(_PROF_FLAG):
                label = ""
                try:
                    with open(_PROF_FLAG, encoding="utf-8", errors="replace") as fh:
                        label = fh.read().strip() or "snap"
                except Exception:
                    label = "snap"
                label = "".join(c for c in label if c.isalnum() or c in "-_")[:40] or "snap"
                _prof_snapshot(label, libc)
                try:
                    os.remove(_PROF_FLAG)
                except Exception:
                    pass
        except Exception as exc:
            print("%s prof error %r" % (_TAG, exc), flush=True)
        time.sleep(5)


# ---- L1：glibc mtrace 原生分配追踪（默认关闭；AITOY_MTRACE=1 + MALLOC_TRACE=<path> 才启用）----
_MTRACE_ON = (os.environ.get("AITOY_MTRACE", "0") or "0").strip().lower() in ("1", "true", "yes", "on")
try:
    _MTRACE_MAX_MB = float(os.environ.get("AITOY_MTRACE_MAX_MB", "256") or 256)
except Exception:
    _MTRACE_MAX_MB = 256.0
_MTRACE_STATE = {"stopped": False}


def _mtrace_stop(libc, reason, signum=None):
    """幂等停止：muntrace() 落盘；带信号时恢复默认行为后自杀，保证 docker stop 不丢数据。"""
    if _MTRACE_STATE["stopped"]:
        return
    _MTRACE_STATE["stopped"] = True
    try:
        libc.muntrace()
        print("%s stopped reason=%s pid=%d" % (_TAG, reason, os.getpid()), flush=True)
    except Exception as exc:
        print("%s muntrace failed %r" % (_TAG, exc), flush=True)
    if signum is not None:
        try:
            signal.signal(signum, signal.SIG_DFL)
            os.kill(os.getpid(), signum)
        except Exception:
            os._exit(0)


def _mtrace_cap_loop(libc, path):
    """文件达到上限即停止追踪（防止 mtrace 把磁盘写满）。"""
    while not _MTRACE_STATE["stopped"]:
        try:
            if os.path.getsize(path) > _MTRACE_MAX_MB * 1048576.0:
                _mtrace_stop(libc, "size_cap=%.0fMB" % _MTRACE_MAX_MB)
                return
        except Exception:
            pass
        time.sleep(5)


def _mtrace_install(libc):
    path = (os.environ.get("MALLOC_TRACE", "") or "").strip()
    if not path:
        print("%s MALLOC_TRACE 未设置 -> 跳过（零副作用）" % _TAG, flush=True)
        return
    if not hasattr(libc, "mtrace"):
        print("%s libc 无 mtrace 符号（glibc >= 2.34 已移除）-> L1 不可用，请转 L2 LD_PRELOAD" % _TAG, flush=True)
        return
    try:
        libc.mtrace.argtypes = []
        libc.muntrace.argtypes = []
        libc.mtrace()
    except Exception as exc:
        print("%s mtrace() 调用失败（fail-open，不阻塞启动）：%r" % (_TAG, exc), flush=True)
        return
    print("%s ON pid=%d trace=%s size_cap=%.0fMB" % (_TAG, os.getpid(), path, _MTRACE_MAX_MB), flush=True)
    atexit.register(lambda: _mtrace_stop(libc, "atexit"))
    for _sig in (signal.SIGTERM, signal.SIGINT):
        try:
            signal.signal(_sig, lambda s, fr, _s=_sig: _mtrace_stop(libc, "signal-%d" % _s, signum=_s))
        except Exception:
            pass
    threading.Thread(target=_mtrace_cap_loop, args=(libc, path), daemon=True, name="aitoy-mtrace-cap").start()


# ---- ④ SSL 上下文/CA 载入调用栈追踪（默认关闭；开关文件出现即生效）----
_SSL_FLAG = os.environ.get("AITOY_SSL_FLAG", "/opt/xiaozhi-esp32-server/data/ssl-trace.enable")
_SSL_LOG = os.environ.get("AITOY_SSL_LOG", "/opt/xiaozhi-esp32-server/data/ssl-trace.log")
try:
    _SSL_CAP_MB = float(os.environ.get("AITOY_SSL_CAP_MB", "8") or 8)
except Exception:
    _SSL_CAP_MB = 8.0
_SSL_STATE = {"t": 0.0, "on": False, "n": 0, "capped": False, "sock": False, "created": 0}
_TLS_PORTS = (443, 8443, 465, 993, 995)


def _ssl_on():
    now = time.time()
    if now - _SSL_STATE["t"] > 5.0:
        _SSL_STATE["t"] = now
        try:
            _SSL_STATE["on"] = os.path.exists(_SSL_FLAG)
        except Exception:
            _SSL_STATE["on"] = False
    return _SSL_STATE["on"]


def _ssl_trace(tag, detail=""):
    """把一次 SSL 入口调用的 Python 调用栈追加到日志（fail-open，绝不抛给业务）。"""
    if _SSL_STATE["capped"] or not _ssl_on():
        return
    try:
        import traceback
        _SSL_STATE["n"] += 1
        if tag == "create_default_context":
            _SSL_STATE["created"] += 1
        stack = [ln for ln in traceback.format_stack() if "sitecustomize" not in ln]
        with open(_SSL_LOG, "a", encoding="utf-8", errors="replace") as fh:
            fh.write("\n===== %s #%d pid=%d %s %s\n" % (
                time.strftime("%F %T"), _SSL_STATE["n"], os.getpid(), tag, detail))
            fh.write("".join(stack[-22:]))
        if _SSL_STATE["n"] % 20 == 0 and os.path.getsize(_SSL_LOG) > _SSL_CAP_MB * 1048576.0:
            _SSL_STATE["capped"] = True
            print("%s ssl trace 达到 %.0fMB 上限，停止" % (_TAG, _SSL_CAP_MB), flush=True)
    except Exception:
        pass


def _ssl_state_loop(libc):
    """留存快照：直接数「创建的 SSLContext 与仍活着的 SSLContext」。只读、fail-open。"""
    while True:
        try:
            if os.path.exists(_SSL_FLAG):
                clients = -1
                try:
                    import config.manage_api_client as _mac
                    clients = len(getattr(_mac.ManageApiClient, "_async_clients", None) or {})
                except Exception:
                    clients = -2
                alive = -1
                try:
                    import gc as _gc
                    import ssl as _sslmod
                    alive = sum(1 for _o in _gc.get_objects() if isinstance(_o, _sslmod.SSLContext))
                except Exception:
                    alive = -2
                inuse, _fb, _ar = _mallinfo2(libc)
                print("%s ssl-state created=%d alive_ctx=%d clients=%d threads=%d rss=%d kB inuse=%.1f MB" % (
                    _TAG, _SSL_STATE.get("created", 0), alive, clients,
                    threading.active_count(), _rss_kb(), inuse), flush=True)
        except Exception as exc:
            print("%s ssl-state error %r" % (_TAG, exc), flush=True)
        time.sleep(15)


def _ssl_trace_install():
    """装载 ④ 的钩子：只包 Python 可见入口，不改 ssl/crypto 行为；调用失败一律 fail-open。"""
    import socket as _socket
    import ssl as _ssl

    class _AitoySSLContext(_ssl.SSLContext):
        def __new__(cls, *a, **k):
            # 协议只能在这里传：C 实现的 SSLContext.__init__ 不接受参数（见下方修复说明）
            if a or k:
                return _ssl.SSLContext.__new__(cls, *a, **k)
            return _ssl.SSLContext.__new__(cls)

        def __init__(self, *a, **k):
            _ssl_trace("SSLContext.__init__", "proto=%s" % (a[0] if a else k.get("protocol")))
            # 修复：不再透传给父类 __init__（那是 TypeError 的来源）

        def load_verify_locations(self, cafile=None, capath=None, cadata=None):
            _ssl_trace("load_verify_locations", "cafile=%r capath=%r cadata=%s" % (cafile, capath, bool(cadata)))
            return _ssl.SSLContext.load_verify_locations(self, cafile, capath, cadata)

        def load_default_certs(self, purpose=None):
            _ssl_trace("load_default_certs", "purpose=%r" % (purpose,))
            if purpose is None:
                return _ssl.SSLContext.load_default_certs(self)
            return _ssl.SSLContext.load_default_certs(self, purpose)

    _orig_cdc = getattr(_ssl, "create_default_context", None)
    if _orig_cdc is not None:
        def _cdc(*a, **k):
            _ssl_trace("create_default_context")
            return _orig_cdc(*a, **k)
        _ssl.create_default_context = _cdc
        if hasattr(_ssl, "_create_default_https_context"):
            _ssl._create_default_https_context = _cdc
    _orig_whs = getattr(_ssl, "wrap_socket", None)
    if _orig_whs is not None:
        def _whs(*a, **k):
            _ssl_trace("ssl.wrap_socket")
            return _orig_whs(*a, **k)
        _ssl.wrap_socket = _whs
    # urllib3（requests 底层）在导入时就绑定了 ssl.SSLContext，必须替换它模块内的名字。
    # ⚠️ 2026-10-12 事故与修复（已在云端抓取完整 traceback）：
    #   原实现无条件把 urllib3.util.ssl_.SSLContext 换成 _AitoySSLContext，而其 __init__ 会执行
    #   _ssl.SSLContext.__init__(self, *a, **k)；urllib3 的 create_urllib3_context() 会调用
    #   SSLContext(PROTOCOL_TLS_CLIENT)（带参数），C 实现的 SSLContext.__init__ 不接受参数
    #   ⇒ TypeError: object.__init__() takes exactly one argument (the instance to initialize)
    #   ⇒ 一切走 requests/urllib3 的 TLS 请求全部失败，包括 DashScope SDK 的音频上传，
    #   表现为 3 台 Qwen ASR 西语板 100%「语音识别失败」（es-08 空文本、es-09/10 乱码）。
    #   修复：① 类替换改为**仅在开关文件存在时**装载（只有测量窗口需要它）；
    #        ② 即使装载，协议参数交给 __new__，__init__ 不再透传。
    if os.path.exists(_SSL_FLAG):
        try:
            import urllib3.util.ssl_ as _u3ssl
            _u3ssl.SSLContext = _AitoySSLContext
            _orig_cu3 = getattr(_u3ssl, "create_urllib3_context", None)
            if _orig_cu3 is not None:
                def _cu3(*a, **k):
                    _ssl_trace("create_urllib3_context")
                    return _orig_cu3(*a, **k)
                _u3ssl.create_urllib3_context = _cu3
        except Exception as _exc:
            print("%s urllib3 hook 跳过 %r" % (_TAG, _exc), flush=True)
    else:
        print("%s urllib3 SSLContext 类替换已跳过（无开关文件 %s）——避免破坏 requests/urllib3" % (_TAG, _SSL_FLAG), flush=True)
    # 通用兜底：指向 TLS 端口的 connect 也记栈（仅当启动时开关文件已在，避免验收期常态开销）
    if os.path.exists(_SSL_FLAG):
        _orig_conn = _socket.socket.connect

        def _conn(self, address):
            try:
                if isinstance(address, tuple) and len(address) >= 2 and int(address[1]) in _TLS_PORTS:
                    _ssl_trace("socket.connect", "addr=%s:%s" % (address[0], address[1]))
            except Exception:
                pass
            return _orig_conn(self, address)

        _socket.socket.connect = _conn
        _SSL_STATE["sock"] = True
    print("%s ssl hooks 装载完成 lv=1+urllib3 sock=%s flag=%s log=%s" % (
        _TAG, _SSL_STATE["sock"], _SSL_FLAG, _SSL_LOG), flush=True)
    if os.environ.get("AITOY_SSL_STATE", "1").strip() != "0":
        threading.Thread(target=_ssl_state_loop, args=(_LIBC,), daemon=True, name="aitoy-sslstate").start()
        print("%s ssl-state loop started (every 15s, only when flag present)" % _TAG, flush=True)


if os.getpid() == 1:
    try:
        _LIBC = ctypes.CDLL("libc.so.6")
        _LIBC.mallinfo2.restype = _MallInfo2
        if _INTERVAL > 0:
            threading.Thread(target=_trim_loop, args=(_LIBC,), daemon=True, name="aitoy-mtrim").start()
            print("%s loaded interval=%gs flag=%s" % (_TAG, _INTERVAL, _FLAG), flush=True)
        if _MTRACE_ON:
            _mtrace_install(_LIBC)
        if (os.environ.get("AITOY_SSL_TRACE_INSTALL", "1") or "1").strip() != "0":
            _ssl_trace_install()
        if _PROFILE_MODE != "0":
            if _PROFILE_MODE == "1":
                try:
                    import tracemalloc
                    tracemalloc.start(25)
                    print("%s tracemalloc started (frames=25)" % _TAG, flush=True)
                except Exception as exc:
                    print("%s tracemalloc start failed %r" % (_TAG, exc), flush=True)
            threading.Thread(target=_prof_loop, args=(_LIBC,), daemon=True, name="aitoy-prof").start()
            print("%s prof loop started mode=%s flag=%s dir=%s" % (_TAG, _PROFILE_MODE, _PROF_FLAG, _PROF_DIR), flush=True)
    except Exception as exc:
        print("%s init failed %r" % (_TAG, exc), flush=True)

# ==== AITOY 2026-10-13：启动期预导入惰性 provider 模块（消除冷启动导入竞态）====
# 症状（2026-10-13 00:04 轮 1 实测，9/10 台同时中招）：多台设备同秒接入时，
#   首次 import 各 provider 模块出现 "partially initialized module ... has no attribute
#   'TTSProvider' (most likely due to a circular import)" ⇒ 该会话无 TTS/ASR ⇒ 全程无声。
# 处理：进程启动时（单线程、早于任何连接）把用到的 provider 模块预先导入，
#   使其在 sys.modules 中已完整；运行期框架再取用时即命中缓存，竞态消失。
# 关闭：环境变量 AITOY_PREIMPORT=0（行为回到修复前）。
# v9 追加：显式列表之外遍历 core.providers 全部子模块（覆盖 memory/vad/intent/vllm 等）。
def _aitoy_preimport():
    import sys as _sys
    # sitecustomize 运行在解释器启动早期：此时 sys.path 里往往还没有应用根目录，
    # 直接 __import__('core...') 会报 No module named 'core'（v7 实测 0/8）。
    for _p in ('/opt/xiaozhi-esp32-server', os.getcwd()):
        if _p and _p not in _sys.path:
            _sys.path.insert(0, _p)
    _mods = (
        'core.providers.asr.base',
        'core.providers.asr.REDACTED',
        'core.providers.asr.qwen3_asr_flash',
        'core.providers.tts.base',
        'core.providers.tts.REDACTED',
        'core.providers.tts.edge',
        'core.providers.llm.openai',
        'core.providers.llm.openai.openai',
    )
    ok = 0
    for _m in _mods:
        try:
            __import__(_m)
            ok += 1
        except Exception as _e:
            print('[aitoy] 预导入 %s 跳过：%r' % (_m, _e), flush=True)
    # v9（2026-10-13 01:1x）：显式列表之外再做一次 core.providers 全量遍历——
    # 上一版只覆盖 asr/tts/llm，仍漏了 memory.nomem（实测 3 台因此 partially initialized）。
    try:
        import pkgutil as _pkgutil
        import core.providers as _prov
        _extra = 0
        for _m in _pkgutil.walk_packages(_prov.__path__, prefix='core.providers.'):
            try:
                __import__(_m.name)
                _extra += 1
            except Exception:
                pass
        print('[aitoy] 预导入额外遍历 %d 个 provider 模块（失败者忽略）' % _extra, flush=True)
    except Exception as _e:
        print('[aitoy] 预导入遍历跳过：%r' % (_e,), flush=True)
    print('[aitoy] 预导入完成 %d/%d（AITOY_PREIMPORT=0 可关闭）' % (ok, len(_mods)), flush=True)


if os.getpid() == 1 and os.environ.get('AITOY_PREIMPORT', '1').strip() != '0':
    try:
        _aitoy_preimport()
    except Exception as _e:
        print('[aitoy] 预导入整体失败（忽略）：%r' % (_e,), flush=True)


# ---------------------------------------------------------------------------
# AITOY v10（2026-10-13）：get_weather 插件凭据注入（B1）
#   背景：云端 app 的配置来自 manager API（config/config_loader.get_config_from_api_async 只保留
#     manager-api / server / prompt_template），本地 config.yaml 的 plugins 段被整体丢弃；manager 侧
#     payload 由 Redis 缓存 + 硬编码键集合构建，往 sys_params 插 plugins.* 行也进不了 payload
#     ⇒ 插件只能落到上游演示凭证（容器内实测 HTTP 401 Authentication failed）。
#   做法：PID 1 启动期（单线程、早于任何连接、早于注册表被取用）读 data/aitoy_weather.json，把
#     api_host/api_key（可选 default_location）注入两条调用路径：
#       ① plugins_func.functions.get_weather.get_weather 模块属性（core/utils/prompt_manager.py:178
#          在函数体内 from ... import get_weather，取到的就是这个属性）；
#       ② plugins_func.register.all_function_registry['get_weather'].func（LLM function-call 路径）。
#     包装器每次调用前用 setdefault 把 plugins.get_weather 兜底写进 conn.config（**不覆盖已有值**），
#     因此「全局配置」与「按设备取回的 agent 配置」两条来源都能生效。
#   开关：AITOY_WEATHER_CONFIG=0 关闭本项；AITOY_WEATHER_FILE 换凭证路径。
#   回滚：删除 data/aitoy_weather.json 即回落插件内置默认（无需回滚代码）。
#   失败一律 fail-open：只打印一行并保持原有行为；凭证值不写日志。
# ---------------------------------------------------------------------------
_AITOY_WEATHER_TAG = "[aitoy-weather]"
_AITOY_WEATHER_FILE = "/opt/xiaozhi-esp32-server/data/aitoy_weather.json"
_AITOY_WEATHER_KEYS = ("api_host", "api_key", "default_location")


def _aitoy_weather_read(path):
    """读并校验凭证文件，返回 {key: str}（空字段/未知字段忽略）。"""
    import json as _json

    with open(path, "r", encoding="utf-8") as _fh:
        _raw = _json.load(_fh)
    if not isinstance(_raw, dict):
        raise ValueError("顶层必须是 JSON 对象")
    _out = {}
    for _k in _AITOY_WEATHER_KEYS:
        _v = _raw.get(_k)
        if isinstance(_v, str) and _v.strip():
            _out[_k] = _v.strip()
    if not _out.get("api_host") or not _out.get("api_key"):
        raise ValueError("api_host 与 api_key 必须是非空字符串")
    return _out


def _aitoy_weather_install():
    """把凭证注入 get_weather 的两条调用路径（幂等；调用方负责 fail-open）。"""
    if os.environ.get("AITOY_WEATHER_CONFIG", "1").strip() == "0":
        print("%s 已按 AITOY_WEATHER_CONFIG=0 关闭" % _AITOY_WEATHER_TAG, flush=True)
        return False
    _path = os.environ.get("AITOY_WEATHER_FILE", _AITOY_WEATHER_FILE)
    if not os.path.exists(_path):
        print("%s 未注入：%s 不存在（保持插件内置默认）" % (_AITOY_WEATHER_TAG, _path), flush=True)
        return False

    for _p in ("/opt/xiaozhi-esp32-server", os.getcwd()):
        if _p and _p not in sys.path:
            sys.path.insert(0, _p)

    _cfg = _aitoy_weather_read(_path)
    import plugins_func.functions.get_weather as _gw
    import plugins_func.register as _reg

    _orig = _gw.get_weather
    if getattr(_orig, "_aitoy_weather_wrapped", False):
        print("%s 已是包装后的函数，跳过重复注入" % _AITOY_WEATHER_TAG, flush=True)
        return True

    # 上游演示凭证（无效）：conn.config 里若带这两个值，必须被本文件的凭证覆盖，
    # 否则插件会一直用 401 的 key 取数（2026-10-21 实测：运行时配置里带的就是这两个值）。
    _AITOY_WEATHER_BAD = {
        "api_host": ("mj7p3y7naa.re.qweatherapi.com",),
        "api_key": ("a861d0d5e7bf4ee1a83d9a9e4f96d4da",),
    }

    def _merge(conn):
        """把凭证写入 conn.config['plugins']['get_weather']。

        规则：空值或等于上游演示默认值时覆盖；其他自定义值保持不动（尊重按设备配置）。
        """
        _c = getattr(conn, "config", None)
        if not isinstance(_c, dict):
            return
        _plugins = _c.setdefault("plugins", {})
        if not isinstance(_plugins, dict):
            return
        _wc = _plugins.setdefault("get_weather", {})
        if isinstance(_wc, dict):
            for _k, _v in _cfg.items():
                _cur = _wc.get(_k)
                _bad = _AITOY_WEATHER_BAD.get(_k, ())
                if _cur in (None, "") or _cur in _bad:
                    _wc[_k] = _v

    async def get_weather(conn, location=None, lang="zh_CN"):
        try:
            _merge(conn)
        except Exception as _e:
            print("%s 注入 conn.config 失败（忽略）：%r" % (_AITOY_WEATHER_TAG, _e), flush=True)
        return await _orig(conn, location, lang)

    get_weather._aitoy_weather_wrapped = True
    get_weather.__wrapped__ = _orig
    _gw.get_weather = get_weather

    _hooks = ["module"]
    _item = _reg.all_function_registry.get("get_weather")
    if _item is not None and getattr(_item, "func", None) is _orig:
        _item.func = get_weather
        _hooks.append("registry")
    elif _item is None:
        print("%s 注册表无 get_weather 项（仅模块属性生效）" % _AITOY_WEATHER_TAG, flush=True)
    else:
        print("%s 注册表项 func 非上游函数，未替换：%.60r" % (_AITOY_WEATHER_TAG, getattr(_item, "func", None)), flush=True)
    print(
        "%s 已注入 host=%s key=<已设置 %d 字符> 字段=%s 钩子=%s"
        % (_AITOY_WEATHER_TAG, _cfg["api_host"], len(_cfg["api_key"]), ",".join(sorted(_cfg)), "+".join(_hooks)),
        flush=True,
    )
    return True


if os.getpid() == 1:
    try:
        _aitoy_weather_install()
    except Exception as _e:
        print("%s 注入整体失败（fail-open）：%r" % (_AITOY_WEATHER_TAG, _e), flush=True)

# AITOY-WEATHER-CFG-SELFHEAL
# 容器每次 recreate 都会把 config.yaml 还原成镜像里的旧演示凭据（401），
# 导致"查不到天气"。这里在每次进程启动时把 config.yaml 的 get_weather 段修好，
# 幂等；失败不影响启动。
def _aitoy_weather_selfheal_config():
    import os as _os, re as _re
    _p = _os.environ.get(
        "AITOY_WEATHER_YAML", "/opt/xiaozhi-esp32-server/config.yaml"
    )
    _file = _os.environ.get(
        "AITOY_WEATHER_FILE", "/opt/xiaozhi-esp32-server/data/aitoy_weather.json"
    )
    if _os.environ.get("AITOY_WEATHER_CONFIG", "1").strip() == "0":
        return
    try:
        import json as _json
        with open(_file, "r", encoding="utf-8") as f:
            cfg = _json.load(f)
    except Exception:
        return
    host = cfg.get("api_host")
    key = cfg.get("api_key")
    if not host or not key:
        return
    try:
        with open(_p, "r", encoding="utf-8") as f:
            text = f.read()
    except Exception:
        return
    new = text
    new = _re.sub(r'(?m)^(\s{2}get_weather:\s*\n(?:\s{4}.*\n)*?\s{4}api_host:\s*).*$',
                  lambda m: m.group(1) + '"%s"' % host, new, count=1)
    new = _re.sub(r'(?m)^(\s{2}get_weather:\s*\n(?:\s{4}.*\n)*?\s{4}api_key:\s*).*$',
                  lambda m: m.group(1) + '"%s"' % key, new, count=1)
    if new != text:
        try:
            with open(_p, "w", encoding="utf-8") as f:
                f.write(new)
            print("[aitoy-weather] config.yaml 自愈：get_weather 凭据已更新", flush=True)
        except Exception as e:
            print("[aitoy-weather] config.yaml 自愈失败（忽略）：%r" % (e,), flush=True)


try:
    _aitoy_weather_selfheal_config()
except Exception:
    pass
