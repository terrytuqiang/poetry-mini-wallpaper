"""参考脚本：从本机 SQLite 诗词库（poetry.db）精选李白 100 首简体候选。
注意：脚本中的数据库路径 D:\\chinese-poetry\\poetry.db 与 tangshisanbaishou.json 路径为本机示例路径，
在其他机器上使用时请改为自己的 chinese-poetry 数据路径。此脚本仅供选诗逻辑参考，仓库内已附带最终选好的 JSON 数据。
"""
import json, sqlite3, re

MAP = str.maketrans({'牀':'床','爲':'为','衆':'众','遶':'绕','峯':'峰','劒':'剑','嬾':'懒','躶':'裸','疎':'疏','荅':'答','羗':'羌','櫂':'棹','慙':'惭','羣':'群','羅':'罗','慾':'欲','懷':'怀','後':'后','雲':'云','風':'风','間':'间','見':'见','長':'长','東':'东','門':'门','國':'国','歸':'归','飛':'飞','花':'花'})
conn = sqlite3.connect(r'D:\chinese-poetry\poetry.db')
def strip_notes(s):
    s = re.sub(r'\([^)]*\)', ' ', s or '')
    return re.sub(r'（[^）]*）', ' ', s)
def parse_clauses(cs):
    s = strip_notes(cs)
    cls = []
    for x in re.split(r'[，。！？；,.!?\n\s]+', s):
        c = re.sub(r'[^\u4e00-\u9fff]', '', x).translate(MAP)
        if len(c) >= 4: cls.append(c)
    return cls

def clean_title(t):
    t = (t or '').translate(MAP).strip()
    if '·' in t: t = t.split('·', 1)[0]
    t = re.sub(r'\s*[0-9一二三四五六七八九十]+\s*$', '', t).strip()
    t = re.sub(r'[（(][^）)]*[）)]', '', t).strip()
    t = re.sub(r'(之一|之二|之三|之四|其[一二三四五六七八九十])$', '', t).strip()
    t = re.sub(r'[一二三四五六七八九十百]+首$', '', t).strip()
    return t

def valid_poem(t, cls):
    if t == '黄鹤楼送孟浩然之广陵': pass
    elif not (2 <= len(t) <= 8): return False
    if re.search(r'[0-9\s]', t) or t in ('句', '无题'): return False
    if not (4 <= len(cls) <= 8): return False
    ls = [len(x) for x in cls]
    if ls[0] not in (5, 7) or any(l != ls[0] for l in ls): return False
    if len(cls) > 6 and ls[0] != 5: return False
    return True

selected, used_keys, title_cnt = [], set(), {}
def try_add(t, cls, pop, tag):
    # dedup by poem first clause OR standard 静夜思/送友人 canonical guard
    fk = cls[0] + ('|' + str(len(cls)))
    if fk in used_keys: return False
    if t == '静夜思' and '床前明月光' not in ''.join(cls): return False  # keep only beloved standard text
    if tag == 'Tang' and title_cnt.get(t, 0) >= 3: return False
    used_keys.add(fk)
    title_cnt[t] = title_cnt.get(t, 0) + 1
    selected.append({'title': t, 'author': '李白', 'clauses': cls, 'pop': round(pop, 3), 'source_tag': tag})
    return True

cur = conn.execute("SELECT title_simp, content_simp, collection, pop FROM poems WHERE collection IN ('水墨唐诗','蒙学') AND author_simp LIKE '%李白%'").fetchall()
cur.sort(key=lambda r: (0 if ('床前明月光' in (r[1] or '')) else 1, 0 if r[2]=='水墨唐诗' else 1))
for ts, cs, col, pop in cur:
    cls = parse_clauses(cs)
    t = clean_title(ts)
    if t.startswith('清平调'): t = '清平调'
    if t.startswith('子夜吴歌'): t = '子夜吴歌'
    if valid_poem(t, cls): try_add(t, cls, 20.0, '300' if col == '蒙学' else 'Ink')

for kw in ['日照香炉', '故人西辞', '李白乘舟', '天门中断楚江开', '峨眉山月半轮秋', '谁家玉笛暗飞声']:
    r = conn.execute("SELECT title_simp, content_simp FROM poems WHERE collection='唐诗' AND author_simp='李白' AND content_simp LIKE ? ORDER BY pop DESC LIMIT 1", ('%'+kw+'%',)).fetchone()
    if r:
        t = clean_title(r[0])
        if t.startswith('望庐山瀑布'): t = '望庐山瀑布'
        cls = parse_clauses(r[1])
        if valid_poem(t, cls): try_add(t, cls, 20.0, 'Ink')

rows = conn.execute("SELECT title_simp, content_simp, pop FROM poems WHERE collection='唐诗' AND author_simp='李白' ORDER BY pop DESC").fetchall()
for ts, cs, pop in rows:
    if len(selected) >= 100: break
    t = clean_title(ts)
    if t.startswith('望庐山瀑布'): t = '望庐山瀑布'
    cls = parse_clauses(cs)
    if valid_poem(t, cls): try_add(t, cls, float(pop or 0), 'Tang')

print('总数:', len(selected))
jcl = sum(1 for p in selected if p['source_tag'] in ('300','Ink'))
print('出自三百首/通行名篇集的名篇数:', jcl)
for i, p in enumerate(selected[:35], 1): print(f"{i:2d}. 《{p['title']}》 {p['clauses'][0]} / {p['clauses'][1]}")
json.dump(selected, open(r'D:\tuqiang\Documents\deepseek-harness\default-workspace\wallpaper-mini\libai_poems100.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=2)