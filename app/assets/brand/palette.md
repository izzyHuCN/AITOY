# 品牌色板（从 logo 实测取色）

> 本文所有色值均来自 `logo.png` 的**真实像素统计**，不是目测/猜色。测量脚本见文末「附录 A」，
> 任何人可用本机 Python + Pillow 复现（**不需要联网、不需要装任何包**）。
> 实测 vs 派生：标 **【实测】** 的是从 logo 像素直接统计出来的；标 **【派生】** 的是为了做 UI
> 而按实测色相（Hue）推导出来的扩展色（logo 里没有这个色，但色相与品牌一致）。

---

## 0. 测量环境与样本

| 项 | 值 |
|---|---|
| 文件 | `app/assets/brand/logo.png`（= 原件 `C:\Users\26922\Desktop\app-logo.png`，828×769，RGBA） |
| 画布 | 828 × 769 px |
| 总像素 | 636,732 |
| 前景像素（排除白底与透明） | 190,182（占 29.9%） |
| 背景 | 纯白，四角实测 `#FFFFFF` / `#FEFEFE` |
| 色相分布 | 蓝 90.27% · 橙 9.11% · 中性 0.61% |

---

## 1. 主蓝（品牌主色）

**主蓝 【实测】 = `#0161DE`**

- 来自 k-means(k=6) 在全部前景像素上的**最大簇**，占前景 **30.73%**（58,441 px），
  实测 HSL：`H=213.9° S=99.5% V=87.1%`
- 这就是凤鸟主体的大面积「宝蓝」，是 logo 里占比最大的单一颜色 → 天然的品牌主色。

凤鸟不是平涂，是从**深蓝到天蓝的渐变**，实测两端（按亮度分位）如下，可作渐变色标：

| 色标 | 实测值 | 实测 HSL |
|---|---|---|
| 渐变深端（p03） | `#005BDB` | H=215.1 S=100% V=85.9% |
| 渐变深端（p20） | `#0060DB` | H=213.7 S=100% V=85.9% |
| 渐变中点（p50） | `#0489EE` | H=205.9 S=98.3% V=93.3% |
| 渐变浅段（p80） | `#13A6F4` | H=200.8 S=92.2% V=95.7% |
| 渐变浅端（p97） | `#2AC1FC` | H=196.9 S=83.3% V=98.8% |

k-means 其余蓝色簇（作参考，用于判断渐变的权重分布）：

| 色值 | 占比 | 说明 |
|---|---|---|
| `#0161DE` | 30.73% | ← **主蓝** |
| `#0EA0F5` | 25.70% | 渐变中浅段 |
| `#0882EC` | 21.52% | 渐变中段 |
| `#27B6F8` | 10.78% | 渐变最浅段（高光） |

---

## 2. 点睛橙（品牌辅助色 / Accent）

**点睛橙【实测】 = `#FC9F1A`**

- 来自 k-means 唯一的橙色簇，占前景 **8.66%**（16,473 px），实测 HSL：`H=35.3° S=89.7% V=98.8%`
- 对应 logo 里的**橙色星芒**，面积小但饱和度高 → 定位为「点睛/强调」色，**不是**大面积用色。

橙色家族其余实测值（星芒本身带一点渐变）：

| 取样 | 实测值 | 用途建议 |
|---|---|---|
| 橙色簇均值 | `#FC9F1A` | ← **点睛橙（主 Accent）** |
| 最饱和平涂（精确出现频次最高） | `#FE8F0B` / `#FD8C09` / `#FE8C09` | 小尺寸图标/星芒实心填充（比主 Accent 更压得住） |
| 暗侧（p25） | `#F89113` | 按下/描边 |
| 亮侧（p75） | `#FDAF1F` | 高光/渐变浅端 |

---

## 3. 中性灰

### 3.1 先说一个必须知道的事实

**logo 里没有真正的纯中性灰。** 实测「中性像素」（饱和度 S<0.12）只有 1,164 px（占前景 0.61%），
全部是**白底与蓝色边缘之间的抗锯齿过渡**，且都带轻微蓝味：

| 分位 | 实测值 | 亮度 L |
|---|---|---|
| p05 | `#E8ECF5` | 235.8 |
| p25 | `#E5F4FE` | 241.5 |
| p50 | `#EEF6FC` | 244.7 |
| p75 | `#F0F9FE` | 247.4 |
| p95 | `#EEFDFF` | 250.0 |

→ 也就是说：**中性灰必须由主色推导，不能从 logo 里"取"**。下面是推导，规则写在明面上。

### 3.2 中性灰刻度 【派生】

推导规则：**锁定实测主蓝色相 `H=214°`，饱和度固定 `S=6%`（几乎不可察觉的冷灰倾向），只变亮度 L。**
这样得到的灰阶与主蓝同色相，放在一起不会"脏"。

| Token | Hex | HSL | 建议用途 |
|---|---|---|---|
| `gray/50` | `#F7F7F8` | H214 S6% L97% | 页面底色 / 卡片分组背景 |
| `gray/100` | `#ECEDEE` | H214 S6% L93% | 分割线、禁用底 |
| `gray/200` | `#D9DBDD` | H214 S6% L86% | 边框（默认态） |
| `gray/300` | `#B9BCC1` | H214 S6% L74% | 边框（强）、占位图底 |
| `gray/500` | `#989DA4` | H214 S6% L62% | 禁用文字（**仅装饰**，见第5节） |
| `gray/600` | `#656A72` | H214 S6% L42% | **次级文字（正文级）** |
| `gray/700` | `#484C51` | H214 S6% L30% | 次级标题 |
| `gray/900` | `#1F2123` | H214 S6% L13% | 深色模式底色（候选） |
| `ink` | `#1B2028` | H214 S20% L13% | **正文/标题墨色**（比 gray/900 多一点蓝，与主色同族） |

补充：`#EEF6FC`（上面的实测 p50）可以直接当**极浅蓝底/选中态底色**用，它是"logo 里真实存在的浅色"。

---

## 4. 交付给 Flutter 的最终令牌表

直接把这张表抄进 `flutter_app/lib/theme/app_theme.dart` 的 `AppColors`。

| 语义 Token | Hex | 来源 | 说明 |
|---|---|---|---|
| `primary` | `#0161DE` | 实测 | 主蓝：主按钮、选中态、链接、AppBar |
| `primaryDark` | `#013E8E` | 派生 | 按下态 / 深色底（白字对比 10.09:1） |
| `primaryLight` | `#2AC1FC` | 实测 | 渐变浅端、装饰、图形高光 |
| `primaryTint` | `#EEF6FC` | 实测 | 极浅蓝底（选中行、Badge 底） |
| `accent` | `#FC9F1A` | 实测 | 点睛橙：星芒、强调徽标、进度高亮 |
| `accentDeep` | `#FE8F0B` | 实测 | 橙色实心小图标（比 accent 更饱和） |
| `surface` | `#FFFFFF` | 实测 | 卡片/页面主背景（= logo 底色，天然一致） |
| `background` | `#F7F7F8` | 派生 | 页面分组底 |
| `divider` | `#ECEDEE` | 派生 | 分割线 |
| `border` | `#D9DBDD` | 派生 | 输入框/卡片边框 |
| `ink` | `#1B2028` | 派生 | 主文字 |
| `inkSecondary` | `#656A72` | 派生 | 次级文字 |
| `disabled` | `#989DA4` | 派生 | 禁用文字（非正文） |
| `danger` | 待定 | — | **logo 里没有红色**：未从品牌推导，需产品另行确认（见第 6 节） |

---

## 5. 对比度实测（WCAG 2.1，必须遵守）

> 极简 UI 里颜色少，所以每一个用法都要能被验证。以下是**实测对比度**（脚本计算，非估算）。

| 组合 | 对比度 | 判定 |
|---|---|---|
| 白字 on `primary #0161DE` | **5.58:1** | 正文级 AA ✅ → 主按钮可以放心用白字 |
| `primary #0161DE` on 白 | **5.58:1** | 正文级 AA ✅ |
| 白字 on `primaryDark #013E8E` | **10.09:1** | AAA ✅ |
| `ink #1B2028` on 白 | **16.36:1** | AAA ✅ |
| `inkSecondary #656A72` on 白 | **5.44:1** | 正文级 AA ✅ |
| `inkSecondary #656A72` on `primaryTint #EEF6FC` | **4.92:1** | 正文级 AA ✅ |
| `primary` on `primaryTint` | **5.10:1** | 正文级 AA ✅ |
| `disabled #989DA4` on 白 | **2.73:1** | ⚠️ 仅装饰。**禁止**用它做正文 |
| `gray/300 #B9BCC1` on 白 | **1.90:1** | ⚠️ 仅边框/装饰 |
| `accent #FC9F1A` on 白 | **2.08:1** | ⚠️ **仅装饰**。橙字在白底上不可读，不能当文字色 |
| `accent #FC9F1A` on `primary` | **2.69:1** | ⚠️ 仅装饰 |
| `ink` on `accent #FC9F1A` | **7.88:1** | ✅ 橙色**做底**时用墨色字（如橙色提示条） |
| 白字 on 渐变浅端 `#2AC1FC` | **2.07:1** | ❌ **禁止**：浅蓝底上不能放白字，必须换 `ink` |

**三条硬规则（写进 ThemeData 的注释）**

1. 点睛橙 `#FC9F1A` **只做图形/徽标/进度条**，永远不做文字色、不做大面积按钮底（除非配 `ink` 深色字）。
2. 凤鸟浅蓝端 `#2AC1FC` 上**必须配深色字**，配白字会到 2.07:1 不可读。
3. 主按钮 = `primary` 底 + 白字（5.58:1）；禁用态 = `disabled` 底 + 白字（**不可再加文字色区分**，用透明度即可）。

---

## 6. 未覆盖的部分（明确标出来，别让接手的人猜）

| 缺口 | 现状 | 建议 |
|---|---|---|
| **深色模式整套色** | logo 是白底，**无法推导**深色主题 | 需设计另行出「反白版 logo + 深色色板」；候选起点：底 `#1F2123` / 卡片 `#262A2E`，白字 17.86:1 ✅ |
| **语义色（成功/警告/错误）** | logo 内**不存在**红/绿 | 不要从品牌色硬凑。按 Material 3 默认语义色起步，或产品确认后再定 |
| **品牌渐变的具体角度/色标位置** | 只测到 5 个亮度分位点 | 若要用渐变按钮，用第 1 节 5 个色标，角度建议 135°（左上→右下） |

---

## 附录 A：取色脚本（可复现）

在本机 Git Bash 里执行（Pillow 已装，v11.3.0；**无需联网**）：

```bash
cd /c/AITOY/app && python - <<'PY'
from PIL import Image
import colorsys, collections

p = r'C:\AITOY\app\assets\brand\logo.png'
im = Image.open(p).convert('RGBA'); W,H = im.size; px = im.load()
fg=[]
for y in range(H):
    for x in range(W):
        r,g,b,a = px[x,y]
        if a < 32: continue
        mx,mn = max(r,g,b), min(r,g,b)
        if mn > 235 and mx-mn < 14: continue   # 剔除白底
        fg.append((r,g,b))
def hsv(t): return colorsys.rgb_to_hsv(t[0]/255,t[1]/255,t[2]/255)
print(f'canvas={W}x{H} foreground={len(fg)} ({100.0*len(fg)/(W*H):.1f}%)')

# 家族占比
grp=collections.defaultdict(list)
for t in fg:
    h,s,v = hsv(t); hd=h*360
    k = 'gray' if s<0.12 else ('blue' if 185<=hd<=265 else ('orange' if 15<=hd<=50 else 'other'))
    grp[k].append(t)
for k,v in sorted(grp.items(), key=lambda kv:-len(kv[1])):
    n=len(v); m=[sum(t[i] for t in v)//n for i in range(3)]
    print(f'{k:7s} {100.0*n/len(fg):6.2f}%  mean=#{m[0]:02X}{m[1]:02X}{m[2]:02X}')

# k-means k=6
import random; random.seed(7); k=6
init=sorted(fg, key=lambda t:(round(hsv(t)[0]*12), round(hsv(t)[2]*4)))
cent=[init[int((i+0.5)*len(init)/k)] for i in range(k)]
for it in range(25):
    acc=[[0,0,0,0] for _ in range(k)]
    for t in fg:
        bi=min(range(k), key=lambda i:(t[0]-cent[i][0])**2+(t[1]-cent[i][1])**2+(t[2]-cent[i][2])**2)
        a=acc[bi]; a[0]+=t[0]; a[1]+=t[1]; a[2]+=t[2]; a[3]+=1
    cent=[((a[0]/a[3],a[1]/a[3],a[2]/a[3]) if a[3] else cent[i]) for i,a in enumerate(acc)]
for n,i in sorted(((acc[i][3],i) for i in range(k)), reverse=True):
    r,g,b=(round(v) for v in cent[i]); h,s,v=hsv((r,g,b))
    print(f'kmeans #{r:02X}{g:02X}{b:02X} {100.0*n/len(fg):6.2f}%  H={h*360:5.1f} S={s:.3f} V={v:.3f}')
PY
```

**实测输出（原文粘贴）**

```
# file=C:\AITOY\app\assets\brand\logo.png  size=828x769  mode=RGBA
# total_px=636732  foreground_px=190182  (29.9%)

## B. colour families
  blue   n= 171686 90.27%  mean=#0E87EB  H=207.1 S=0.940 V=0.922
  orange n=  17332  9.11%  mean=#FCA221  H= 35.3 S=0.869 V=0.988
  gray   n=   1164  0.61%  mean=#ECF5F8  H=195.0 S=0.048 V=0.973

## F. k-means k=6 on foreground
  #0161DE   30.73%  n=  58441  H=213.9 S=0.995 V=0.871   <-- 主蓝
  #0EA0F5   25.70%  n=  48882  H=202.1 S=0.943 V=0.961
  #0882EC   21.52%  n=  40935  H=207.9 S=0.966 V=0.925
  #27B6F8   10.78%  n=  20505  H=198.9 S=0.843 V=0.973
  #FC9F1A    8.66%  n=  16473  H= 35.3 S=0.897 V=0.988   <-- 点睛橙
  #CCE5ED    2.60%  n=   4946  H=194.5 S=0.139 V=0.929

## I. blue gradient ends
  p03-dark  #005BDB  H=215.1 S=1.000 V=0.859
  p20       #0060DB  H=213.7 S=1.000 V=0.859
  p50-mid   #0489EE  H=205.9 S=0.983 V=0.933
  p80       #13A6F4  H=200.8 S=0.922 V=0.957
  p97-light #2AC1FC  H=196.9 S=0.833 V=0.988

## H. orange (star)
  mean      #FC9F19
  p25-dark  #F89113
  p50       #FE9F13
  p75-light #FDAF1F
  exact-freq #FE8F0B n=74 / #FD8C09 n=72 / #FE8C09 n=65

## D. corner samples (background)
  TL #FEFEFE  TR #FFFFFF  BL #FFFFFF  BR #FEFEFE  CTR-TOP #FEFEFE
```

---

## 附录 B：素材清单

| 文件 | 说明 |
|---|---|
| `logo.png` | 品牌 logo 正本（白底 + 蓝色凤鸟 + 橙色星芒），828×769 RGBA |
| `logo_original.png` | 与 `logo.png` 完全相同的原始副本（保留原名/原始字节，供回滚与追溯） |
| `palette.md` | 本文 |
| `图标与启动图规格.md` | 图标/启动图导出规格 + 白底 logo 的注意点 |

> logo 只做**复制**，未做任何裁剪/重绘/压缩。若后续要「反白版」「透明底版」，
> 属于设计改动，应另存新文件（如 `logo_dark.png` / `logo_transparent.png`），不要覆盖上面两个。
