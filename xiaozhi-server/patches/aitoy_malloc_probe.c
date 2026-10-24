/* aitoy_malloc_probe.c —— AITOY L2 原生分配采样钩子（LD_PRELOAD，fail-open，零外部依赖）
 *
 * 目的：把「原生侧 ≈3.5 MB/cycle 的未释放增长」定位到具体库/调用栈（L1 mtrace 只能给量级）。
 * 机制：拦截 malloc/free/calloc/realloc，按 1/N 采样捕获 backtrace()，按「调用栈」聚合
 *       未释放字节/块数；收到 SIGUSR2 或 SIGTERM、或进程正常退出时把结果写到 OUT（纯 write()，不调用 malloc）。
 * 用法：LD_PRELOAD=/path/libaitoy_malloc_probe.so
 *       AITOY_MALLOC_PROBE=1              # 总开关（不设则完全透传，零副作用）
 *       AITOY_MALLOC_PROBE_INTERVAL=16    # 采样率 1/N
 *       AITOY_MALLOC_PROBE_DEPTH=8        # 栈深（<=16）
 *       AITOY_MALLOC_PROBE_OUT=/path/prof/malloc-probe.txt
 *       AITOY_MALLOC_PROBE_MINBYTES=4096  # 只统计 >= 该字节数的分配（默认 4096）
 *       AITOY_MALLOC_PROBE_TRIGGER=/path/prof/malloc-probe.trigger  # 落盘触发文件（正常上下文，带符号）
 * 看门狗：probe_init 起一个 1 s 轮询线程专看 TRIGGER 文件（不依赖分配路径，空转也能落盘）；
 * 触发落盘：① touch $TRIGGER（推荐：正常上下文落盘，dladdr 可用 ⇒ 栈带符号）；
 *           ② docker exec <容器> kill -USR2 1（信号上下文，无符号，仅作兜底）；③ 进程退出自动落盘（带符号）。
 * 已知取舍：① 只拦 4 个主入口，posix_memalign/aligned_alloc 不采样（其 free 仍安全）；
 *           ② 站点表（32768）与指针表（262144）固定大小，满了就停止新采样（fail-open，不阻塞进程）；
 *           ③ 统计为抽样估计，真实量级 ≈ 采样值 × INTERVAL；
 *           ④ 释放路径用「1 字节过滤器 + 非阻塞自旋锁」保证业务零阻塞：抢不到锁时该次释放不记账，
 *              只会让未释放量偏高（保守高估），不会偏低；
 *           ⑤ 只覆盖 glibc 堆分配（mallinfo2 同口径），mmap 直分配不在内。
 *           ⑥ dump 头部额外带 inuse/fordblks/arena/hblks/hblkhd（在 PID1 内调用 mallinfo2 ⇒ 权威口径，
 *              用于把「抽样放大估计」与「真实堆 in-use 增量」对齐；docker exec 的另一个 python 取不到 PID1 的堆）。
 *           ⑦ v4 新增 **全尺寸活块直方图**（hist/histn）：不抽样、不过滤、无锁（只 __sync 原子加/减），
 *              按 malloc_usable_size 的 log2 区间统计「已分配未释放」字节与块数 ⇒ 直接回答「增长落在哪个尺寸段」，
 *              不受 MINBYTES/采样率/站点表容量影响；hist_total 与 inuse 的差值说明有多少活块不在本钩子视野内
 *              （glibc 内部路径不经 PLT 调 malloc 的分配无法被拦截）。
 *           ⑧ v4 新增 drop_track/drop_free：抢不到锁而丢弃的记账次数（原先静默丢弃 ⇒ live 会被低估）。
 * 回退：删除 LD_PRELOAD 与该 .so 挂载并重建容器。
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <execinfo.h>
#include <fcntl.h>
#include <malloc.h>
#include <pthread.h>
#include <signal.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

extern void *__libc_malloc(size_t);
extern void  __libc_free(void *);
extern void *__libc_calloc(size_t, size_t);
extern void *__libc_realloc(void *, size_t);

#define MAX_DEPTH 16
#define MAX_SITES 32768
#define PTR_BITS  18
#define PTR_SIZE  (1u << PTR_BITS)
#define PTR_MASK  (PTR_SIZE - 1u)

struct site {
    void *frames[MAX_DEPTH];
    int   nframes;
    unsigned long long live_bytes, alloc_bytes;
    unsigned long long live_blocks, alloc_blocks;
    int   used;
};
struct ptr_ent { void *p; unsigned site; unsigned long size; };

static int      g_on = 0;
static unsigned g_interval = 16;
static unsigned g_depth = 8;
static char     g_out[192] = "/tmp/aitoy-malloc-probe.txt";
static char     g_trig[192] = "";            /* 落盘触发文件（正常上下文 ⇒ 可带符号） */
static size_t   g_minbytes = 4096;           /* 只统计 >= 该字节数的分配 */
static unsigned long long g_last_trig_ns = 0;
static volatile int g_lock = 0;
static unsigned long long g_nalloc = 0, g_nfree = 0, g_untracked = 0;
static unsigned long long g_drop_track = 0, g_drop_free = 0;   /* 抢不到锁而丢弃的记账（原先静默） */
#define NBINS 48
static unsigned long long g_hist[NBINS];    /* 全尺寸活块字节（log2 区间，无锁原子） */
static unsigned long long g_histn[NBINS];   /* 对应块数 */
static struct site    g_sites[MAX_SITES];
static unsigned       g_nsites = 0;
static struct ptr_ent *g_ptrs = NULL;
/* 快路径过滤器：free() 先查 1 字节标记，未命中则完全跳过（无锁、无哈希），
   命中也只是「可能」，仍需查表。只置位不清位 → 只会产生保守的误判，不会漏。 */
#define FILT_BITS 16
#define FILT_SIZE (1u << FILT_BITS)
static unsigned char  g_filter[FILT_SIZE];
static __thread int   g_in_hook = 0;

static void hex64(char *b, int *o, unsigned long long v) {
    static const char *d = "0123456789abcdef";
    char t[16]; int n = 0;
    if (!v) t[n++] = '0';
    while (v) { t[n++] = d[v & 15]; v >>= 4; }
    b[(*o)++] = '0'; b[(*o)++] = 'x';
    while (n) b[(*o)++] = t[--n];
}
static void dec(char *b, int *o, unsigned long long v) {
    char t[20]; int n = 0;
    if (!v) t[n++] = '0';
    while (v) { t[n++] = (char)('0' + (v % 10)); v /= 10; }
    while (n) b[(*o)++] = t[--n];
}

static int lock_try(void) { return __sync_bool_compare_and_swap(&g_lock, 0, 1); }
static void unlock(void) { __sync_lock_release(&g_lock); }

static unsigned hash_frames(void *const *f, int n) {
    unsigned h = 2166136261u;
    for (int i = 0; i < n; i++) {
        uintptr_t v = (uintptr_t)f[i];
        for (int k = 0; k < 8; k++) { h ^= (unsigned)((v >> (k * 8)) & 0xff); h *= 16777619u; }
    }
    return h;
}
static unsigned site_of(void *const *f, int n) {
    unsigned h = hash_frames(f, n) & (MAX_SITES - 1u);
    for (unsigned i = 0; i < MAX_SITES; i++) {
        unsigned idx = (h + i) & (MAX_SITES - 1u);
        struct site *s = &g_sites[idx];
        if (!s->used) {
            if (g_nsites >= MAX_SITES) return (unsigned)-1;
            s->used = 1; s->nframes = n;
            for (int k = 0; k < MAX_DEPTH; k++) s->frames[k] = (k < n) ? f[k] : NULL;
            g_nsites++;
            return idx;
        }
        if (s->nframes == n && !memcmp(s->frames, f, (size_t)n * sizeof(void *))) return idx;
    }
    return (unsigned)-1;
}
static void ptr_put(void *p, unsigned site, unsigned long size) {
    uintptr_t h = ((uintptr_t)p >> 4) & PTR_MASK;
    for (unsigned i = 0; i < 64; i++) {
        struct ptr_ent *e = &g_ptrs[(h + i) & PTR_MASK];
        if (e->p == NULL || e->p == p) { e->p = p; e->site = site; e->size = size; g_filter[((uintptr_t)p >> 4) & (FILT_SIZE - 1u)] = 1; return; }
    }
    g_untracked++;
}
static int ptr_take(void *p, unsigned *site, unsigned long *size) {
    uintptr_t h = ((uintptr_t)p >> 4) & PTR_MASK;
    for (unsigned i = 0; i < 64; i++) {
        struct ptr_ent *e = &g_ptrs[(h + i) & PTR_MASK];
        if (e->p == NULL) return 0;
        if (e->p == p) { *site = e->site; *size = e->size; e->p = NULL; return 1; }
    }
    return 0;
}
/* 尺寸区间：k 表示 malloc_usable_size 的 [2^k, 2^(k+1)-1) */
static int size_bin(size_t n) { int b = 0; while (b < NBINS - 1 && ((size_t)1 << b) < n) b++; return b; }
static void hist_add(void *p, size_t fallback) {
    size_t u = malloc_usable_size(p); if (!u) u = fallback; if (!u) return;
    int b = size_bin(u);
    __sync_fetch_and_add(&g_hist[b], (unsigned long long)u);
    __sync_fetch_and_add(&g_histn[b], 1ull);
}
static void hist_sub(void *p) {
    size_t u = malloc_usable_size(p); if (!u) return;
    int b = size_bin(u);
    __sync_fetch_and_sub(&g_hist[b], (unsigned long long)u);
    __sync_fetch_and_sub(&g_histn[b], 1ull);
}

static int sampled(void) {
    unsigned long long c = __sync_fetch_and_add(&g_nalloc, 1);
    return g_interval > 0 && (c & (unsigned long long)(g_interval - 1)) == 0;
}
static void maybe_trigger(void);

static void track(void *p, size_t size) {
    if (!p || !g_on || g_in_hook) return;
    if (!g_ptrs) return;
    if (!lock_try()) { __sync_fetch_and_add(&g_drop_track, 1); return; }
    g_in_hook = 1;
    void *bt[MAX_DEPTH + 3];
    int n = backtrace(bt, (int)g_depth + 3);
    int skip = 2;                                  /* 跳过 track() 与 backtrace 自身 */
    if (n > skip) {
        unsigned s = site_of(&bt[skip], n - skip);
        if (s != (unsigned)-1) {
            g_sites[s].live_bytes += size; g_sites[s].live_blocks++;
            g_sites[s].alloc_bytes += size; g_sites[s].alloc_blocks++;
            ptr_put(p, s, (unsigned long)size);
        } else g_untracked++;
    }
    g_in_hook = 0; unlock();
    maybe_trigger();
}
static void untrack(void *p) {
    if (!p || !g_on || !g_ptrs || g_in_hook) return;
    /* 快路径：没被采样过的地址直接跳过（一次数组读，无锁、无哈希） */
    if (!g_filter[((uintptr_t)p >> 4) & (FILT_SIZE - 1u)]) return;
    if (!lock_try()) { __sync_fetch_and_add(&g_drop_free, 1); return; }   /* 抢不到锁就放过：不阻塞业务 */
    g_in_hook = 1;
    unsigned s; unsigned long size = 0;
    if (ptr_take(p, &s, &size) && s < MAX_SITES) {
        struct site *st = &g_sites[s];
        st->live_bytes -= (size <= st->live_bytes ? size : st->live_bytes);   /* 精确回退（size 来自本次采样记录） */
        if (st->live_blocks) st->live_blocks--;
        __sync_fetch_and_add(&g_nfree, 1);
    }
    g_in_hook = 0; unlock();
}

/* ---- 落盘：只用 write()，不调用 malloc/stdio ---- */
static char g_buf[65536];
static int  g_bo = 0, g_fd = -1;
static void flush_buf(void) { if (g_bo > 0 && g_fd >= 0) { ssize_t w = write(g_fd, g_buf, (size_t)g_bo); (void)w; g_bo = 0; } }
static void emit(const char *s) { size_t l = strlen(s); if (l > sizeof(g_buf) - g_bo) flush_buf(); memcpy(g_buf + g_bo, s, l); g_bo += (int)l; }
static void emit_hex(unsigned long long v) { if (g_bo > (int)sizeof(g_buf) - 32) flush_buf(); hex64(g_buf, &g_bo, v); }
static void emit_dec(unsigned long long v) { if (g_bo > (int)sizeof(g_buf) - 32) flush_buf(); dec(g_buf, &g_bo, v); }

static volatile int g_dumping = 0;   /* 同时只允许一个 dump（信号路径与看门狗线程可能并发）*/
static int g_only_pid = 1;   /* 只让目标进程落盘：容器里 healthcheck/mock/夹具等短命 python 也继承 LD_PRELOAD，
                                它们的 atexit 会把同一路径的 dump 覆盖掉（实测被 pid=67/1024/1305 覆写）。
                                AITOY_MALLOC_PROBE_PID=0 可关闭该守卫 */
static void dump(int resolve, int heapinfo) {
    if (!g_on || !g_ptrs) return;
    if (g_only_pid > 0 && (int)getpid() != g_only_pid) return;
    if (!__sync_bool_compare_and_swap(&g_dumping, 0, 1)) return;   /* 已有 dump 在跑：直接放弃，避免两路交错写坏文件 */
    if (!g_on || !g_ptrs) { g_dumping = 0; return; }
    g_in_hook = 1;
    int fd = open(g_out, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (fd < 0) { g_in_hook = 0; return; }
    g_fd = fd; g_bo = 0;
    emit("# aitoy malloc probe dump pid="); emit_dec((unsigned long long)getpid());
    emit(" interval="); emit_dec(g_interval);
    emit(" depth="); emit_dec(g_depth);
    emit(" sampled_alloc="); emit_dec(g_nalloc);
    emit(" sampled_free_hits="); emit_dec(g_nfree);
    emit(" sites="); emit_dec(g_nsites);
    emit(" untracked="); emit_dec(g_untracked);
    emit(" minbytes="); emit_dec((unsigned long long)g_minbytes);
    emit(" drop_track="); emit_dec(g_drop_track);
    emit(" drop_free="); emit_dec(g_drop_free);
    { unsigned long long tot = 0; for (int i = 0; i < NBINS; i++) tot += g_hist[i];
      emit(" hist_total="); emit_dec(tot); }
    emit(" resolve="); emit_dec((unsigned long long)resolve);
    emit(" heapinfo="); emit_dec((unsigned long long)heapinfo);
    if (heapinfo) {                             /* 权威口径：本进程 glibc 堆（只有 PID1 内能取到）；
                                                   信号上下文禁止调用（arena 锁 ⇒ 可能死锁）*/
        struct mallinfo2 mi = mallinfo2();
        emit(" inuse="); emit_dec((unsigned long long)mi.uordblks);
        emit(" fordblks="); emit_dec((unsigned long long)mi.fordblks);
        emit(" arena="); emit_dec((unsigned long long)mi.arena);
        emit(" hblks="); emit_dec((unsigned long long)mi.hblks);
        emit(" hblkhd="); emit_dec((unsigned long long)mi.hblkhd);
    }
    flush_buf();                                /* 头部立刻落盘：即使后续被中断也有可读头部 */
    emit("\n# 说明：live_* 为抽样值，真实量级 ≈ 抽样值 × interval\n");
    emit("# hist: 下标 k = malloc_usable_size 的 log2 区间 [2^k, 2^(k+1)-1)；histn 为块数；全尺寸、不抽样、无锁\n");
    emit("hist "); for (int i = 0; i < NBINS; i++) { if (i) emit(","); emit_dec(g_hist[i]); }
    emit("\nhistn "); for (int i = 0; i < NBINS; i++) { if (i) emit(","); emit_dec(g_histn[i]); }
    emit("\n");
    for (unsigned i = 0; i < MAX_SITES; i++) {
        struct site *s = &g_sites[i];
        if (!s->used || s->live_blocks == 0) continue;
        emit("site live_bytes="); emit_dec(s->live_bytes);
        emit(" live_blocks="); emit_dec(s->live_blocks);
        emit(" alloc_bytes="); emit_dec(s->alloc_bytes);
        emit(" alloc_blocks="); emit_dec(s->alloc_blocks);
        emit("\n");
        for (int k = 0; k < s->nframes; k++) {
            emit("  "); emit_hex((unsigned long long)(uintptr_t)s->frames[k]);
            if (resolve) {
                Dl_info di;
                if (dladdr(s->frames[k], &di) && di.dli_fname) {
                    emit(" "); emit(di.dli_sname ? di.dli_sname : "?");
                    emit(" "); emit(di.dli_fname);
                } else emit(" (unresolved)");
            }
            emit("\n");
        }
    }
    flush_buf();
    if (g_fd >= 0) close(g_fd);
    g_fd = -1;
    g_in_hook = 0;
    g_dumping = 0;                              /* 放开并发保护 */
}

/* 触发文件检查：在业务线程的正常上下文里落盘，可用 dladdr ⇒ 栈带符号；200 ms 节流，stat/unlink 均为异步安全调用。 */
static void maybe_trigger(void) {
    if (!g_trig[0]) return;
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) return;
    unsigned long long now = (unsigned long long)ts.tv_sec * 1000000000ull + (unsigned long long)ts.tv_nsec;
    if (now - g_last_trig_ns < 200000000ull) return;
    g_last_trig_ns = now;
    struct stat st;
    if (stat(g_trig, &st) == 0) { unlink(g_trig); dump(1, 1); }
}

/* 看门狗线程：每 1 s 看一次触发文件。空转的 python 进程可能长时间不发生 ≥4KB 的 libc malloc/free
   （pymalloc 自己管小对象），只挂在分配路径上会漏触发 ⇒ 独立线程是可靠触发路径。 */
static void *probe_watch(void *arg) {
    (void)arg;
    while (1) {
        struct timespec ts;
        ts.tv_sec = 1; ts.tv_nsec = 0;
        nanosleep(&ts, NULL);
        if (!g_trig[0]) continue;
        struct stat st;
        if (stat(g_trig, &st) == 0) { unlink(g_trig); dump(1, 1); }
    }
    return NULL;
}

static void on_sig(int sig) {
    dump(0, 0);                                 /* 信号上下文：不取 mallinfo2、不解析符号 */
    signal(sig, SIG_DFL);
    if (sig != SIGUSR2) { raise(sig); }
}
static void probe_atexit(void) { dump(1, 1); }   /* 不能叫 on_exit：与 stdlib.h 的全局 on_exit() 冲突 */

__attribute__((constructor)) static void probe_init(void) {
    const char *e = getenv("AITOY_MALLOC_PROBE");
    if (!e || e[0] != '1') return;                 /* 不设开关则完全透传 */
    if ((e = getenv("AITOY_MALLOC_PROBE_INTERVAL"))) { unsigned v = (unsigned)atoi(e); if (v >= 1) { g_interval = v; if (v & (v - 1)) { unsigned p = 1; while (p < v) p <<= 1; g_interval = p; } } }
    if ((e = getenv("AITOY_MALLOC_PROBE_DEPTH"))) { unsigned v = (unsigned)atoi(e); if (v >= 1 && v <= MAX_DEPTH) g_depth = v; }
    if ((e = getenv("AITOY_MALLOC_PROBE_OUT")) && e[0]) { strncpy(g_out, e, sizeof(g_out) - 1); g_out[sizeof(g_out) - 1] = 0; }
    if ((e = getenv("AITOY_MALLOC_PROBE_MINBYTES")) && e[0]) { long v = atol(e); if (v >= 0) g_minbytes = (size_t)v; }  /* 0 = 不限尺寸（只影响栈表，直方图不受影响） */
    if ((e = getenv("AITOY_MALLOC_PROBE_TRIGGER")) && e[0]) { strncpy(g_trig, e, sizeof(g_trig) - 1); g_trig[sizeof(g_trig) - 1] = 0; }
    if ((e = getenv("AITOY_MALLOC_PROBE_PID"))) { g_only_pid = atoi(e); }
    if (g_only_pid > 0 && (int)getpid() != g_only_pid) return;   /* 非目标进程完全透传，不计数不落盘 */
    g_ptrs = (struct ptr_ent *)__libc_calloc(PTR_SIZE, sizeof(struct ptr_ent));
    if (!g_ptrs) return;
    atexit(probe_atexit);
    signal(SIGUSR2, on_sig);
    signal(SIGTERM, on_sig);
    g_on = 1;
    if (g_trig[0]) {
        pthread_t th;
        if (pthread_create(&th, NULL, probe_watch, NULL) == 0) pthread_detach(th);
        else { /* 线程起不来也不致命：还有分配路径检查 + 信号路径 */ }
    }
}

void *malloc(size_t size) {
    void *p = __libc_malloc(size);
    if (g_on && p) { hist_add(p, size); if (size >= g_minbytes && sampled()) track(p, size); }
    return p;
}
void *calloc(size_t n, size_t size) {
    void *p = __libc_calloc(n, size);
    if (g_on && p) { hist_add(p, n * size); if (n * size >= g_minbytes && sampled()) track(p, n * size); }
    return p;
}
void free(void *p) {
    if (g_on && p) { hist_sub(p); untrack(p); }
    __libc_free(p);
    maybe_trigger();                            /* 触发检查放这里：free 调用最频繁，空转时也能及时看到触发文件 */
}
void *realloc(void *p, size_t size) {
    int want = (g_on && size >= g_minbytes && sampled());
    if (g_on && p) { hist_sub(p); untrack(p); }
    void *n = __libc_realloc(p, size);
    if (g_on && n) { hist_add(n, size); if (want) track(n, size); }
    return n;
}
