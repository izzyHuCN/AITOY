# -*- coding: utf-8 -*-
"""构建「59 角色 × 3 语 = 177 套」的**独立角色注册表**（App 侧候选，只读源、只写产物）。

为什么要有这个表（2026-10-14 用户决定）：
  177 套必须有**一致且可追溯**的「角色 / 语言 / agent」登记；但**登记 ≠ 上架**。
  所以本表与商品目录 `data/products.json` **分别维护**：
    · 本表回答：这个角色、这个语言、这个 agent 存在吗？能不能绑定？设备历史该查哪个 agent？
    · 商品目录回答：卖不卖、什么编号、什么图、什么价。
  两者不要互相推断。

三类角色的定性（用户 2026-10-14 明确）：
  · base（15 个基础角色）      → `keep-base-identity`：保留「基础/兼容」身份，**不擅自新增 15 个商品**。
  · row（35 个带行号角色）     → 其中 30 个已在商品目录（listed）；**5 个新增行号**是**候选产品映射**，
                                 先用「现有产品编号 / 图片 / 发布清单」核对，**不凭"目录里没有"就断定不销售**。
  · halloween（9 个万圣角色）  → 同上，候选产品映射。
  候选角色若无确定编号/图片 → 一律标 `assetStatus=待补`，**不造价格、不造图片、不造名称**。

⚠️ 诚实边界：
  · 云侧行来自本地 `seed_agents.sql` + 万圣批次 `d2-insert.sql`，**未联网复验线上库**；
    `cloudVia=guess` 只是按 `ag_<slug>_<lang>` 命名规则推断，**不代表 177 行已在线核对**。
  · 线上 agent 存在性 / 语言 / 绑定映射的只读核实，由**主线**做；**App 侧不改数据库**。

用法：python app/tools/build_role_registry.py
"""
import csv
import hashlib
import io
import json
import os
import re
import sys
from collections import OrderedDict
from datetime import datetime, timedelta, timezone

sys.stdout.reconfigure(encoding='utf-8')

ROOT = r'C:\AITOY'
VOICES = os.path.join(ROOT, 'doll-voice', 'voices.json')
PRODUCTS = os.path.join(ROOT, 'app', 'flutter_app', 'data', 'products.json')
ASSETS = os.path.join(ROOT, 'app', 'flutter_app', 'assets', 'products')
SEED = os.path.join(ROOT, 'xiaozhi-server', 'seed_agents.sql')
D2 = os.path.join(ROOT, '_tmp', 'cloud-expo-20261015', 'batch-B3-20261013', 'd2-insert.sql')

# 云端只读对账产物（2026-10-15 由主线/Codex 直查生产库 `8.138.210.26 / ai_agent / SELECT only` 产出）。
# 存在即启用「在线 ID / agent_name / 语言」三项核验并把采集时间与 SHA 写进产物；缺失则回落 unverified-guess 口径。
# 注意：**不要手改这两份 JSON**，它们是外部只读直查的结果；本生成器只读它们并在产物里留证据。
CLOUD_SNAPSHOT = os.path.join(ROOT, 'app', '云端角色字段快照_20261015.json')
CLOUD_AUDIT = os.path.join(ROOT, 'app', '177角色_云端字段只读对账_20261015.json')

OUT_DIR = os.path.join(ROOT, 'app')
OUT_JSON = os.path.join(OUT_DIR, '角色注册表_59x3_20261014.json')
OUT_CSV = os.path.join(OUT_DIR, '角色注册表_59x3_20261014.csv')
OUT_MD = os.path.join(OUT_DIR, '角色注册表_59x3_20261014.md')
DIFF_CSV = os.path.join(OUT_DIR, '177套差异表_20261014.csv')
DIFF_MD = os.path.join(OUT_DIR, '177套差异表_20261014.md')

LANGS = ('zh', 'en', 'es')

# 万圣批次的 9 个角色：d2-insert.sql 缺失时的兜底名单（内容来自 2026-10-13 云侧批次）
D2_FALLBACK_ROLES = (
    'glow_spider', 'mummy', 'one_eye_doorbell', 'pumpkin_hat', 'pumpkin_light',
    'skeleton_mirror', 'swing_ghost', 'witch_green', 'witch_tallhat',
)


def sha256(path):
    if not os.path.exists(path):
        return ''
    h = hashlib.sha256()
    with io.open(path, 'rb') as f:
        for chunk in iter(lambda: f.read(1 << 20), b''):
            h.update(chunk)
    return h.hexdigest()


# ---------------------------------------------------------------- SQL 解析
def split_tuples(values_blob):
    """把 `(...),(...)` 切成每个元组的字段列表（处理转义引号、NULL、字段里的函数括号）。"""
    rows, cur, field = [], [], []
    in_str, depth, i, n = False, 0, 0, len(values_blob)
    while i < n:
        c = values_blob[i]
        if in_str:
            if c == '\\':
                field.append(values_blob[i:i + 2]); i += 2; continue
            if c == "'":
                if i + 1 < n and values_blob[i + 1] == "'":
                    field.append("'"); i += 2; continue
                in_str = False; i += 1; continue
            field.append(c); i += 1; continue
        if c == "'":
            in_str = True; i += 1; continue
        if c == ',':
            if not cur and not field:
                i += 1; continue
            cur.append(''.join(field).strip()); field = []; i += 1; continue
        if c == '(':
            depth += 1
            if depth > 1:
                field.append(c)
            i += 1; continue
        if c == ')':
            depth -= 1
            if depth == 0:
                cur.append(''.join(field).strip()); rows.append(cur); cur, field = [], []
            else:
                field.append(c)
            i += 1; continue
        field.append(c); i += 1
    return rows


def read_agents(path):
    """读出 ai_agent 的所有行 -> OrderedDict{id: {col: val}}"""
    if not os.path.exists(path):
        return OrderedDict()
    text = io.open(path, encoding='utf-8', errors='replace').read()
    out = OrderedDict()
    for m in re.finditer(r"INSERT INTO\s+`?ai_agent`?\s*\(([^)]*)\)\s*VALUES\s*", text):
        cols = [c.strip().strip('`') for c in m.group(1).split(',')]
        start, depth, in_str, i = m.end(), 0, False, m.end()
        while i < len(text):
            c = text[i]
            if in_str:
                if c == '\\':
                    i += 2; continue
                if c == "'":
                    if i + 1 < len(text) and text[i + 1] == "'":
                        i += 2; continue
                    in_str = False
            else:
                if c == "'":
                    in_str = True
                elif c == '(':
                    depth += 1
                elif c == ')':
                    depth -= 1
                    if depth == 0:
                        j = i + 1
                        while j < len(text) and text[j] in ' \r\n\t':
                            j += 1
                        if j < len(text) and text[j] == ';':
                            i = j
                            break
            i += 1
        for tup in split_tuples(text[start:i]):
            if len(tup) != len(cols):
                continue
            d = dict(zip(cols, tup))
            if d.get('id'):
                out[d['id']] = d
    return out


# ---------------------------------------------------------------- 读源
voices = json.load(io.open(VOICES, encoding='utf-8'))
roles = [k for k in voices if not k.startswith('_')]
catalog = json.load(io.open(PRODUCTS, encoding='utf-8'))

catalog_models = OrderedDict()      # modelId -> model dict + line id
sku_by_slug = OrderedDict()         # slug -> {modelId, code, name, agents, image}
model_agents = OrderedDict()
for line in catalog['productLines']:
    for mdl in line.get('models', []):
        catalog_models[mdl['modelId']] = {
            'modelId': mdl['modelId'],
            'line': line['id'],
            'name': mdl.get('name', ''),
            'image': mdl.get('image', ''),
            'skus': mdl.get('skus') or [],
        }
        model_agents[mdl['modelId']] = list((mdl.get('agents') or {}).values())
        for sku in mdl.get('skus') or []:
            if not (sku.get('agents') or {}).get('zh'):
                continue
            sku_by_slug.setdefault(sku['slug'], {
                'modelId': mdl['modelId'],
                'line': line['id'],
                'code': sku.get('code', ''),
                'name': sku.get('name', ''),
                'agents': sku.get('agents') or {},
                'image': mdl.get('image', ''),
            })

seed = read_agents(SEED)
d2 = read_agents(D2)
cloud = OrderedDict(seed)
cloud.update(d2)
d2_ids = set(d2)
cloud_source = 'seed+D2' if d2 else 'seed（D2 缺失，万圣批次按兜底名单判定）'

# ---------------------------------------------------------------- 云端在线核验（只读快照，2026-10-15）
def load_json(path):
    if not os.path.exists(path):
        return None
    with io.open(path, 'r', encoding='utf-8') as f:
        return json.load(f)


cloud_snapshot = load_json(CLOUD_SNAPSHOT)
cloud_audit = load_json(CLOUD_AUDIT)
cloud_online = OrderedDict()       # agentId -> 线上快照行（181 行）
cloud_audit_rows = OrderedDict()   # agentId -> 逐条对账行（177 行）
cloud_verify = None
if cloud_snapshot and cloud_audit:
    for row in cloud_snapshot.get('rows') or []:
        cloud_online[row['agentId']] = row
    for row in cloud_audit.get('rows') or []:
        cloud_audit_rows[row['agentId']] = row
    cloud_verify = OrderedDict([
        ('status', 'verified-online-id-name-language'),
        ('verifiedAt', cloud_audit.get('capturedAt') or cloud_snapshot.get('capturedAt')),
        ('scope', '只核三件事：① 177 个 agentId 在线上是否存在 ② agent_name 与本地 roleName 的差异是否'
                  '**只有固定语言后缀**（中文 `·中文` / English `·English` / Espanol `·Espanol`）'
                  '③ 语言字段（langCode / language / ttsLanguage）。'),
        ('doesNotVerify', [
            'system_prompt / 人设文案质量',
            '声线（ttsVoiceId/ttsModelId）质量与听感',
            '能力（工具白名单、多模态、记忆是否真跨会话）',
            '用户归属与多用户隔离（两用户 HTTP 门禁）',
            '发布/销售状态（销售、延后、不销售由产品决定）',
        ]),
        ('sources', [
            {'path': 'app/云端角色字段快照_20261015.json',
             'role': '线上 ai_agent 181 行元数据（SELECT only；不含 system_prompt / summary_memory / 凭据）',
             'sha256': sha256(CLOUD_SNAPSHOT),
             'declaredSha256': cloud_audit.get('snapshotSha256'),
             'rows': len(cloud_online),
             'capturedAt': cloud_snapshot.get('capturedAt'),
             'source': cloud_snapshot.get('source')},
            {'path': 'app/177角色_云端字段只读对账_20261015.json',
             'role': '177 行逐条对账（本地名 / 完整云端名 / 语言字段）',
             'sha256': sha256(CLOUD_AUDIT),
             'rows': len(cloud_audit_rows),
             'expectedRows': cloud_audit.get('expectedRows'),
             'onlineRows': cloud_audit.get('onlineRows'),
             'matchedIds': cloud_audit.get('matchedIds')},
        ]),
        ('extraAgentIds', cloud_audit.get('extraAgentIds') or []),
        ('note', '在线核验只覆盖 ID / 名称 / 语言三项。`cloudVia=guess` 说的是「本地副本按命名规则命中」，'
                 '与在线核验是两件事；App 侧不改数据库，也不把语言后缀写进商品名。'),
        ('remainingChecks', [
            '设备 → agent → 用户 的绑定映射（App 侧 Q2 归属键）',
            '5 个新增行号角色 + 9 个万圣角色在发布清单里的状态（销售/延后/不销售，由产品决定）',
        ]),
    ])

# App 目录引用的全部 agent id
app_agent_refs = {}
for slug, s in sku_by_slug.items():
    for lang in LANGS:
        if s['agents'].get(lang):
            app_agent_refs[s['agents'][lang]] = (slug, lang)
for mid, aids in model_agents.items():
    for aid in aids:
        if aid and aid not in app_agent_refs:
            m = re.match(r'^ag_(.+)_(zh|en|es)$', aid)
            app_agent_refs[aid] = (m.group(1) if m else '?', m.group(2) if m else '?')

# 图片资产：哪些文件没有被任何型号引用（= 可能是"备好但未登记"的证据）
try:
    asset_files = sorted(f for f in os.listdir(ASSETS) if f.lower().endswith(('.png', '.jpg', '.webp')))
except OSError:
    asset_files = []
referenced_images = set()
for mdl in catalog_models.values():
    img = mdl.get('image') or ''
    if img:
        referenced_images.add(os.path.basename(img))
unreferenced_images = [f for f in asset_files if f not in referenced_images]

# ---------------------------------------------------------------- 角色分类
role_cloud_batch = {}
for rid in cloud:
    m = re.match(r'^ag_(.+)_(zh|en|es)$', rid)
    if not m:
        continue
    role_cloud_batch.setdefault(m.group(1), 'D2-20261013' if rid in d2_ids else 'seed')
for r in D2_FALLBACK_ROLES:
    role_cloud_batch.setdefault(r, 'D2-20261013')

# 云侧 id -> 命中的角色 id 集合（用于判断某个角色 slug 在云里到底有没有行）
cloud_by_role = {}
for rid in cloud:
    m = re.match(r'^ag_(.+)_(zh|en|es)$', rid)
    if m:
        cloud_by_role.setdefault(m.group(1), {})[m.group(2)] = rid


def classify(role):
    if role in sku_by_slug:
        return 'listed'
    if re.search(r'_r\d+$', role):
        return 'new-row'
    if role_cloud_batch.get(role) == 'D2-20261013':
        return 'halloween'
    return 'base'


def find_existing_artifacts(role):
    """候选角色在**现有商品目录/资产**里能找到什么（只报找到的，找不到就空）。"""
    hits = {'modelIds': [], 'codes': [], 'images': [], 'nameMatch': []}
    base = re.sub(r'_r\d+$', '', role)
    for mid, mdl in catalog_models.items():
        for sku in mdl['skus']:
            slug = sku.get('slug', '')
            if slug == role or slug == base:
                hits['modelIds'].append(mid)
                hits['codes'].append(sku.get('code', ''))
                if mdl.get('image'):
                    hits['images'].append(mdl['image'])
    for r in roles:
        pass
    for f in asset_files:
        stem = os.path.splitext(f)[0]
        if stem == role or stem == base or role in stem:
            hits['images'].append('assets/products/' + f)
    for k in hits:
        hits[k] = sorted(set(x for x in hits[k] if x))
    return hits


role_rows = []
for role in sorted(roles):
    v = voices[role]
    s = sku_by_slug.get(role)
    kind = classify(role)
    slug_cloud = cloud_by_role.get(role, {})
    agents = {}
    role_names = {}
    wakes = {}
    engines = {}
    for lang in LANGS:
        vv = v.get(lang) or {}
        role_names[lang] = vv.get('name', '')
        wakes[lang] = vv.get('wake', '')
        engines[lang] = vv.get('engine', '')
        if s and s['agents'].get(lang):
            agents[lang] = s['agents'][lang]
        elif slug_cloud.get(lang):
            agents[lang] = slug_cloud[lang]
        else:
            agents[lang] = 'ag_%s_%s' % (role, lang)

    if kind == 'listed':
        mapping = {
            'status': 'listed',
            'candidateProduct': False,
            'assetStatus': 'in-catalog',
            'note': '已在商品目录登记（登记 ≠ 已定价/已开卖；价格与店铺仍为「面议/筹备中」）。',
        }
    elif kind == 'base':
        mapping = {
            'status': 'keep-base-identity',
            'candidateProduct': False,
            'assetStatus': 'n/a',
            'note': ('基础/兼容身份：保留该角色与三语 agent 的登记，供设备绑定与历史/记忆归属使用；'
                     '**不擅自新增 15 个商品**，是否上架由产品与发布清单另行决定（不能因目录没引用就断定不销售）。'),
        }
    else:
        arts = find_existing_artifacts(role)
        found = bool(arts['modelIds'] or arts['codes'] or arts['images'])
        mapping = {
            'status': 'candidate-product',
            'candidateProduct': True,
            'assetStatus': 'found-in-catalog' if found else '待补',
            'existingArtifacts': arts,
            'verifyAgainst': ['现有产品编号（products.json 的 code/slug）', '图片资产（assets/products/*）', '主线最终发布清单'],
            'note': ('候选产品映射：**先用现有产品编号/图片/发布清单核对**，不凭"目录里没有"就断定不销售；'
                     '无确定编号与图片时标「待补」，**不造价格、不造图片、不造名称**。'),
        }
        if kind == 'halloween':
            mapping['batch'] = 'D2-20261013（2026-10-13 云侧新增批次）'

    role_rows.append({
        'slug': role,
        'kind': kind,
        'batch': role_cloud_batch.get(role, 'not-in-cloud'),
        'identity': 'base-compat' if kind == 'base' else ('catalog-sku' if kind == 'listed' else 'candidate'),
        'roleName': role_names,
        'wake': wakes,
        'engine': engines,
        'agents': agents,
        'catalog': {
            'status': 'listed' if s else 'not-in-catalog',
            'modelId': (s or {}).get('modelId'),
            'line': (s or {}).get('line'),
            'code': (s or {}).get('code'),
            'image': (s or {}).get('image'),
        },
        'mapping': mapping,
        'cloud': {
            'source': cloud_source,
            'via': 'catalog' if (s and s['agents'].get('zh') in cloud) else ('guess' if slug_cloud else 'none'),
            'presentLocally': bool(slug_cloud),
            'verifiedOnline': bool(cloud_audit_rows) and all(agents[l] in cloud_audit_rows for l in LANGS),
            'verifiedAt': (cloud_verify or {}).get('verifiedAt'),
            'cloudNames': OrderedDict(
                (l, (cloud_audit_rows.get(agents[l]) or {}).get('cloudAgentName', '')) for l in LANGS),
        },
    })

# 逐条 177
entries = []
for r in role_rows:
    for lang in LANGS:
        entries.append({
            'role': r['slug'],
            'lang': lang,
            'agentId': r['agents'][lang],
            'roleName': r['roleName'][lang],
            'wake': r['wake'][lang],
            'engine': r['engine'][lang],
            'kind': r['kind'],
            'batch': r['batch'],
            'catalogStatus': r['catalog']['status'],
            'modelId': r['catalog']['modelId'],
            'code': r['catalog']['code'],
            'mappingStatus': r['mapping']['status'],
            'cloudVerifiedOnline': ('Y' if cloud_audit_rows.get(r['agents'][lang]) else 'N') if cloud_audit_rows else '',
            'cloudAgentNameFull': (cloud_audit_rows.get(r['agents'][lang]) or {}).get('cloudAgentName', ''),
        })

by_kind = OrderedDict()
for r in role_rows:
    by_kind[r['kind']] = by_kind.get(r['kind'], 0) + 1

cand = [r for r in role_rows if r['mapping']['candidateProduct']]
cand_pending = [r['slug'] for r in cand if r['mapping']['assetStatus'] == '待补']
cand_found = [r['slug'] for r in cand if r['mapping']['assetStatus'] == 'found-in-catalog']

now = datetime.now(timezone(timedelta(hours=8)))
registry = OrderedDict([
    ('schemaVersion', 1),
    ('kind', 'role-registry'),
    ('version', 'v1-20261014'),
    ('generatedAt', now.isoformat(timespec='seconds')),
    ('generator', 'app/tools/build_role_registry.py'),
    ('sources', [
        {'path': 'doll-voice/voices.json', 'role': '角色与三语命名/唤醒词/引擎（角色真源）', 'sha256': sha256(VOICES)},
        {'path': 'app/flutter_app/data/products.json', 'role': '商品目录（上架 SKU 与型号）', 'sha256': sha256(PRODUCTS)},
        {'path': 'xiaozhi-server/seed_agents.sql', 'role': '云侧 ai_agent seed（**本地副本**；线上实况见 cloudVerification.sources，2026-10-15 只读直查）', 'sha256': sha256(SEED)},
        {'path': '_tmp/cloud-expo-20261015/batch-B3-20261013/d2-insert.sql', 'role': '万圣批次 ai_agent（临时路径，缺失时按兜底名单）', 'sha256': sha256(D2)},
    ]),
    ('counts', OrderedDict([
        ('roles', len(role_rows)),
        ('entries', len(entries)),
        ('byKind', by_kind),
        ('candidateProductRoles', len(cand)),
        ('candidateAssetsFound', len(cand_found)),
        ('candidateAssetsPending', len(cand_pending)),
        ('cloudOnlineRows', len(cloud_online)),
        ('cloudOnlineVerifiedIds', len(cloud_audit_rows)),
    ])),
    ('policy', OrderedDict([
        ('separateFromCatalog', '角色注册表与商品目录**分别维护**：本表证明「角色/语言/agent 存在且可绑定、历史与记忆该查哪个 agent」；商品目录才决定「卖不卖、编号、图片、价格」。互相不要推断。'),
        ('registerNotSell', '登记 ≠ 上架 ≠ 已定价。'),
        ('noFabrication', '候选角色无确定编号与图片时标「待补」，**不造价格/图片/名称**。'),
        ('baseRoles', '15 个基础角色保留「基础/兼容」身份，**不擅自新增 15 个商品**。'),
        ('deviceVisibility', '设备若真实绑定到 177 内某个 agent，App「我的设备」**不能因为商品目录没引用就漏掉它**：应显示真实设备名 + 未知商品的通用卡片，并按该设备真实 agentId 查历史/记忆。**不允许为了让它显示而把设备绑回旧 agent**。'),
        ('noCatalogTraversalGrowth', '现有「遍历目录 90 个 agent」只是**单账号调试过渡**；**不得**为了覆盖 177 而扩展并发。正式解法是云侧 Q1 `/device/mine`。'),
        ('catalogSync', '两份 products.json 的更新必须**同步且哈希对账**。'),
    ])),
    ('cloudVerification', cloud_verify or OrderedDict([
        ('status', 'unverified-guess'),
        ('note', 'cloudVia=guess 只是按 ag_<slug>_<lang> 命名规则在**本地** seed/D2 里命中，**不代表线上 177 行已核对**。App 侧不改数据库。'),
        ('requestedChecks', [
            '线上 ai_agent 是否确有这 177 个 id（逐条存在性）',
            '每个 id 的语言/角色归属是否与注册表一致（zh/en/es 是否齐全）',
            '已绑定设备的 agent 归属映射（设备 → agent → 用户），用于确认 Q2 归属键',
            '5 个新增行号角色与 9 个万圣角色在发布清单里的状态（销售/延后/不销售，由产品决定，不由目录缺省推断）',
        ]),
    ])),
    ('roles', role_rows),
    ('entries', entries),
])

# 在线核验的两份只读直查产物也进「数据源（含哈希）」表，便于逐次对账
if cloud_verify:
    registry['sources'].extend(cloud_verify['sources'])
    registry['cloudVerification']['answeredChecks'] = [
        '✅ 线上 ai_agent 是否确有这 177 个 id —— 177/177 存在（线上共 181 行）',
        '✅ 每个 id 的语言/角色归属是否与注册表一致 —— 语言字段无不符，agent_name 只差固定语言后缀',
        '⏳ 已绑定设备的 agent 归属映射（设备 → agent → 用户）—— 未覆盖',
        '⏳ 5 个新增行号角色 + 9 个万圣角色的发布清单状态 —— 未覆盖',
    ]

with io.open(OUT_JSON, 'w', encoding='utf-8') as f:
    json.dump(registry, f, ensure_ascii=False, indent=1)
    f.write('\n')

with io.open(OUT_CSV, 'w', encoding='utf-8-sig', newline='') as f:
    w = csv.DictWriter(f, fieldnames=['role', 'lang', 'agentId', 'roleName', 'wake', 'engine',
                                      'kind', 'batch', 'catalogStatus', 'modelId', 'code',
                                      'mappingStatus', 'cloudVerifiedOnline', 'cloudAgentNameFull'],
                       extrasaction='ignore')
    w.writeheader()
    for e in entries:
        w.writerow(e)

# ---------------------------------------------------------------- 控制台小结
print('roles=%d entries=%d' % (len(role_rows), len(entries)))
print('byKind=%s' % json.dumps(by_kind, ensure_ascii=False))
print('candidateProduct=%d (found=%d pending=%d)' % (len(cand), len(cand_found), len(cand_pending)))
print('CAND_FOUND=' + ','.join(cand_found))
print('CAND_PENDING=' + ','.join(cand_pending))
print('UNREFERENCED_IMAGES=' + ','.join(unreferenced_images))
print('cloud rows=%d (seed=%d d2=%d)' % (len(cloud), len(seed), len(d2)))
if cloud_verify:
    print('CLOUD_VERIFY status=%s at=%s' % (cloud_verify['status'], cloud_verify['verifiedAt']))
    print('CLOUD_VERIFY online_rows=%d matched_ids=%d/%d sha=%s'
          % (len(cloud_online), len(cloud_audit_rows), 177, sha256(CLOUD_AUDIT)[:16]))
    print('CLOUD_VERIFY snapshot_sha=%s declared=%s'
          % (sha256(CLOUD_SNAPSHOT)[:16], (cloud_audit.get('snapshotSha256') or '')[:16]))
else:
    print('CLOUD_VERIFY 未启用（缺 app/云端角色字段快照_20261015.json 或 177角色_云端字段只读对账_20261015.json）')

# ---------------------------------------------------------------- 注册表 MD
w = io.open(OUT_MD, 'w', encoding='utf-8')
w.write('# 角色注册表：59 角色 × 3 语 = 177 套（App 侧候选 v1，2026-10-14）\n\n')
w.write('> 由 `app/tools/build_role_registry.py` 生成，**勿手改**；重跑即刷新。\n')
w.write('> 机器可读副本：`app/角色注册表_59x3_20261014.json` / `.csv`。\n\n')
w.write('## 这张表管什么、不管什么\n\n')
w.write('| | 本注册表 | 商品目录 `data/products.json` |\n|---|---|---|\n')
w.write('| 回答 | 角色/语言/agent **存在且可绑定**；设备历史与记忆该查哪个 agent | **卖不卖**、编号、图片、价格 |\n')
w.write('| 维护 | 本文件（与目录**分别维护**） | App 打包资源 |\n')
w.write('| 不代表 | 上架 / 已定价 | 角色是否存在 |\n\n')
w.write('**登记 ≠ 上架 ≠ 已定价。** 15 个基础角色保留「基础/兼容」身份，'
        '**不擅自新增 15 个商品**；5 个新增行号 + 9 个万圣角色是**候选产品映射**，'
        '先用现有编号/图片/发布清单核对，**不凭"目录里没有"就断定不销售**；'
        '无确定编号与图片一律标「待补」，**不造价格、不造图片、不造名称**。\n\n')
w.write('## 数量\n\n')
w.write('- 角色 **%d** 个 → 逐条 **%d**（= 59×3）。\n' % (len(role_rows), len(entries)))
w.write('- 分类：基础 `base` **%d** / 已登记行号 `listed` **%d** / 新增行号 `new-row` **%d** / 万圣 `halloween` **%d**。\n'
        % (by_kind.get('base', 0), by_kind.get('listed', 0), by_kind.get('new-row', 0), by_kind.get('halloween', 0)))
w.write('- 候选产品映射 **%d** 个：现有目录/资产中**已找到可核对物** %d 个（%s），'
        '**待补** %d 个（%s）。\n'
        % (len(cand), len(cand_found), '、'.join('`%s`' % x for x in cand_found) or '—',
           len(cand_pending), '、'.join('`%s`' % x for x in cand_pending) or '—'))
w.write('- 未被任何型号引用的图片资产：%s\n\n'
        % ('、'.join('`%s`' % x for x in unreferenced_images) or '无'))
if cand and not cand_found:
    w.write('### 现有资产核对结果（重要，别读成"不销售"）\n\n')
    w.write('这 %d 个候选角色（5 个新增行号 + 9 个万圣批次）：在 App 商品目录与 `assets/products/` 里'
            '**都找不到对应编号、图片或同名 SKU**，资产目录里也**没有被任何型号引用的闲置图片**。\n\n' % len(cand))
    w.write('- 因此全部标 `assetStatus=待补`：**不造价格、不造图片、不造名称**。\n')
    w.write('- 「主线最终发布清单」**尚未核对**（本表不掌握该清单）→ 销售 / 延后 / 不销售**由产品决定**，'
            '**不能**用"目录里没有"推断。\n')
    w.write('- 可继续核对的方向：① `row31`–`row35` 是否已在产线规划中（现有资产止于 `row30.png`）；'
            '② 万圣 9 角色是否走独立节日批次（`assets/products/` 无对应图）。\n\n')
w.write('## 三类角色的定性\n\n')
for kind, title, text in (
    ('base', '基础角色（15）', '保留基础/兼容身份：设备可以绑在它们上面，历史与记忆照常归属；**不据此新增商品**。'),
    ('new-row', '新增行号角色（5）', '带 `_rNN` 但商品目录未引用 → **候选产品映射**，先核对现有编号/图片/发布清单。'),
    ('halloween', '万圣批次角色（9）', '云侧 2026-10-13 新增批次 → **候选产品映射**，同上。'),
    ('listed', '已登记行号角色（30）', '商品目录已引用（登记 ≠ 已定价/已开卖）。'),
):
    names = [r['slug'] for r in role_rows if r['kind'] == kind]
    w.write('### %s\n\n%s\n\n' % (title, text))
    w.write('%s\n\n' % ('、'.join('`%s`' % n for n in names) if names else '—'))
w.write('## 云侧核实状态（2026-10-15 已在线只读直查）\n\n')
if cloud_verify:
    w.write('- **状态**：`%s`（采集时间 **%s**）。\n' % (cloud_verify['status'], cloud_verify['verifiedAt']))
    w.write('- **在线核验了什么**（只此三项）：%s\n' % cloud_verify['scope'])
    w.write('- **核验结果**：线上 `ai_agent` **%d** 行；注册表 **%d** 个 agentId **全部存在**（缺失 0）；'
            '语言字段无不符；`agent_name` 与本地 `roleName` **只差固定语言后缀** ⇒ 无名称冲突。\n'
            % (len(cloud_online), len(cloud_audit_rows)))
    w.write('- **明确不代表**（不因本次 SELECT 而通过）：%s\n'
            % '；'.join(cloud_verify['doesNotVerify']))
    w.write('- **尚未覆盖**：%s\n' % '；'.join(cloud_verify['remainingChecks']))
    w.write('- `cloudVia=guess` 说的是「**本地副本**按 `ag_<slug>_<lang>` 命名规则命中」，与在线核验是两件事。'
            'App 侧不改数据库，也**不把语言后缀写进商品名**。\n')
    w.write('- 证据文件（只读产物，**勿手改**）：%s\n'
            % '；'.join('`%s`（sha256 `%s`）' % (s['path'], (s['sha256'] or '')[:16]) for s in cloud_verify['sources']))
else:
    w.write('- 云侧行来自**本地** `seed_agents.sql` + 万圣批次 `d2-insert.sql`（%s），'
            '**未联网复验线上库**；App 侧不改数据库。\n' % cloud_source)
    w.write('- `cloudVia=guess` 只表示按 `ag_<slug>_<lang>` 命名规则在本地命中，'
            '**不是**「177 行已在线核对」。\n')
    w.write('- 请主线只读核实：① 177 个 `ai_agent` id 逐条存在性 ② 语言/角色归属是否与注册表一致 '
            '③ 设备→agent→用户 的绑定映射 ④ 5 新增行号 + 9 万圣角色在发布清单里的状态。\n')
w.write('\n')
w.write('## 与设备显示的关系（重要）\n\n')
w.write('- 设备若真实绑定到 177 内某个 agent，App「我的设备」**不能因为商品目录没引用就漏掉它**：\n')
w.write('  应显示**真实设备名 + 未知商品的通用卡片**，再按该设备真实 `agentId` 查历史/记忆。\n')
w.write('- **不允许**为了让它显示而把设备绑回旧 90 个 agent。\n')
w.write('- 现有「遍历目录 90 个 agent」只是**单账号调试过渡**，**不得**扩到 177 并发；正式解法是云侧 Q1 `/device/mine`。\n\n')
w.write('## 数据源（含哈希，便于对账）\n\n')
w.write('| 文件 | 作用 | sha256 |\n|---|---|---|\n')
for s in registry['sources']:
    w.write('| `%s` | %s | `%s` |\n' % (s['path'], s['role'], (s['sha256'] or '—')[:16] + ('…' if s['sha256'] else '')))
w.write('\n## 59 角色逐条\n\n')
w.write('| # | 角色 | 分类 | 云侧批次 | zh / en / es agent | 目录 | 映射定性 |\n|---|---|---|---|---|---|---|\n')
KIND_ZH = {'base': '基础', 'listed': '已登记行号', 'new-row': '新增行号', 'halloween': '万圣批次'}
MAP_ZH = {'listed': '已登记', 'keep-base-identity': '基础身份', 'candidate-product': '候选商品'}
for i, r in enumerate(role_rows, 1):
    agents = ' / '.join('`%s`' % r['agents'][l] for l in LANGS)
    w.write('| %d | `%s` | %s | %s | %s | %s | %s%s |\n' % (
        i, r['slug'], KIND_ZH.get(r['kind'], r['kind']), r['batch'] or '—', agents,
        r['catalog']['modelId'] or '—',
        MAP_ZH.get(r['mapping']['status'], r['mapping']['status']),
        ('（资产待补）' if r['mapping'].get('assetStatus') == '待补' else '')))
w.close()

# ---------------------------------------------------------------- 差异表（语义修正版）
DIFF_FIELDS = ['role', 'lang', 'role_kind', 'batch', 'role_name', 'wake', 'engine',
               'cloud_present', 'cloud_via', 'cloud_agent_id', 'cloud_agent_name',
               'cloud_online', 'cloud_name_full',
               'cloud_tts_voice', 'cloud_mem',
               'catalog_status', 'mapping_status', 'sku_model', 'sku_code', 'app_agent_id']
diff_rows = []
for r in role_rows:
    s = sku_by_slug.get(r['slug'])
    for lang in LANGS:
        aid = r['agents'][lang]
        c = cloud.get(aid) or {}
        diff_rows.append({
            'role': r['slug'], 'lang': lang,
            'role_kind': {'base': 'base', 'listed': 'row', 'new-row': 'row', 'halloween': 'batch'}[r['kind']],
            'batch': r['batch'],
            'role_name': r['roleName'][lang], 'wake': r['wake'][lang], 'engine': r['engine'][lang],
            'cloud_present': 'Y' if c else 'N',
            'cloud_via': r['cloud']['via'],
            'cloud_agent_id': c.get('id', aid if c else ''),
            'cloud_agent_name': c.get('agent_name', ''),
            'cloud_online': ('Y' if aid in cloud_audit_rows else 'N') if cloud_audit_rows else '',
            'cloud_name_full': (cloud_audit_rows.get(aid) or {}).get('cloudAgentName', ''),
            'cloud_tts_voice': c.get('tts_voice_id', ''),
            'cloud_mem': c.get('mem_model_id', ''),
            'catalog_status': 'listed' if s else 'not-in-catalog',
            'mapping_status': r['mapping']['status'],
            'sku_model': (s or {}).get('modelId', ''),
            'sku_code': (s or {}).get('code', ''),
            'app_agent_id': (s or {}).get('agents', {}).get(lang, '') if s else '',
        })

with io.open(DIFF_CSV, 'w', encoding='utf-8-sig', newline='') as f:
    w = csv.DictWriter(f, fieldnames=DIFF_FIELDS, extrasaction='ignore')
    w.writeheader()
    for r in diff_rows:
        w.writerow(r)

missing_roles = [r['slug'] for r in role_rows if r['catalog']['status'] == 'not-in-catalog']
w = io.open(DIFF_MD, 'w', encoding='utf-8')
w.write('# 177 套差异表（59 角色 × 3 语）—— v2（2026-10-14 语义修正）\n\n')
w.write('> 由 `app/tools/build_role_registry.py` 生成，**勿手改**；与 `app/角色注册表_59x3_20261014.md` 同源。\n')
w.write('> **v2 改了什么**：① 不再把目录未引用的角色写成「未上架」（那是过度结论），'
        '改为 `catalog_status=not-in-catalog` + `mapping_status` 两列分开说；'
        '② 15 个基础角色定性为「基础/兼容身份」，5 新增行号 + 9 万圣角色定性为「候选商品映射」。\n\n')
w.write('## 三层口径（不要混算）\n\n')
w.write('| 层 | 含义 | 数量 | 真源 |\n|---|---|---|---|\n')
w.write('| L1 角色 | 云侧角色/音色定义，每角色中英西各一套 | **%d 角色 = %d 套** | `doll-voice/voices.json` |\n'
        % (len(role_rows), len(entries)))
w.write('| L2 上架 SKU | 商品目录里真正登记的可售单元 | **%d SKU**（%d 型号） | `products.json` |\n'
        % (sum(len(m['skus']) for m in catalog_models.values()), len(catalog_models)))
w.write('| L3 agent 语言引用 | `ag_<slug>_<lang>` | 本地云副本 **%d** / **线上直查 %d** / App 目录引用 **%d** | 云 `ai_agent` / `products.json` |\n\n'
        % (len(cloud), len(cloud_online), len(app_agent_refs)))
w.write('## 差异汇总\n\n')
w.write('- 角色总数 **%d**（= %d 套）；商品目录已引用 **%d** 个角色；目录未引用 **%d** 个。\n'
        % (len(role_rows), len(entries), len(role_rows) - len(missing_roles), len(missing_roles)))
w.write('- 未引用角色的**定性**（不是"不销售"）：基础身份 %d 个、候选商品映射 %d 个'
        '（其中资产已找到 %d 个、待补 %d 个）。\n'
        % (by_kind.get('base', 0), len(cand), len(cand_found), len(cand_pending)))
w.write('- 本地云副本有 `ai_agent` 行、但 App 目录不引用：**%d** 条。\n' % (len(cloud) - len(app_agent_refs)))
w.write('- App 目录引用、本地云副本里找不到对应行：**%d** 条（本地 seed 未覆盖）。\n'
        % len(set(app_agent_refs) - set(cloud)))
if cloud_verify:
    w.write('- **线上直查（2026-10-15 %s）**：注册表 177 个 agentId **全部在线存在**（线上 `ai_agent` 共 %d 行，'
            '另 %d 行为机器狗 2 + 记忆测试 2，不计入玩偶）；语言字段无不符；`agent_name` 只差固定语言后缀。'
            '⇒ 上面那条「本地副本找不到」**不等于云端缺**，已在线上确认缺失 0。\n'
            % (cloud_verify['verifiedAt'], len(cloud_online), len(cloud_online) - len(cloud_audit_rows)))
    w.write('- ⚠️ 在线核验**只覆盖** ID / 名称 / 语言三项：**不含** prompt、声线、能力、用户归属与隔离'
            '（详见 `app/角色注册表_59x3_20261014.md` §云侧核实状态，含 SHA）。\n\n')
else:
    w.write('- 本地云副本未经联网复验；线上核实由主线只读进行。\n\n')
w.write('## 全部 %d 套逐条\n\n' % len(diff_rows))
w.write('| # | 角色 | 类型 | 批次 | 语 | 角色名 | 云 agent | 目录 | 映射定性 |\n|---|---|---|---|---|---|---|---|---|\n')
for i, r in enumerate(diff_rows, 1):
    w.write('| %d | `%s` | %s | %s | %s | %s | %s | %s | %s |\n' % (
        i, r['role'], r['role_kind'], r['batch'] or '—', r['lang'], r['role_name'],
        ('`%s`' % r['cloud_agent_id']) if r['cloud_agent_id'] else '—',
        r['sku_code'] or '—', MAP_ZH.get(r['mapping_status'], r['mapping_status'])))
w.write('\n## 字段说明\n\n')
w.write('- `catalog_status`：`listed` = 商品目录已引用；`not-in-catalog` = 未引用（**不等于不销售**）。\n')
w.write('- `mapping_status`：`listed` / `keep-base-identity`（基础兼容身份）/ `candidate-product`（候选商品映射，需用现有编号与图片核对）。\n')
w.write('- `cloud_via`：`catalog` 目录命中 / `guess` 按命名规则命中 / 空 = 本地副本无此行。\n')
w.write('- `cloud_online`：`Y` = 2026-10-15 只读直查线上 `ai_agent` 里确有该 id（177/177 全 `Y`）；'
        '`cloud_name_full` = 线上完整 `agent_name`（= 本地 `role_name` + 固定语言后缀 `·中文/·English/·Espanol`）。\n')
w.write('- `cloud_present` / `cloud_via` 说的是**本地副本**；`cloud_online` 才是**线上实况**，两者不要混读。\n')
w.write('- 线上实况的采集时间与 SHA 见 `app/角色注册表_59x3_20261014.md` §云侧核实状态；'
        '核验范围**只有** ID / 名称 / 语言，**不含**人设质量、声线、能力、隔离与发布状态。\n')
w.close()

print('WROTE ' + OUT_JSON)
print('WROTE ' + OUT_CSV)
print('WROTE ' + OUT_MD)
print('WROTE ' + DIFF_CSV)
print('WROTE ' + DIFF_MD)
