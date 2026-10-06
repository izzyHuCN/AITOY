/* AI 智能玩偶 · 个性化配置方案 —— docx 生成器
 * 封面：design-system.md R4（Top Color Block）+ GO-1 Graphite Orange
 * 正文：Profile A（SimSun 正文 / SimHei 标题），成熟度图例四标记
 * 客户视角：全文不出现引脚 / GPIO / 固件 / 参数 / 协议 / 波特率 / 型号代号
 */
const fs = require("fs");
const path = require("path");
const {
  Document, Packer, Paragraph, TextRun, Table, TableRow, TableCell, ImageRun,
  Header, Footer, PageNumber, NumberFormat, AlignmentType, HeadingLevel,
  WidthType, BorderStyle, ShadingType, TableLayoutType, SectionType, PageBreak,
} = require("docx");

// ────────────────────────────── 调色板（GO-1 Graphite Orange） ──────────────────────────────
const P = {
  bg: "1A2330", primary: "FFFFFF", accent: "D4875A",
  cover: { titleColor: "FFFFFF", subtitleColor: "B0B8C0", metaColor: "90989F", footerColor: "687078" },
  table: { headerBg: "D4875A", headerText: "FFFFFF", accentLine: "D4875A", innerLine: "DDD0C8", surface: "F8F0EB" },
};
const INK = "1A2330";        // 深墨：标题 / 强调
const BODY = "000000";       // 正文纯黑（Profile A）
const SEC = "6E6560";        // 辅助灰
const HINT = "90989F";       // 更浅的灰（图注）
const LINE = "DDD0C8";       // 表格内线
const SURF = "F8F0EB";       // 浅底（表格斑马 / 卡片）
const ACC = P.accent;

const OUT = "C:\\AITOY\\doll-product\\AI智能玩偶_个性化配置方案_20261002.docx";
const IMG_DIR = "C:\\AITOY\\_archive\\sku-imgs";
const LOGO = "C:\\AITOY\\app\\assets\\brand\\logo.png";

// ────────────────────────────── 字体 ──────────────────────────────
const F_BODY = { ascii: "Calibri", eastAsia: "SimSun" };
const F_HEAD = { ascii: "Calibri", eastAsia: "SimHei" };
const F_UI = { ascii: "Calibri", eastAsia: "Microsoft YaHei" };

// ────────────────────────────── 边框常量 ──────────────────────────────
const NB = { style: BorderStyle.NONE, size: 0, color: "FFFFFF" };
const noBorders = { top: NB, bottom: NB, left: NB, right: NB };
const allNoBorders = { top: NB, bottom: NB, left: NB, right: NB, insideHorizontal: NB, insideVertical: NB };

// ────────────────────────────── 封面计算函数（design-system.md 原样） ──────────────────────────────
function splitTitleLines(title, charsPerLine) {
  if (title.length <= charsPerLine) return [title];
  const breakAfter = new Set([..."，。、；：！？", ..."的与和及之在于为", ..."-_—–·/", ..." \t"]);
  const lines = [];
  let remaining = title;
  while (remaining.length > charsPerLine) {
    let breakAt = -1;
    for (let i = charsPerLine; i >= Math.floor(charsPerLine * 0.6); i--) {
      if (i < remaining.length && breakAfter.has(remaining[i - 1])) { breakAt = i; break; }
    }
    if (breakAt === -1) {
      const limit = Math.min(remaining.length, Math.ceil(charsPerLine * 1.3));
      for (let i = charsPerLine + 1; i < limit; i++) {
        if (breakAfter.has(remaining[i - 1])) { breakAt = i; break; }
      }
    }
    if (breakAt === -1) {
      breakAt = charsPerLine;
      const prevChar = remaining[breakAt - 1], nextChar = remaining[breakAt];
      if (prevChar && nextChar && !breakAfter.has(prevChar) && !breakAfter.has(nextChar) &&
          /[\u4e00-\u9fff]/.test(prevChar) && /[\u4e00-\u9fff]/.test(nextChar)) breakAt = breakAt - 1;
    }
    lines.push(remaining.slice(0, breakAt).trim());
    remaining = remaining.slice(breakAt).trim();
  }
  if (remaining) lines.push(remaining);
  if (lines.length > 1 && lines[lines.length - 1].length <= 2) {
    const last = lines.pop();
    lines[lines.length - 1] += last;
  }
  return lines;
}

function calcTitleLayout(title, maxWidthTwips, preferredPt = 40, minPt = 24) {
  const charWidth = (pt) => pt * 20;
  const charsPerLine = (pt) => Math.floor(maxWidthTwips / charWidth(pt));
  let titlePt = preferredPt, lines;
  while (titlePt >= minPt) {
    const cpl = charsPerLine(titlePt);
    if (cpl < 2) { titlePt -= 2; continue; }
    lines = splitTitleLines(title, cpl);
    if (lines.length <= 3) break;
    titlePt -= 2;
  }
  if (!lines || lines.length > 3) {
    lines = splitTitleLines(title, charsPerLine(minPt));
    titlePt = minPt;
  }
  return { titlePt, titleLines: lines };
}

const emptyPara = () => new Paragraph({ children: [], spacing: { line: 312 } });

// ────────────────────────────── 封面：R4 Top Color Block + 公司 logo ──────────────────────────────
function buildCoverR4(config) {
  const CP = config.palette;
  const padL = 1200, padR = 800;
  const availableWidth = 11906 - padL - padR;

  const { titlePt, titleLines } = calcTitleLayout(config.title, availableWidth, 40, 26);
  const titleSize = titlePt * 2;

  const titleBlockHeight = titleLines.length * (titlePt * 23 + 200);
  const englishLabelH = config.englishLabel ? (9 * 23 + 500) : 0;
  const subtitleH = config.subtitle ? (12 * 23 + 200) : 0;
  const upperContentH = englishLabelH + titleBlockHeight + subtitleH;
  const UPPER_MIN = 7500;
  const UPPER_H = Math.max(UPPER_MIN, upperContentH + 1500 + 800);
  const DIVIDER_H = 60;

  const contentEstimate =
    (config.englishLabel ? (9 * 23 + 500) : 0) +
    titleLines.length * (titlePt * 23 + 200) +
    (config.subtitle ? (12 * 23 + 200) : 0);
  const spacerIntrinsic = 280;
  const topSpacing = Math.max(UPPER_H - contentEstimate - spacerIntrinsic - 800, 400);

  // ── 上部深色块（嵌套表，精确高度） ──
  const upperBlock = new Table({
    width: { size: 100, type: WidthType.PERCENTAGE },
    layout: TableLayoutType.FIXED,
    borders: allNoBorders,
    rows: [new TableRow({
      height: { value: UPPER_H, rule: "exact" },
      children: [new TableCell({
        shading: { type: ShadingType.CLEAR, fill: CP.bg }, borders: noBorders,
        verticalAlign: "top",
        margins: { left: padL, right: padR },
        children: [
          new Paragraph({ spacing: { before: topSpacing, line: 312 } }),
          config.englishLabel ? new Paragraph({
            spacing: { after: 500, line: 312 },
            children: [new TextRun({
              text: config.englishLabel.split("").join(" "), size: 18, color: CP.accent,
              font: { ascii: "Calibri" }, characterSpacing: 60,
            })],
          }) : null,
          ...titleLines.map((line, i) => new Paragraph({
            spacing: { after: i < titleLines.length - 1 ? 100 : 200, line: Math.ceil(titlePt * 23), lineRule: "atLeast" },
            children: [new TextRun({ text: line, size: titleSize, bold: true, color: CP.cover.titleColor, font: F_HEAD })],
          })),
          config.subtitle ? new Paragraph({
            spacing: { after: 100, line: 312 },
            children: [new TextRun({ text: config.subtitle, size: 24, color: CP.cover.subtitleColor, font: F_UI })],
          }) : null,
        ].filter(Boolean),
      })],
    })],
  });

  // ── 强调色分隔条 ──
  const divider = new Table({
    width: { size: 100, type: WidthType.PERCENTAGE },
    layout: TableLayoutType.FIXED,
    borders: allNoBorders,
    rows: [new TableRow({
      height: { value: DIVIDER_H, rule: "exact" },
      children: [new TableCell({ borders: noBorders, shading: { type: ShadingType.CLEAR, fill: CP.accent }, children: [emptyPara()] })],
    })],
  });

  // ── 公司 logo（4cm 宽 = 151px @96dpi，保持比例） ──
  const logoBuf = fs.readFileSync(config.logoPath);
  const logoW = 151;
  const logoH = Math.round(logoW * config.logoRatio);
  const lowerContent = [
    new Paragraph({ spacing: { before: 700, line: 312 } }),
    new Paragraph({
      spacing: { before: 0, after: 120, line: 312 },
      children: [new ImageRun({ data: logoBuf, transformation: { width: logoW, height: logoH }, type: "png" })],
    }),
    new Paragraph({ spacing: { before: 0, after: 360, line: 312 } }),
    ...(config.metaLines || []).map(line => new Paragraph({
      indent: { left: padL }, spacing: { after: 100, line: 312 },
      children: [new TextRun({ text: line, size: 28, color: CP.cover.metaColor, font: F_UI })],
    })),
    new Paragraph({ spacing: { before: 1600, line: 312 } }),
    new Paragraph({
      indent: { left: padL },
      spacing: { line: 312 },
      children: [
        new TextRun({ text: config.footerLeft || "", size: 22, color: "909090", font: F_UI }),
        new TextRun({ text: "          " }),
        new TextRun({ text: config.footerRight || "", size: 22, color: "909090", font: F_UI }),
      ],
    }),
  ];

  return [new Table({
    width: { size: 100, type: WidthType.PERCENTAGE },
    layout: TableLayoutType.FIXED,
    borders: allNoBorders,
    rows: [new TableRow({
      height: { value: 16838, rule: "exact" },
      children: [new TableCell({
        shading: { type: ShadingType.CLEAR, fill: "FFFFFF" }, borders: noBorders, verticalAlign: "top",
        children: [upperBlock, divider, ...lowerContent],
      })],
    })],
  })];
}

// ────────────────────────────── 通用段落 / 单元格 ──────────────────────────────
function bodyP(runs, opts = {}) {
  return new Paragraph({
    alignment: opts.align,
    spacing: { before: opts.before || 0, after: opts.after === undefined ? 120 : opts.after, line: 312 },
    indent: opts.indent === undefined ? { firstLine: 480 } : opts.indent,
    keepNext: !!opts.keepNext,
    pageBreakBefore: !!opts.pageBreakBefore,
    border: opts.border,
    children: Array.isArray(runs) ? runs : [runs],
  });
}
function t(text, o = {}) {
  return new TextRun({
    text, size: o.size || 24, bold: !!o.bold, italics: !!o.italics,
    color: o.color || BODY, font: o.font || F_BODY,
  });
}
function cellP(runs, o = {}) {
  return new Paragraph({
    alignment: o.align,
    spacing: { before: o.before === undefined ? 40 : o.before, after: o.after === undefined ? 40 : o.after, line: 312 },
    indent: { firstLine: 0 },
    keepNext: !!o.keepNext,
    children: Array.isArray(runs) ? runs : [runs],
  });
}
function h1(text, pageBreak) {
  return new Paragraph({
    heading: HeadingLevel.HEADING_1,
    pageBreakBefore: !!pageBreak,
    spacing: { before: pageBreak ? 0 : 240, after: 200, line: 312 },
    children: [new TextRun({ text, font: F_HEAD, color: INK })],
  });
}
function h2(text, pageBreak) {
  return new Paragraph({
    heading: HeadingLevel.HEADING_2,
    pageBreakBefore: !!pageBreak,
    spacing: { before: pageBreak ? 0 : 240, after: 160, line: 312 },
    children: [new TextRun({ text, font: F_HEAD, color: INK })],
  });
}
function h3(text) {
  return new Paragraph({
    heading: HeadingLevel.HEADING_3,
    spacing: { before: 200, after: 100, line: 312 },
    children: [new TextRun({ text, font: F_HEAD, color: INK })],
  });
}
// 通用表格外框（横向线）
const tableBorders = {
  top: { style: BorderStyle.SINGLE, size: 2, color: ACC },
  bottom: { style: BorderStyle.SINGLE, size: 2, color: ACC },
  left: NB, right: NB,
  insideHorizontal: { style: BorderStyle.SINGLE, size: 1, color: LINE },
  insideVertical: NB,
};
const CELL_M = { top: 80, bottom: 80, left: 140, right: 140 };

// 内容区可用宽度 = 11906 - 1701 - 1417
const CW = 8788;
function dataTable(cols, rows, opts = {}) {
  const tw = opts.tw || cols.map(() => Math.floor(CW / cols.length));
  const widths = tw;
  const allRows = [];
  if (!opts.headerless) {
    allRows.push(new TableRow({
      tableHeader: true, cantSplit: true,
      children: cols.map((c, i) => new TableCell({
        width: { size: widths[i], type: WidthType.DXA },
        margins: CELL_M,
        shading: { type: ShadingType.CLEAR, fill: P.table.headerBg },
        children: [cellP([new TextRun({ text: c, bold: true, size: 21, color: P.table.headerText, font: F_UI })], { before: 0, after: 0 })],
      })),
    }));
  }
  for (const r of rows) {
    allRows.push(new TableRow({
      cantSplit: true,
      children: r.map((cell, i) => new TableCell({
        width: { size: widths[i], type: WidthType.DXA },
        margins: CELL_M,
        children: [cellP(cell.map(seg => new TextRun({
          text: seg.text, bold: !!seg.bold, size: seg.size || 21,
          color: seg.color || BODY, font: F_UI,
        })), { before: 0, after: 0 })],
      })),
    }));
  }
  return new Table({
    width: { size: CW, type: WidthType.DXA },
    columnWidths: widths,
    layout: TableLayoutType.FIXED,
    borders: tableBorders,
    rows: allRows,
  });
}

// 组标题行（跨列）
function groupRow(text, colCount) {
  return new TableRow({
    cantSplit: true,
    children: [new TableCell({
      columnSpan: colCount,
      width: { size: CW, type: WidthType.DXA },
      margins: { top: 100, bottom: 100, left: 140, right: 140 },
      shading: { type: ShadingType.CLEAR, fill: SURF },
      children: [cellP([new TextRun({ text, bold: true, size: 22, color: INK, font: F_HEAD })], { before: 0, after: 0 })],
    })],
  });
}
function menuTable(groups) {
  const widths = [2300, 4600, 1888];
  const headerRow = new TableRow({
    tableHeader: true, cantSplit: true,
    children: ["加什么", "孩子会多看到什么", "成熟度"].map((c, i) => new TableCell({
      width: { size: widths[i], type: WidthType.DXA },
      margins: CELL_M,
      shading: { type: ShadingType.CLEAR, fill: P.table.headerBg },
      children: [cellP([new TextRun({ text: c, bold: true, size: 21, color: P.table.headerText, font: F_UI })], { before: 0, after: 0 })],
    })),
  });
  const rows = [headerRow];
  for (const g of groups) {
    rows.push(groupRow(g.title, 3));
    for (const item of g.items) {
      rows.push(new TableRow({
        cantSplit: true,
        children: [
          new TableCell({
            width: { size: widths[0], type: WidthType.DXA }, margins: CELL_M,
            children: [cellP([new TextRun({ text: item.what, size: 21, bold: true, color: INK, font: F_UI })])],
          }),
          new TableCell({
            width: { size: widths[1], type: WidthType.DXA }, margins: CELL_M,
            children: [cellP([new TextRun({ text: item.see, size: 21, color: BODY, font: F_UI })])],
          }),
          new TableCell({
            width: { size: widths[2], type: WidthType.DXA }, margins: CELL_M,
            children: [cellP([new TextRun({ text: item.m, size: 21, color: BODY, font: F_UI })])],
          }),
        ],
      }));
    }
  }
  return new Table({ width: { size: CW, type: WidthType.DXA }, columnWidths: widths, layout: TableLayoutType.FIXED, borders: tableBorders, rows });
}

// 提示框（1x1 表，浅底 + 左侧强调条）
function callout(runs, fill) {
  return new Table({
    width: { size: 100, type: WidthType.PERCENTAGE },
    layout: TableLayoutType.FIXED,
    borders: allNoBorders,
    rows: [new TableRow({
      cantSplit: true,
      children: [new TableCell({
        shading: { type: ShadingType.CLEAR, fill: fill || SURF },
        margins: { top: 200, bottom: 200, left: 260, right: 260 },
        borders: { top: NB, bottom: NB, right: NB, left: { style: BorderStyle.SINGLE, size: 18, color: ACC } },
        children: runs.map(r => new Paragraph({
          spacing: { before: 0, after: 100, line: 312 }, indent: { firstLine: 0 },
          children: Array.isArray(r) ? r : [r],
        })),
      })],
    })],
  });
}

// ────────────────────────────── 26 款数据（行号 05–30） ──────────────────────────────
const PRODUCTS = [
  { n: 5, name: "圣诞老人 · 立式摆件", size: "63 × 22 × 18 cm", tier: "旗舰档（大玩偶 / 摆件）",
    shape: "6 只立式圣诞老人：高锥帽、长白胡、有眼有眉、白靴，手里拿着乐器与花环。",
    rec: "先加三样：头顶或胸口的一圈光、摇一摇 / 拍一拍 / 翻个身的手势回应、孩子走近就先亮灯打招呼。6 只成套摆在一起时，还可以让它们彼此呼应——摇一只，旁边几只一起变色应答，不用联网。这一款内部空间是全线最宽的，可选配一双会眨眼的眼睛。" },
  { n: 6, name: "圣诞精灵 · 悬挂款", size: "60 × 27 × 9 cm", tier: "旗舰档（大玩偶 / 摆件）",
    shape: "2 只悬挂精灵：头顶红 / 绿“降落伞”、格纹尖帽、绿鞋。",
    rec: "挂在半空也有回应：碰一碰就亮、就说话；摇一摇它会撒娇，拍一拍它会抗议。添一圈轮廓光，亮起来像两盏小灯笼；孩子走近就先亮起来打招呼。空间足够，可选配一双会眨眼的眼睛。" },
  { n: 7, name: "圣诞麋鹿", size: "32 cm（侧卧 0.45 kg / 站姿 0.51 kg）", tier: "旗舰档（大玩偶 / 摆件）",
    shape: "2 只毛绒驯鹿，一立一卧，带鹿角。",
    rec: "添一圈鹿角与脖子上的光，跟着说话忽明忽暗；抱起来、翻个身、拍一拍各有反应。孩子走近它先亮、先开口。空间足够，可选配一双会眨眼的眼睛，眨眼时像在跟你逗趣。" },
  { n: 8, name: "爱心泰迪熊", size: "30 cm", tier: "旗舰档（大玩偶 / 摆件）",
    shape: "米白 / 浅棕毛绒泰迪熊，戴圣诞帽与条纹围巾。",
    rec: "抱起来它会撒欢：摇一摇、拍一拍、翻个身都有回应；胸口一圈光跟着孩子说话轻轻跳。这一款毛绒脸型饱满，最合适做一双会眨眼的眼睛——表情一眼就看得见。" },
  { n: 9, name: "圣诞树", size: "30 cm / 40 cm / 60 cm", tier: "旗舰档（大玩偶 / 摆件）",
    shape: "绿绒锥形树：顶上一颗黄星、树身点缀小红果与蝴蝶结。",
    rec: "灯光是这一款的主角：树顶的星星和树身一圈一圈的光，平时慢慢呼吸，一说话就跟着亮。摇一摇、拍一拍都有回应；三个尺寸共用一套内容，大中小摆在一起还会彼此呼应。可选配一双会眨眼的眼睛。" },
  { n: 10, name: "北欧小矮人 · 高锥帽款", size: "33 × 15 × 20 cm", tier: "标准档（中玩偶 / 抱枕）",
    shape: "高锥条纹帽、白胡子遮住脸、拄着一根滑雪杖。",
    rec: "先加“摸哪儿说哪儿的话”：除了鼻子、帽子、肚子、脖子，再添手、脚、头这些位置，摸哪儿说哪儿的话（新位置需按项目评估）。摇一摇、拍一拍、翻个身都有回应；头顶或胸口添一圈光，晚上还能当小夜灯。" },
  { n: 11, name: "北欧小矮人 · 姜饼款", size: "28 × 17 × 11 cm", tier: "标准档（中玩偶 / 抱枕）",
    shape: "2 只红帽小矮人，白雪花帽，手里捧着姜饼人。",
    rec: "两只摆在一起最好玩：摇一只，旁边那只跟着变色应答，不用联网。手势回应加上“摸哪儿说哪儿的话”，摸到姜饼人还有专门的一句；胸口一圈光跟着说话轻轻跳。" },
  { n: 12, name: "圣诞精灵 · 长腿款", size: "27 × 15 × 9 cm（腿长 17）", tier: "标准档（中玩偶 / 抱枕）",
    shape: "2 只精灵娃娃：有眼有精灵耳、格纹衣、长腿长袜。",
    rec: "腿长的小个子正合适做“摸哪儿说哪儿的话”：腿、袜子、帽子都能各留一个位置，摸哪儿说哪儿。空间够，可选配一只会眨眼的眼睛（单眼），眨眼时像在偷偷看你。" },
  { n: 13, name: "北欧小矮人 · 点纹尖帽款（发光）", size: "36 / 30 / 19 × 14 × 12 cm", tier: "标准档（中玩偶 / 抱枕）",
    shape: "3 只小矮人摆件：点纹尖帽、灰毛胡、戴着手套。",
    rec: "这一款名字里就带“发光”，把里面的光改成跟着说话一起跳动：开心是暖黄、闹脾气泛红、安静时慢慢呼吸。手势回应 + 摸哪儿说哪儿的话；3 只摆在一起还能互相应答。内部有厚度，可选配一只会眨眼的眼睛。" },
  { n: 14, name: "圣诞精灵 · 老人版（发光）", size: "34 × 17 × 8 cm", tier: "标准档（中玩偶 / 抱枕）",
    shape: "长胡须和鹿角的老精灵，针织尖帽盖住头，暖黄光从身体里透出来。",
    rec: "暖黄的光从里面透出来：安静时慢慢呼吸，一开口就跟着跳。手势回应 + 摸哪儿说哪儿的话；帽檐再添一圈轮廓光更显眼。摆件不大，是“一点亮就有人”的夜景担当。" },
  { n: 15, name: "发光雪人娃娃", size: "21 × 11 × 11 cm", tier: "标准档（中玩偶 / 抱枕）",
    shape: "3 只发光雪人娃娃：胡萝卜鼻、三色针织球球帽。",
    rec: "晚上最好看的一款：暖光跟着说话忽明忽暗；摇一摇、拍一拍都有回应，3 只摆在一起还能互相呼应。空间够，可选配一只会眨眼的眼睛（单眼）。" },
  { n: 16, name: "北欧小矮人 · 挂件款", size: "23 × 15 cm", tier: "入门档（小玩偶 / 挂件）",
    shape: "2 只北欧小矮人：大胡子遮脸、针织帽、小靴。",
    rec: "小件走轻巧路线：一圈小灯 + 摇一摇 / 拍一拍的手势回应。几只挂在一起最好玩——摇一只，旁边几只一起变色应答，不用联网。这一类不上屏幕，轻便是第一位。" },
  { n: 17, name: "帽子胡须挂件（含驯鹿款）", size: "24 × 8 × 5 cm", tier: "入门档（小玩偶 / 挂件）",
    shape: "4 个“帽子 + 胡须”挂件，其中 1 个是橙色鹿角驯鹿款。",
    rec: "4 个挂成一排：摇一只、旁边一起变色应答，不用联网。胡须款特别适合“摸胡子就说话”，一摸就应；4 个之间的灯色可以各挑一种，挂在一起像一排小彩灯。这一类不上屏幕。" },
  { n: 18, name: "毛绒小老鼠 / 袋鼠 · 挂件款（两个版本）", size: "21 × 10 × 10 cm", tier: "入门档（小玩偶 / 挂件）",
    shape: "同一款造型，两种身份：一只戴圣诞帽、一只戴厨师帽围裙。",
    rec: "版本 A 毛绒小老鼠：两只不同装扮（圣诞帽 / 厨师帽围裙），台词按小老鼠的性格写。版本 B 袋鼠版：造型一样，台词按袋鼠的性格重新写一套。两个版本都是灯光 + 手势 + 几只一起变色应答，不上屏幕。" },
  { n: 19, name: "小矮人挂饰 · 6 件套（胡须款 / 侏儒版）", size: "单个 16 × 7 × 4 cm", tier: "入门档（小玩偶 / 挂件）",
    shape: "6 个小挂饰一排，下排是“帽子 + 白胡”，上排是毛衣身 + 手套。",
    rec: "版本 A 胡须款：6 个都做“帽子 + 白胡”，摸胡子就说话，摆成一排一起应答。版本 B 侏儒版：上排做成“毛衣身 + 手套”的小矮人，台词按小矮人的性格写。两个版本都是灯光 + 手势 + 几只一起变色应答，不上屏幕。" },
  { n: 20, name: "小矮人挂饰 · 6 件套 · 黄光锥款（胡须款 / 侏儒版）", size: "单个 16 × 7 × 7 cm", tier: "入门档（小玩偶 / 挂件）",
    shape: "6 个小挂饰一排，下排是黄色的锥形身体。",
    rec: "版本 A 胡须款：“帽子 + 白胡”，锥形身体里透着光，摸胡子就说话。版本 B 侏儒版：同一批做成“小矮人身 + 手套”。两个版本都是灯光 + 手势 + 几只一起变色应答，不上屏幕。" },
  { n: 21, name: "圣诞树 · 带腿款", size: "22 × 9 cm", tier: "入门档（小玩偶 / 挂件）",
    shape: "带腿的圣诞树玩偶：绿款 + 白色雪版，有眼有红鼻。",
    rec: "树身一圈光，一说话就跟着亮；摇一摇、拍一拍都有回应。绿色款和白色雪版的灯色可以各配一种，挂成一排时几只互相应答，不用联网。这一类不上屏幕。" },
  { n: 22, name: "蓝围巾雪人挂件", size: "11 cm（0.05 kg）", tier: "入门档（小玩偶 / 挂件）",
    shape: "单只白绒雪人挂件：红帽、蓝围巾、金色挂扣。",
    rec: "全线最小的一只（11 cm）：一圈小灯 + 摇一摇、拍一拍的反应，挂在书包上刚刚好。几只一起挂时互相变色应答，不用联网。这一类不上屏幕。" },
  { n: 23, name: "南瓜怪 · 抱枕款", size: "20 cm（0.15 kg）", tier: "标准档（中玩偶 / 抱枕）",
    shape: "橙色南瓜抱枕：绿蒂、大白眼、缝线笑嘴，还有小手脚。",
    rec: "扁平结构正好做大面积分区触摸：拍左边一套词、拍右边另一套，抱着拍一拍就有反应——软体首选“拍了拍”的互动，不追求精确点位。南瓜肚里可以加一层内发光，晚上像一小团暖火。" },
  { n: 24, name: "骷髅怪 · 抱枕款", size: "20 cm（0.15 kg）", tier: "标准档（中玩偶 / 抱枕）",
    shape: "米白蛋形抱枕：骷髅脸、绣出来的肋骨、小手脚。",
    rec: "拍左边一套词、拍右边另一套；抱着拍一拍就有反应。蛋形软体最适合抱，大面积触摸最划算；可选内发光——暗处像一颗会呼吸的蛋。" },
  { n: 25, name: "姜饼人", size: "25 × 20 × 6 cm", tier: "标准档（中玩偶 / 抱枕）",
    shape: "2 个姜饼人：一个戴厨师帽围裙，一个戴圣诞帽、穿背带裤。",
    rec: "两个姜饼人各拍各的：拍左边一套词、拍右边另一套；抱着拍一拍就有反应。饼干身上加一层内发光，像刚出炉一样透着暖光。" },
  { n: 26, name: "带发光兔子", size: "11 × 11 × 24 cm", tier: "标准档（中玩偶 / 抱枕）",
    shape: "2 只发光兔子：碎花裙、抱着彩蛋，暖黄的光从里面透出来。",
    rec: "本来就是内发光款：抱着拍一拍，光跟着说话亮起来；拍左边一套词、拍右边另一套。软体首选“拍了拍”的互动，抱在怀里最合适。" },
  { n: 27, name: "发光圣诞老人 · 雪橇款", size: "41 × 25 × 10 cm", tier: "旗舰档（大玩偶 / 摆件）",
    shape: "3 只圣诞老人坐在绿色雪橇上：针织帽、红袍，背景是松枝花环。",
    rec: "灯光和音乐一起动：坐在雪橇上的圣诞老人跟着音乐一起亮、一起暗；摇一摇、拍一拍都有回应。3 只摆在一起可以互相呼应，橱窗里最抓眼的一款。" },
  { n: 28, name: "发光公仔", size: "10 × 7 × 7 cm", tier: "旗舰档（大玩偶 / 摆件）· 小身材",
    shape: "2 只暖黄发光的球状小公仔：白圆身 + 纽扣、棕色围巾与绒耳。",
    rec: "身体小小的，只装一件事：光跟着音乐和说话一起跳动。摇一摇、拍一拍都有回应；两只摆在一起可以互相呼应。体积只够做灯效，不按大件给方案。" },
  { n: 29, name: "圣诞老人挂饰 · 6 件套（胡须款 / 帽子版）", size: "20 × 15 × 10 cm", tier: "旗舰档（大玩偶 / 摆件）· 挂饰",
    shape: "6 个“帽子 + 胡须”挂饰，没有身体、没有眼。",
    rec: "版本 A 胡须款：摸胡子就说话，光从胡须下面透出来。版本 B 帽子版：光收在帽子里，摇一摇帽子跟着亮。两个版本都走“灯光 + 音乐律动 + 几只一起变色应答”的路子。" },
  { n: 30, name: "圣诞老人 · 电动扭动款", size: "16 × 11.5 × 33 cm", tier: "旗舰档（大玩偶 / 摆件）",
    shape: "1 只电动扭动的圣诞老人：手里提着绿灯球，会摆头。",
    rec: "这一款优先做动作：本来就会扭、会摆头，让它跟着音乐一起动——孩子说话时扭一下、放音乐时跟着节拍摆。灯光 + 动作一起上，是全线里最像活的一款（机芯动作需先确认结构）。" },
];

// ────────────────────────────── 可选功能菜单数据 ──────────────────────────────
const MENU = [
  { title: "视觉", items: [
    { what: "会眨眼的眼睛（一双会亮会变的小圆眼）", see: "听你说话时眼睛一亮一亮，开心时眯成一条缝，被冷落会慢慢暗下去——它不用开口，你也知道它在想什么。", m: "🔷 ＋ ⚠️" },
    { what: "给家长的小信息窗（肚子上的一小块屏）", see: "一眼看懂它连没连上、电还够不够、正放着哪首歌；孩子不在的时候，你也能看清它是不是正常。", m: "🔷 ＋ ⚠️" },
    { what: "胸口或头顶的一圈光", see: "平时慢慢呼吸，你一说话它就跟着亮；开心是暖黄、闹脾气泛红，晚上还能当一点小夜灯。", m: "🔶" },
    { what: "会笑、会偷看的小表情", see: "眨眼、爱心、偷看、生气——这些表情不用现做，接上眼睛就有了。", m: "🔷" },
  ]},
  { title: "体感", items: [
    { what: "摇一摇、拍一拍、翻个身（12 种动作）", see: "摇它是撒娇，拍它是抗议，转个圈它会晕；拿起来、放下、静置不动，它都知道。", m: "🔶" },
    { what: "摸哪儿说哪儿的话（更多摸得到的位置）", see: "不只鼻子、帽子、肚子、脖子——手、脚、头、耳朵也能各摸各的，摸哪儿说哪儿的话。", m: "🔶 ＋ ⚠️" },
    { what: "厚毛也能摸得到（改成按压力度感应）", see: "毛特别厚的地方，隔着绒毛正常按一下就能触发，不用使劲按。", m: "🔷 ＋ ⚠️" },
    { what: "走近就回应", see: "孩子一走近，它的光先亮起来，先开口打招呼——像早就知道你来了。", m: "🔶 ＋ 🔷" },
  ]},
  { title: "声音", items: [
    { what: "两只喇叭，声音更饱满", see: "声音更饱满、更有方向感——像有个小人真的住在里面说话，而不是从小盒子里挤出来。", m: "🔷 ＋ ⚠️" },
    { what: "边放边说（随时插话）", see: "它一边放音乐，你也能一边叫它，不用等它放完；说话时打断它，它马上停下来听你说。", m: "🔷 ＋ ⚠️" },
    { what: "音量分档 ＋ 节日音效", see: "音量能分档，能给儿童场景锁上限、设夜间静音；开机、摸一下、过节都有对应的音效和音乐。", m: "✅ ＋ 🔷" },
  ]},
  { title: "动作", items: [
    { what: "会点头、会招手", see: "它会点头、会招手、会摇头——你跟它说再见，它真的朝你摆摆手。", m: "🔷 ＋ ⚠️" },
    { what: "会扭、会跳（跟着音乐动）", see: "一到节日它自己会扭、会跟着音乐晃——橱窗里那种会动的摆件，现在能听懂话、能聊天了。", m: "🔷 ＋ ⚠️" },
    { what: "一句话配一段光、一个动作", see: "摸它鼻子时灯闪一下、头一点；说到“你好”时朝你招招手——比只出声更像活的。", m: "🔷" },
  ]},
  { title: "联动", items: [
    { what: "几只玩偶一起玩", see: "几只摆在一起，摇一只，旁边几只一起变色、一起应答；还能击掌、传话——不用联网。", m: "🔶" },
    { what: "和机器狗一起玩", see: "玩偶当指挥官：它说“去转个圈”，狗就真的去转圈——一屋子的 AI 玩具是一套的。（需要对方先提供动作清单）", m: "🔷" },
  ]},
  { title: "服务", items: [
    { what: "越聊越懂孩子（记得住）", see: "手机上能看到孩子今天跟它聊了什么、它记住了什么；聊得越多，它越懂你家孩子。", m: "🔷" },
    { what: "远程升级", see: "以后换内容、修问题，不用把玩偶寄回来——它自己连网升级。", m: "✅" },
    { what: "手机一键连", see: "打开手机就能看到“附近的玩偶”，点一下、输入上网密码就完事——不用再找它的热点、不用开浏览器输网址。", m: "🔷" },
    { what: "节日内容包", see: "过节可以给它换装：圣诞皮肤、万圣音效、新故事包；同一个玩偶，一年能玩出好几季。", m: "🔷" },
    { what: "家长管控", see: "音量锁上限、晚上自动安静；也能看到孩子玩了多久、都聊了些什么。", m: "✅ ＋ 🔷" },
  ]},
];

// ────────────────────────────── 正文各节 ──────────────────────────────
const children = [];

// ══ 一、一页纸总览 ══
children.push(h1("一、一页纸总览", false));
children.push(callout([
  [t("定位一句话：", { bold: true, color: INK, font: F_UI }),
   t("断网也能应答", { bold: true, color: ACC, font: F_UI }),
   t("——唤醒、摸一摸、台词、音乐全都装在玩偶里；", { font: F_UI }),
   t("说话和本地同一把嗓子", { bold: true, color: ACC, font: F_UI }),
   t("——摸出来的声音和跟你聊天的声音是同一个人；", { font: F_UI }),
   t("可叠加的感官体验", { bold: true, color: ACC, font: F_UI }),
   t("——光、眼睛、体感、动作、联动都在这套底子上做加法，不用推倒重来。", { font: F_UI })],
]));
children.push(new Paragraph({ spacing: { before: 80, line: 312 } }));
children.push(callout([
  [t("触摸语音 ＋ 本地唤醒词（方案一），是所有产品都具备的基础功能。", { bold: true, size: 26, color: INK, font: F_UI })],
  [t("从 11 cm 的小挂件到 63 cm 的大摆件，底子完全一样；款式之间的差别，只在“往上再叠什么”。", { size: 22, color: SEC, font: F_UI })],
], P.table.surface));
children.push(new Paragraph({ spacing: { before: 80, line: 312 } }));

children.push(new Paragraph({
  spacing: { before: 80, after: 80, line: 312 }, keepNext: true,
  children: [t("三句话看懂这份方案", { bold: true, size: 24, color: INK, font: F_HEAD })],
}));
children.push(dataTable(["", ""], [
  [[{ text: "能做什么", bold: true, color: INK }], [{ text: "喊一声能叫醒；鼻子、帽子、肚子、脖子和专门的音乐点都有回应；每套 16 句台词 ＋ 3 首专属音乐装在玩偶里，断网也出声；连上网还能按角色性格聊天。往上可以再加：一圈光、会眨眼的眼睛、摇一摇拍一拍、会动的机芯、几只玩偶一起玩。" }]],
  [[{ text: "怎么选", bold: true, color: INK }], [{ text: "三步：① 挑造型——26 款见第四部分；② 挑档位——入门 / 标准 / 旗舰，见第五部分；③ 勾配置——见第七部分的配置单。每加一项，玩偶就多一种孩子看得见、听得见的反应。" }]],
  [[{ text: "什么暂时做不到", bold: true, color: INK }], [{ text: "没有摄像头，不能拍照、不能看孩子；不会自己走（要动得加会动的机芯）；单喇叭，不是音响；唤醒词要提前设定，不能随口改；一台玩偶只配一个角色、一种语言；眼睛、信息窗、机芯都要先改结构、先打样。" }]],
], { tw: [1933, 6855], headerless: true }));

// ══ 二、基础玩法（方案一） ══
children.push(h1("二、基础玩法（方案一）", true));
children.push(bodyP([t("以下五件事是所有产品都具备的基础玩法（方案一），不需要联网也能玩；每条都写清“孩子会看到什么”。")]));
children.push(new Paragraph({ spacing: { before: 80, line: 312 } }));
children.push(dataTable(["玩法", "孩子会看到、听到什么"], [
  [[{ text: "喊一声就醒", bold: true, color: INK }], [{ text: "喊它的名字（例如“圣诞老人”），它先应你一声，然后安静下来听你说话——像真的被你叫醒了。" }]],
  [[{ text: "摸哪儿说哪儿的话", bold: true, color: INK }], [{ text: "摸鼻子说鼻子的话、摸帽子说帽子的话，肚子和脖子又不一样；多摸两下、按久一点，还有不同的回应。" }]],
  [[{ text: "每套 16 句本地台词", bold: true, color: INK }], [{ text: "开机、被叫醒、被摸到，都有自己的专属声音；断网了照样出声，不会突然变成哑巴。" }]],
  [[{ text: "专门一个音乐点", bold: true, color: INK }], [{ text: "抬手一摸，它就随机唱起一首自己的歌；连着摸几次，也不会重复同一首。" }]],
  [[{ text: "连上网，按角色性格聊天", bold: true, color: INK }], [{ text: "问问题、讲故事、陪聊，它都按这个角色的性格回答；而且聊天时和摸它时是同一个声音，不会“换个人”。" }]],
], { tw: [2636, 6152] }));
children.push(new Paragraph({
  spacing: { before: 200, after: 0, line: 312 }, indent: { firstLine: 0 },
  children: [t("提醒：加每一项可选功能（第三部分），都是在这些基础玩法之上叠加；基础玩法不会因为加东西而消失。", { size: 21, color: SEC, font: F_UI })],
}));

// ══ 三、可选功能菜单 ══
children.push(h1("三、可选功能菜单", true));
children.push(bodyP([t("每一项都是在基础玩法上做加法：先看“孩子会多看到什么”，再看它能不能落地（成熟度）。所有涉及结构或供电的项目，都要先打样、再定稿。")]));
children.push(new Paragraph({
  spacing: { before: 100, after: 60, line: 312 }, indent: { firstLine: 0 }, keepNext: true,
  children: [t("成熟度图例：", { size: 21, bold: true, color: INK, font: F_UI })],
}));
children.push(new Table({
  width: { size: CW, type: WidthType.DXA },
  columnWidths: [1750, 3250, 1700, 2088],
  layout: TableLayoutType.FIXED,
  borders: allNoBorders,
  rows: [new TableRow({
    cantSplit: true,
    children: ["✅ 已实现", "🔶 已有原型 / 可较快落地", "🔷 需开发", "⚠️ 有硬件门槛"].map((txt, i) => new TableCell({
      width: { size: [1750, 3250, 1700, 2088][i], type: WidthType.DXA },
      margins: { top: 100, bottom: 100, left: 160, right: 160 },
      shading: { type: ShadingType.CLEAR, fill: SURF },
      children: [cellP([new TextRun({ text: txt, size: 21, color: BODY, font: F_UI })], { before: 0, after: 0 })],
    })),
  })],
}));
children.push(new Paragraph({ spacing: { before: 140, line: 312 } }));
children.push(menuTable(MENU));

// ══ 四、26 款 · 一页一款 ══
children.push(h1("四、26 款 · 一页一款", true));
children.push(bodyP([t("下面 26 页按造型与尺寸逐款给建议：左边是产品图，右边是“产品名 / 规格尺寸 / 造型一句话 / 这款建议加什么”。每页的“建议加什么”都是推荐配置，最终以结构与打样为准；图上款式与实物细节以实物为准。")]));
children.push(new Paragraph({
  spacing: { before: 160, after: 100, line: 312 }, indent: { firstLine: 0 }, keepNext: true,
  children: [t("本部分一览（按行号顺序，每款一页）", { bold: true, size: 24, color: INK, font: F_HEAD })],
}));
const idxRows = [];
for (let i = 0; i < PRODUCTS.length; i += 2) {
  const a = PRODUCTS[i], b = PRODUCTS[i + 1];
  idxRows.push([
    [{ text: `${String(a.n).padStart(2, "0")}　${a.name}` }],
    b ? [{ text: `${String(b.n).padStart(2, "0")}　${b.name}` }] : [{ text: "" }],
  ]);
}
children.push(dataTable(["", ""], idxRows, { tw: [4394, 4394], headerless: true }));

for (let i = 0; i < PRODUCTS.length; i++) {
  const p = PRODUCTS[i];
  const isFirst = i === 0;
  const imgFile = path.join(IMG_DIR, `row${String(p.n).padStart(2, "0")}.png`);
  const imgBuf = fs.readFileSync(imgFile);
  const W = 151;                       // 4 cm @96dpi
  const H = Math.round(W * (224 / 300));

  const COL = [2461, 1980, 4347];   // 图 | 标签 | 内容 (twips)
  const RB = { style: BorderStyle.SINGLE, size: 1, color: LINE };
  const rowsDef = [
    { k: "产品名", v: p.name, bold: true, size: 24, minH: 1200 },
    { k: "规格尺寸", v: p.size, bold: false, size: 21, minH: 1100 },
    { k: "造型一句话", v: p.shape, bold: false, size: 21, minH: 2000 },
    { k: "这款建议加什么", v: p.rec, bold: false, size: 21, minH: 4100 },
  ];

  const picCell = new TableCell({
    width: { size: COL[0], type: WidthType.DXA },
    margins: { top: 120, bottom: 120, left: 0, right: 260 },
    verticalAlign: "top",
    borders: noBorders,
    children: [
      new Paragraph({
        alignment: AlignmentType.CENTER, spacing: { before: 0, after: 60, line: 312 }, indent: { firstLine: 0 },
        children: [new ImageRun({ data: imgBuf, transformation: { width: W, height: H }, type: "png" })],
      }),
      new Paragraph({ spacing: { before: 0, after: 60, line: 312 }, indent: { firstLine: 0 }, border: { bottom: { style: BorderStyle.SINGLE, size: 6, color: ACC, space: 6 } }, children: [] }),
      new Paragraph({
        alignment: AlignmentType.CENTER, spacing: { before: 40, after: 0, line: 312 }, indent: { firstLine: 0 },
        children: [new TextRun({ text: `NO. ${String(p.n).padStart(2, "0")}`, size: 18, bold: true, color: HINT, font: F_UI })],
      }),
    ],
  });
  const blankCell = () => new TableCell({
    width: { size: COL[0], type: WidthType.DXA },
    margins: { top: 120, bottom: 120, left: 0, right: 260 },
    borders: noBorders,
    children: [cellP([], { before: 0, after: 0 })],
  });

  const outer = new Table({
    width: { size: CW, type: WidthType.DXA },
    columnWidths: COL,
    layout: TableLayoutType.FIXED,
    borders: allNoBorders,
    rows: rowsDef.map((r, idx) => new TableRow({
      height: { value: r.minH, rule: "atLeast" },
      cantSplit: true,
      children: [
        idx === 0 ? picCell : blankCell(),
        new TableCell({
          width: { size: COL[1], type: WidthType.DXA },
          margins: { top: 120, bottom: 120, left: 240, right: 180 },
          borders: { top: NB, left: NB, right: NB, bottom: idx === rowsDef.length - 1 ? NB : RB },
          children: [cellP([new TextRun({ text: r.k, bold: true, size: 21, color: INK, font: F_UI })], { before: 0, after: 0 })],
        }),
        new TableCell({
          width: { size: COL[2], type: WidthType.DXA },
          margins: { top: 120, bottom: 120, left: 0, right: 0 },
          borders: { top: NB, left: NB, right: NB, bottom: idx === rowsDef.length - 1 ? NB : RB },
          children: [cellP([new TextRun({
            text: r.v, bold: r.bold, size: r.size, color: idx === 3 ? INK : BODY, font: r.bold ? F_HEAD : F_UI,
          })], { before: 0, after: 0 })],
        }),
      ],
    })),
  });

  children.push(h2(`${String(p.n).padStart(2, "0")}　${p.name}`, !isFirst));
  children.push(outer);
  children.push(new Paragraph({
    spacing: { before: 200, after: 0, line: 312 }, indent: { firstLine: 0 },
    children: [
      t("档位参考：", { size: 20, color: SEC, font: F_UI }),
      t(p.tier, { size: 20, color: SEC, font: F_UI }),
      t("　·　本页建议为推荐配置，最终以结构与打样为准。", { size: 20, color: HINT, font: F_UI }),
    ],
  }));
}

// ══ 五、三档搭配 ══
children.push(h1("五、三档搭配", true));
children.push(bodyP([t("三档不是三套产品，而是同一个底子上的三种加法。每一档都能单独成立，也可以从低档往上升。")]));
children.push(new Paragraph({ spacing: { before: 100, line: 312 } }));
children.push(h2("入门档 · 一圈光 ＋ 语音 ＋ 手势"));
children.push(bodyP([t("在基础玩法之上加：胸口或头顶的一圈光；摇一摇、拍一拍、翻个身的手势回应；几只玩偶之间一起变色应答。")]));
children.push(bodyP([t("适合谁：", { bold: true, color: INK, font: F_UI }), t("走量款、节日送礼、低龄陪伴——挂件与小玩偶（最小 11 cm）。这一档卖“便宜、可爱、有反应”，开箱就能玩，不挑渠道。")]));
children.push(h2("标准档 · 一双会眨眼的眼睛 ＋ 更多摸得到的位置 ＋ 边放边说"));
children.push(bodyP([t("入门档全部，再加：会眨眼的眼睛（中玩偶建议先做一只）；手上、脚上、头上这些新位置也能摸；它放音乐时你也能叫它（边放边说）；两只玩偶之间能互相应答。")]));
children.push(bodyP([t("适合谁：", { bold: true, color: INK, font: F_UI }), t("主销档——中玩偶与抱枕类。这是“看起来最像活的”组合，而且不动机械结构，打样风险最低。")]));
children.push(h2("旗舰档 · 两只眼睛都会眨 ＋ 会动的机芯 ＋ 两只喇叭"));
children.push(bodyP([t("标准档全部，再加：两只会眨的眼睛（一双）、肚子上的小信息窗、会点头会招手的机芯、两只喇叭更饱满的声音。")]));
children.push(bodyP([t("适合谁：", { bold: true, color: INK, font: F_UI }), t("大玩偶与摆件（60 cm / 63 cm 这一类），做橱窗、礼盒、品牌联名。提醒一句：旗舰一次只推一两项、逐项打样——空间、供电、成本会同时到顶，堆在一起反而都不好看。")]));

// ══ 六、可选服务 ══
children.push(h1("六、可选服务", true));
children.push(bodyP([t("服务是“买回去之后还能继续长大”的部分，属于可选项，按你的运营方式挑。")]));
children.push(new Paragraph({ spacing: { before: 80, line: 312 } }));
children.push(dataTable(["服务", "它给孩子 / 家长什么", "成熟度"], [
  [[{ text: "越聊越懂孩子", bold: true, color: INK }], [{ text: "手机上能看到孩子今天跟它聊了什么、它记住了什么；聊得越多，它越懂你家孩子——喜欢恐龙、怕打针、今年想要什么，都慢慢记着。" }], [{ text: "🔷" }]],
  [[{ text: "远程升级", bold: true, color: INK }], [{ text: "以后换内容、修问题，不用把玩偶寄回来——它自己连网升级。" }], [{ text: "✅" }]],
  [[{ text: "手机一键连", bold: true, color: INK }], [{ text: "打开手机就能看到“附近的玩偶”，点一下、输入上网密码就完事——不用再找它的热点、不用开浏览器输网址。第一次上手对家长更友好。" }], [{ text: "🔷" }]],
  [[{ text: "节日内容包", bold: true, color: INK }], [{ text: "过节可以给它换装：圣诞皮肤、万圣音效、新故事包；同一个玩偶，一年能玩出好几季。" }], [{ text: "🔷" }]],
  [[{ text: "家长管控", bold: true, color: INK }], [{ text: "音量锁上限、晚上自动安静；也能看到孩子玩了多久、都聊了些什么。" }], [{ text: "✅ ＋ 🔷" }]],
], { tw: [1933, 5273, 1582] }));
children.push(new Paragraph({
  spacing: { before: 200, after: 0, line: 312 }, indent: { firstLine: 0 },
  children: [t("关于孩子的话：录音不保存，只留文字与摘要；孩子说的住址、学校、电话、密码这类信息，它不打听、也不复述；“记住对话”可以随时关掉，也可以删掉。图例同第三部分。", { size: 21, color: SEC, font: F_UI })],
}));

// ══ 七、定制流程与配置单 ══
children.push(h1("七、定制流程与配置单", true));
children.push(h2("定制五步"));
children.push(dataTable(["步骤", "做什么"], [
  [[{ text: "第一步 · 挑造型", bold: true, color: INK }], [{ text: "在 26 款里选一款（第四部分），或按你的 IP / 角色重新打样。选定后，我们会把这一款对应的建议配置再给到你一份。" }]],
  [[{ text: "第二步 · 挑玩法", bold: true, color: INK }], [{ text: "先定档位（入门 / 标准 / 旗舰，第五部分），再按菜单（第三部分）挑单点；不想要的就不勾。" }]],
  [[{ text: "第三步 · 定角色与语言", bold: true, color: INK }], [{ text: "台词、性格、嗓音都按角色定制；一台玩偶只配一个角色、一种语言。想做双语或换角色，用“节日内容包”（第六部分）。" }]],
  [[{ text: "第四步 · 结构与外观一起确认", bold: true, color: INK }], [{ text: "凡涉及会眨眼的眼睛、小信息窗、会动的机芯，都要先和外观、结构一起确认内部空间，再进入打样。" }]],
  [[{ text: "第五步 · 打样与量产", bold: true, color: INK }], [{ text: "先做样机，确认手感、灯光、声音与反应，再进入量产。报价与交期以正式报价单为准。" }]],
], { tw: [2461, 6327] }));
children.push(new Paragraph({ spacing: { before: 240, line: 312 } }));
children.push(h2("勾选式配置单"));
children.push(bodyP([t("把想要的项目打勾，填好交回即可进入打样评估。"), { size: 21, color: SEC, font: F_UI }], { after: 120 }));
children.push(dataTable(["项目", "勾选"], [
  [[{ text: "造型 / 款式", bold: true, color: INK }], [{ text: "□ 在第四部分中选定：NO. ____　　□ 按我的 IP / 角色重新打样（请提供形象）" }]],
  [[{ text: "档位", bold: true, color: INK }], [{ text: "□ 入门（一圈光 ＋ 语音 ＋ 手势）　□ 标准（＋会眨眼的眼睛、更多位置、边放边说）　□ 旗舰（＋两只眼睛都眨、会动的机芯、两只喇叭）" }]],
  [[{ text: "角色", bold: true, color: INK }], [{ text: "□ 圣诞老人　□ 圣诞精灵　□ 圣诞麋鹿　□ 泰迪熊　□ 圣诞树　□ 雪人　□ 小矮人　□ 小老鼠 / 袋鼠　□ 姜饼人　□ 南瓜怪 / 骷髅怪　□ 发光兔子　□ 其他：________" }]],
  [[{ text: "语言", bold: true, color: INK }], [{ text: "□ 中文　□ 英文　□ 西班牙语　　　（一台玩偶只配一种语言）" }]],
  [[{ text: "唤醒词", bold: true, color: INK }], [{ text: "自定义：________________（例如“圣诞老人”）" }]],
  [[{ text: "摸得到的位置", bold: true, color: INK }], [{ text: "□ 4 处（标配）　□ 6 处（需按项目评估）" }]],
  [[{ text: "体感", bold: true, color: INK }], [{ text: "□ 摇一摇　□ 拍一拍　□ 翻个身　□ 全部 12 种动作" }]],
  [[{ text: "光", bold: true, color: INK }], [{ text: "□ 胸口或头顶的一圈光　□ 内发光（本来就是发光款）　□ 按品牌色定制" }]],
  [[{ text: "眼睛", bold: true, color: INK }], [{ text: "□ 不配　□ 单眼会眨　□ 一双会眨眼　□ 肚子上的小信息窗" }]],
  [[{ text: "声音", bold: true, color: INK }], [{ text: "□ 单喇叭（标配）　□ 两只喇叭更饱满　□ 边放边说（随时插话）" }]],
  [[{ text: "动作", bold: true, color: INK }], [{ text: "□ 不动（标配）　□ 会点头招手　□ 会扭会跳（跟着音乐动）" }]],
  [[{ text: "联动", bold: true, color: INK }], [{ text: "□ 几只玩偶一起玩　□ 和机器狗一起玩（需要对方先提供动作清单）" }]],
  [[{ text: "服务", bold: true, color: INK }], [{ text: "□ 越聊越懂孩子　□ 远程升级　□ 手机一键连　□ 节日内容包　□ 家长管控" }]],
  [[{ text: "外观", bold: true, color: INK }], [{ text: "尺寸 ________　材质 ________　姿态 ________　（选了眼睛 / 信息窗 / 机芯，要先确认结构）" }]],
  [[{ text: "数量 / 交期", bold: true, color: INK }], [{ text: "数量 ________ 台　交期见正式报价单" }]],
], { tw: [1933, 6855] }));
children.push(new Paragraph({
  spacing: { before: 360, after: 0, line: 312 }, indent: { firstLine: 0 }, alignment: AlignmentType.CENTER,
  border: { top: { style: BorderStyle.SINGLE, size: 8, color: ACC, space: 10 } },
  children: [t("本方案不含价格，报价与交期以正式报价单为准", { bold: true, size: 24, color: INK, font: F_UI })],
}));

// ────────────────────────────── 文档装配 ──────────────────────────────
const doc = new Document({
  styles: {
    default: {
      document: {
        run: { font: F_BODY, size: 24, color: BODY },
        paragraph: { spacing: { line: 312 } },
      },
      heading1: {
        run: { font: F_HEAD, size: 32, bold: true, color: INK },
        paragraph: { spacing: { before: 240, after: 200, line: 312 } },
      },
      heading2: {
        run: { font: F_HEAD, size: 28, bold: true, color: INK },
        paragraph: { spacing: { before: 240, after: 160, line: 312 } },
      },
      heading3: {
        run: { font: F_HEAD, size: 24, bold: true, color: INK },
        paragraph: { spacing: { before: 200, after: 100, line: 312 } },
      },
    },
  },
  sections: [
    {
      properties: {
        page: {
          size: { width: 11906, height: 16838 },
          margin: { top: 0, bottom: 0, left: 0, right: 0 },
        },
      },
      children: buildCoverR4({
        title: "AI 智能玩偶 · 个性化配置方案",
        englishLabel: "AI SMART DOLL",
        subtitle: "26 款造型 · 一页一款 · 逐项勾选",
        metaLines: [
          "产品范围：26 款圣诞 / 节日造型",
          "方案内容：基础玩法 + 可选功能 + 逐款建议 + 配置单",
          "日期：2026-10-02",
          "本方案不含价格，报价与交期以正式报价单为准",
        ],
        footerLeft: "AI 智能玩偶 · 个性化配置方案",
        footerRight: "2026-10-02",
        logoPath: LOGO,
        logoRatio: 769 / 828,
        palette: P,
      }),
    },
    {
      properties: {
        type: SectionType.NEXT_PAGE,
        page: {
          size: { width: 11906, height: 16838 },
          margin: { top: 1440, bottom: 1440, left: 1701, right: 1417 },
          pageNumbers: { start: 1, formatType: NumberFormat.DECIMAL },
        },
      },
      headers: {
        default: new Header({
          children: [new Paragraph({
            alignment: AlignmentType.CENTER,
            spacing: { line: 312 },
            border: { bottom: { style: BorderStyle.SINGLE, size: 2, color: LINE, space: 4 } },
            children: [new TextRun({ text: "AI 智能玩偶 · 个性化配置方案", size: 18, color: HINT, font: F_UI })],
          })],
        }),
      },
      footers: {
        default: new Footer({
          children: [new Paragraph({
            alignment: AlignmentType.CENTER,
            spacing: { line: 312 },
            children: [
              new TextRun({ children: [PageNumber.CURRENT], size: 18, color: HINT, font: F_UI }),
            ],
          })],
        }),
      },
      children,
    },
  ],
});

Packer.toBuffer(doc).then((buf) => {
  fs.writeFileSync(OUT, buf);
  console.log("written:", OUT, buf.length, "bytes");
});
