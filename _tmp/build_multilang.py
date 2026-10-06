# -*- coding: utf-8 -*-
"""把 products.json 升级为三语目录（zh 原文 + en/es 翻译）。

- en/es **产品名**：从数据库导出的 agent_name 提取（官方口径，非机器翻译）
- en/es **简介/分类/线名**：App 侧人工翻译（AI 初稿，建议西语母语者复核）

产物：覆盖写入两份副本（仓库根 data/ 与 flutter_app/data/ —— 本机实测两份是
副本不是联接，改一边不会同步另一边）。原文件备份为 *.bak-multilang。
"""
import json
import re
import shutil

SRC = 'C:/AITOY/app/data/products.json'
DEST2 = 'C:/AITOY/app/flutter_app/data/products.json'
TSV = 'C:/AITOY/_tmp/agents_multilang.tsv'

# ---- 1) 从 DB 导出的 agent_name 建官方多语言名表：zh_agent_id -> (en, es) ----
name_en: dict[str, str] = {}
name_es: dict[str, str] = {}
with open(TSV, encoding='utf-8') as f:
    for ln in f.read().splitlines()[1:]:
        parts = ln.split('\t')
        if len(parts) != 2:
            continue
        aid, nm = parts[0].strip(), parts[1].strip()
        nm = re.sub(r'·\s*(English|Espanol|中文)\s*$', '', nm).strip()
        if aid.endswith('_en'):
            name_en[aid] = nm
        elif aid.endswith('_es'):
            name_es[aid] = nm

# ---- 2) 人工翻译表 ----
LINE_NAMES = {
    'doll': {'en': 'AI Plush Toys', 'es': 'Juguetes de Peluche con IA'},
    'dog': {'en': 'AI Robot Dog', 'es': 'Perro Robot con IA'},
}
CATEGORY_NAMES = {
    '大玩偶/摆件': {'en': 'Large Plush / Figurine', 'es': 'Peluche Grande / Figura'},
    '中玩偶/摆件': {'en': 'Medium Plush / Figurine', 'es': 'Peluche Mediano / Figura'},
    '小玩偶/挂件': {'en': 'Small Plush / Pendant', 'es': 'Peluche Pequeño / Colgante'},
    '抱枕/扁平类': {'en': 'Pillow / Flat', 'es': 'Cojín / Plano'},
    '发光/音乐类': {'en': 'Light-up / Musical', 'es': 'Luminoso / Musical'},
}
DESC = {
 'doll-row05': {
  'en': 'Six standing Santa figurines, 63×22×18cm, with tall cone hats, long white beards and white boots, each holding a small horn and a wreath — lined up like a little squad.',
  'es': 'Seis figuras de Papá Noel de pie, 63×22×18cm, con altos gorros cónicos, largas barbas blancas y botas blancas, cada uno con una trompeta y una corona — alineados como un pequeño escuadrón.'},
 'doll-row06': {
  'en': 'Two hanging elves, 60×27×9cm, with red-and-green parachute hats, plaid pointed hats and green shoes — they sway gently by the window.',
  'es': 'Dos elfos colgantes, 60×27×9cm, con gorros-paracaídas rojos y verdes, gorros de pico a cuadros y zapatos verdes — se balancean suavemente junto a la ventana.'},
 'doll-row07': {
  'en': 'Two plush reindeer, about 32cm, one standing and one lying down, both with antlers; the lying one weighs ~0.45kg, the standing one ~0.51kg.',
  'es': 'Dos renos de peluche, unos 32cm, uno de pie y otro recostado, ambos con astas; el recostado pesa ~0,45kg y el de pie ~0,51kg.'},
 'doll-row08': {
  'en': 'A 30cm teddy bear in cream or light brown, wearing a Santa hat and a striped scarf — just right for a hug.',
  'es': 'Un osito de peluche de 30cm en color crema o marrón claro, con gorro de Papá Noel y bufanda a rayas — perfecto para abrazar.'},
 'doll-row09': {
  'en': 'A green fuzzy cone Christmas tree in 30/40/60cm, topped with a yellow star and trimmed with red berries and bows — the same lines work for all three sizes.',
  'es': 'Un árbol de Navidad cónico de felpa verde en 30/40/60cm, coronado por una estrella amarilla y decorado con bayas rojas y lazos — las mismas frases sirven para los tres tamaños.'},
 'doll-row10': {
  'en': 'A 33×15×20cm standing gnome with a tall striped cone hat and a white beard covering his face, leaning on a ski pole — great by the door or in the hallway.',
  'es': 'Un gnomo de pie de 33×15×20cm con alto gorro cónico a rayas y barba blanca que le cubre la cara, apoyado en un bastón de esquí — ideal junto a la puerta o en el recibidor.'},
 'doll-row11': {
  'en': 'A 28×17×11cm gnome with a snow-dotted red hat and an apron, holding a gingerbread man — perfect by the fireplace or on the dining table.',
  'es': 'Un gnomo de 28×17×11cm con gorro rojo nevado y delantal, sosteniendo un hombre de jengibre — perfecto junto a la chimenea o en la mesa.'},
 'doll-row12': {
  'en': 'Two elf dolls, 27×15×9cm with 17cm legs, with eyes and pointed ears, plaid outfits and long stockings — they sit and stand steadily on their own.',
  'es': 'Dos muñecos elfos, 27×15×9cm con piernas de 17cm, con ojos y orejas puntiagudas, ropa a cuadros y calcetines largos — se mantienen de pie o sentados con estabilidad.'},
 'doll-row13': {
  'en': 'A set of three dotted cone-hat gnomes in 36/30/19cm, with grey fur beards and little gloves; the name mentions "light-up" — please check the sample for actual lighting; if not, present them as three quiet figurines.',
  'es': 'Un juego de tres gnomos con gorro cónico de puntos, en 36/30/19cm, con barba de pelo gris y guantes; el nombre menciona "luminoso" — confirma con la muestra si tiene luz; si no, preséntalos como tres figuras tranquilas.'},
 'doll-row14': {
  'en': 'A 34×17×8cm elder elf in a knit pointed hat, with snow on his long beard and little bells on his antlers — he glows warmly.',
  'es': 'Un elfo anciano de 34×17×8cm con gorro de punto, nieve en la larga barba y cascabeles en las astas — brilla con luz cálida.'},
 'doll-row15': {
  'en': 'A set of three glowing snowman dolls, 21×11×11cm, with carrot noses and tri-color knit pom hats — they glow warmly.',
  'es': 'Un juego de tres muñecos de nieve luminosos, 21×11×11cm, con nariz de zanahoria y gorros de borla tricolor — brillan con luz cálida.'},
 'doll-row16': {
  'en': 'Two 23×15cm gnome pendants with big beards, knit hats and little boots — clip them on your bag or keys and take them along.',
  'es': 'Dos colgantes de gnomo de 23×15cm, con gran barba, gorros de punto y botitas — cuélgalos de la mochila o las llaves y llévalos contigo.'},
 'doll-row17': {
  'en': 'Four hat-and-beard pendants, 24×8×5cm, with no body or eyes; one wears orange antlers — the reindeer one.',
  'es': 'Cuatro colgantes de gorro y barba, 24×8×5cm, sin cuerpo ni ojos; uno lleva astas naranjas — el reno.'},
 'doll-row18': {
  'en': 'Two 21×10×10cm mice — one in a Santa hat, one in a chef hat and apron — clip one on your bag or keep one in the kitchen.',
  'es': 'Dos ratoncitos de 21×10×10cm — uno con gorro de Papá Noel y otro con gorro de cocinero y delantal — cuélgalos de la mochila o déjalos en la cocina.'},
 'doll-row19': {
  'en': 'A set of six gnome ornaments, 16×7×4cm each, with pointed hats and white beards covering their faces — made for the tree or the door.',
  'es': 'Un juego de seis adornos de gnomo, 16×7×4cm cada uno, con gorros puntiagudos y barbas blancas que cubren sus caras — para el árbol o la puerta.'},
 'doll-row20': {
  'en': 'A set of six gnome ornaments, 16×7×7cm each, with glowing yellow cone bodies — hang them in a row like a string of lights.',
  'es': 'Un juego de seis adornos de gnomo, 16×7×7cm cada uno, con cuerpos cónicos amarillos luminosos — cuélgalos en fila como una tira de luces.'},
 'doll-row21': {
  'en': 'A small Christmas tree plush with little legs, 22×9cm, in green or snowy white, with eyes and a red nose — stands on the desk by itself.',
  'es': 'Un pequeño árbol de Navidad de peluche con patitas, 22×9cm, en versión verde o blanca con nieve, con ojos y nariz roja — se mantiene de pie sobre la mesa.'},
 'doll-row22': {
  'en': 'A single white fuzzy snowman pendant, 11cm, 0.05kg, with a red hat, blue scarf and a golden clasp on top — clip it on your bag.',
  'es': 'Un colgante de muñeco de nieve blanco y suave, 11cm, 0,05kg, con gorro rojo, bufanda azul y un enganche dorado — cuélgalo de tu mochila.'},
 'doll-row23': {
  'en': 'A 20cm orange pumpkin pillow, 0.15kg, with a green stem, big white eyes, a stitched smile and tiny sewn hands and feet — to hug or lean on.',
  'es': 'Un cojín de calabaza naranja de 20cm, 0,15kg, con tallo verde, grandes ojos blancos, sonrisa cosida y manitas y piececitos — para abrazar o apoyar.'},
 'doll-row24': {
  'en': 'A 20cm cream egg-shaped skull pillow, 0.15kg, with a skull face, embroidered ribs and little hands and feet — soft to hug.',
  'es': 'Un cojín de calavera en forma de huevo color crema, 20cm, 0,15kg, con cara de calavera, costillas bordadas y manitas y piececitos — muy suave.'},
 'doll-row25': {
  'en': 'Two flat gingerbread figures, 25×20×6cm — one in a chef hat and apron, one in a Santa hat and overalls.',
  'es': 'Dos figuras planas de hombre de jengibre, 25×20×6cm — uno con gorro de cocinero y delantal, otro con gorro de Papá Noel y peto.'},
 'doll-row26': {
  'en': 'Two warm-yellow glowing bunnies, 11×11×24cm each, in floral dresses holding Easter eggs — an Easter scene (with sunflowers).',
  'es': 'Dos conejitos luminosos de color amarillo cálido, 11×11×24cm cada uno, con vestidos floreados y huevos de Pascua — una escena de Pascua (con girasoles).'},
 'doll-row27': {
  'en': 'Three Santas riding a green sleigh, 41×25×10cm, in knit hats and red coats with a pine-wreath backdrop — sized just right for a desktop.',
  'es': 'Tres Papás Noel montados en un trineo verde, 41×25×10cm, con gorros de punto y abrigos rojos sobre un fondo de corona de pino — perfecto para el escritorio.'},
 'doll-row28': {
  'en': 'Two warm-yellow glowing round figures, 10×7×7cm, white round bodies with sewn buttons, brown scarves and fuzzy ears — snowman-inspired balls.',
  'es': 'Dos figuras redondas luminosas de color amarillo cálido, 10×7×7cm, cuerpos blancos con botones cosidos, bufandas marrones y orejas de felpa — bolitas inspiradas en el muñeco de nieve.'},
 'doll-row29': {
  'en': 'Six glowing hat-and-beard ornaments, 20×15×10cm, with no body or eyes — only the hats and white beards glow.',
  'es': 'Seis adornos luminosos de gorro y barba, 20×15×10cm, sin cuerpo ni ojos — solo brillan los gorros y las barbas blancas.'},
 'doll-row30': {
  'en': 'A dancing electric Santa, 16×11.5×33cm, holding a green light ball, head swaying side to side with built-in music — lively the moment it is on.',
  'es': 'Un Papá Noel eléctrico que baila, 16×11.5×33cm, con una bola de luz verde en la mano, la cabeza girando de lado a lado y música incorporada — alegre desde que se enciende.'},
}

with open(SRC, encoding='utf-8') as f:
    data = json.load(f)


def official_names(agents: dict) -> dict:
    zh_id = (agents or {}).get('zh', '')
    en_id = (agents or {}).get('en', '')
    es_id = (agents or {}).get('es', '')
    return {
        'en': name_en.get(en_id, ''),
        'es': name_es.get(es_id, ''),
    }


missing = []
for line in data['productLines']:
    lid = line['id']
    ln = LINE_NAMES.get(lid, {})
    line['names'] = {'zh': line['name'], 'en': ln.get('en', ''), 'es': ln.get('es', '')}
    for m in line.get('models', []):
        off = official_names(m.get('agents', {}))
        if not off['en'] or not off['es']:
            missing.append(m['modelId'])
        m['names'] = {'zh': m['name'], 'en': off['en'], 'es': off['es']}
        d = DESC.get(m['modelId'], {})
        m['descs'] = {'zh': m.get('desc', ''), 'en': d.get('en', ''), 'es': d.get('es', '')}
        cat = m.get('category')
        if cat:
            c = CATEGORY_NAMES.get(cat, {})
            m['categoryNames'] = {'zh': cat, 'en': c.get('en', ''), 'es': c.get('es', '')}

if missing:
    print('!! 缺官方 multi 名字的型号:', missing)
else:
    print('全部 %d 个型号拿到官方 en/es 名' % sum(len(l.get('models', [])) for l in data['productLines']))

# 备份 + 写两份
for path in (SRC, DEST2):
    shutil.copy2(path, path + '.bak-multilang')
    with open(path, 'w', encoding='utf-8') as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
        f.write('\n')
    print('已写入:', path)

# 抽查
m = data['productLines'][0]['models'][0]
print('样例:', json.dumps({'modelId': m['modelId'], 'names': m['names'],
                         'descs.en': m['descs']['en'][:60],
                         'categoryNames.es': m['categoryNames']['es']}, ensure_ascii=False, indent=1))
