# -*- coding: utf-8 -*-
"""Bati Cephesi harita hatti - kisim B: sehirler, eyaletler, arazi, nehirler, tahkimat, dosyalar."""
import sys, os, json, math, pickle, collections
sys.path.insert(0, os.path.dirname(__file__))
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
import wf_common as C
from wf_common import ll2px, px2ll, SRC, WORK
from wf_cities import CITIES
from wf_rivers import RIVERS, DEPOSITS, BUNKERS

OUTDIR = sys.argv[1] if len(sys.argv) > 1 else '/home/claude/work/game_wf'
os.makedirs(f'{OUTDIR}/data/west', exist_ok=True); os.makedirs(f'{OUTDIR}/assets/maps/west', exist_ok=True)

lab_full = np.load(f'{WORK}/wf_lab.npy'); cof = np.load(f'{WORK}/coarse_in_fine.npy')
sb = pickle.load(open(f'{WORK}/wf_stage_b.pkl', 'rb')); N = sb['N']; ctry_raw = sb['ctry']
# ---- kirp
ys, xs = np.nonzero(lab_full > 0)
CX0, CX1 = max(0, xs.min() - 20), min(lab_full.shape[1], xs.max() + 21)
CY0, CY1 = max(0, ys.min() - 20), min(lab_full.shape[0], ys.max() + 21)
lab = lab_full[CY0:CY1, CX0:CX1]; cofc = cof[CY0:CY1, CX0:CX1]
H, W = lab.shape; print('harita', W, H, 'il', N)
def to_crop(lon, lat):
    x, y = ll2px(lon, lat); return float(x) - CX0, float(y) - CY0
def crop_ll(x, y):
    lo, la = px2ll(np.asarray(x, float) + CX0, np.asarray(y, float) + CY0); return lo, la

CODE = {'FR': 'FRA', 'DE': 'GER', 'BE': 'BEL', 'NL': 'NED', 'LU': 'LUX', 'CH': 'OUT', 'IT': 'OUT', 'ES': 'OUT'}
OUTNAME = {'CH': 'İsviçre', 'IT': 'İtalya', 'ES': 'İspanya'}
country = {i: CODE[ctry_raw[i]] for i in range(1, N + 1)}
outkind = {i: ctry_raw[i] for i in range(1, N + 1)}

# ---- geometri
objs = ndi.find_objects(lab)
area = np.bincount(lab.ravel(), minlength=N + 1)
label_pt = {}; rep_ll = {}
for i in range(1, N + 1):
    sl = objs[i - 1]; m = (lab[sl] == i)
    dt = ndi.distance_transform_edt(np.pad(m, 1))[1:-1, 1:-1]
    yy, xx = np.unravel_index(np.argmax(dt), dt.shape)
    label_pt[i] = (int(xx + sl[1].start), int(yy + sl[0].start))
    lo, la = crop_ll(label_pt[i][0], label_pt[i][1]); rep_ll[i] = (float(lo), float(la))
# komsuluk
pairs = {}
for a, b in ((lab[:, :-1], lab[:, 1:]), (lab[:-1, :], lab[1:, :])):
    m = (a != b) & (a > 0) & (b > 0)
    aa = np.minimum(a[m], b[m]); bb = np.maximum(a[m], b[m])
    key = aa.astype(np.int64) * 100000 + bb
    u, c = np.unique(key, return_counts=True)
    for k, cnt in zip(u, c): pairs[int(k)] = pairs.get(int(k), 0) + int(cnt)
adj = collections.defaultdict(set); shared = {}
for k, cnt in pairs.items():
    a, b = divmod(k, 100000)
    if cnt >= 4: adj[a].add(b); adj[b].add(a); shared[(a, b)] = cnt; shared[(b, a)] = cnt
print('komsuluk cifti', sum(len(v) for v in adj.values()) // 2)

# ---- ana kara ile baglantisiz kalan oynanabilir kucuk parcalari OUT yap
for code in ('FRA', 'GER', 'BEL', 'NED', 'LUX'):
    mem = {i for i in range(1, N + 1) if country[i] == code}
    seen = set(); comps = []
    for s0 in sorted(mem):
        if s0 in seen: continue
        q = [s0]; seen.add(s0); c = [s0]
        while q:
            a0 = q.pop()
            for b0 in adj[a0]:
                if b0 in mem and b0 not in seen: seen.add(b0); q.append(b0); c.append(b0)
        comps.append(c)
    comps.sort(key=len, reverse=True)
    for c in comps[1:]:
        votes = collections.Counter()
        for i in c:
            for b0 in adj[i]:
                if country[b0] not in (code, 'OUT'): votes[country[b0]] += shared.get((i, b0), 0)
        if votes:
            new_c = votes.most_common(1)[0][0]
            for i in c: country[i] = new_c
            print('baglantisiz', code, '->', new_c, c)
        else:
            for i in c: country[i] = 'OUT'; outkind[i] = 'IT'
            print('baglantisiz', code, '-> OUT', c)
# ---- sehirler -> iller
playable = {i for i in range(1, N + 1) if country[i] != 'OUT'}
cc2code = {'FR': 'FRA', 'DE': 'GER', 'BE': 'BEL', 'NL': 'NED', 'LU': 'LUX'}
nearest_cache = {}
def nearest_prov(x, y, code):
    if code not in nearest_cache:
        mask = np.isin(lab, [i for i in playable if country[i] == code])
        nearest_cache[code] = ndi.distance_transform_edt(~mask, return_distances=False, return_indices=True)
    idx = nearest_cache[code]; yy, xx = idx[0][y, x], idx[1][y, x]
    return int(lab[yy, xx])
prov_city = {}; city_prov = {}
for (n, la, lo, rk, cty, fl) in CITIES:
    if fl == 'o' or cty not in cc2code: continue
    x, y = to_crop(lo, la); xi, yi = int(round(x)), int(round(y))
    if not (0 <= xi < W and 0 <= yi < H): continue
    p = int(lab[yi, xi]); code = cc2code[cty]
    if p == 0 or country[p] != code: p = nearest_prov(xi, yi, code)
    city_prov[n] = p
    if p not in prov_city or prov_city[p][1] < rk: prov_city[p] = (n, rk, fl)
# Berlin vekili (Almanya basketenti): dogudaki en uc Alman ili
ger = [i for i in playable if country[i] == 'GER' and 1700 - CY0 <= label_pt[i][1] <= 2150 - CY0]
berlin = max(ger, key=lambda i: label_pt[i][0])
prov_city[berlin] = ('Berlin', 3, '')
city_prov['Berlin'] = berlin
print('Berlin vekili', berlin, rep_ll[berlin])
capital_of = {'FRA': city_prov['Paris'], 'GER': berlin, 'BEL': city_prov['Brüksel'], 'NED': city_prov['Amsterdam'], 'LUX': city_prov['Lüksemburg']}
print('baskentler', capital_of)
print('sehirli il', len(prov_city), 'sehirsiz', len(playable) - len(prov_city))

# ---- eyaletler: (ulke, kaba bolge)
coarse_of = {}
for i in range(1, N + 1):
    sl = objs[i - 1]; c = cofc[sl][lab[sl] == i]; c = c[c > 0]
    coarse_of[i] = int(np.bincount(c).argmax()) if len(c) else 0
groups = collections.defaultdict(list)
for i in playable: groups[(country[i], coarse_of[i])].append(i)
def group_adj_score(ga, gb):
    return sum(shared.get((a, b), 0) for a in ga for b in gb)
gl = {k: list(v) for k, v in groups.items()}
changed = True
while changed:
    changed = False
    for k in sorted(gl, key=lambda k: len(gl[k])):
        if k not in gl or len(gl[k]) >= 3 or k[0] == 'LUX': continue
        best = None
        for k2 in gl:
            if k2 == k or k2[0] != k[0]: continue
            sc = group_adj_score(gl[k], gl[k2])
            if sc > 0 and (best is None or sc > best[0]): best = (sc, k2)
        if best is None: continue
        gl[best[1]] = gl[best[1]] + gl.pop(k); changed = True
        break
print('eyalet sayisi', len(gl), collections.Counter(k[0] for k in gl))
# buyuk eyaletleri (>16 il) ikiye bol (x'e gore)
def split_big(gl, limit=14):
    out = {}
    for k, v in gl.items():
        if len(v) <= limit: out[k] = v; continue
        pts = np.array([label_pt[i] for i in v], float)
        axis = 0 if np.ptp(pts[:, 0]) >= np.ptp(pts[:, 1]) else 1
        med = np.median(pts[:, axis]); a = [i for i, p in zip(v, pts) if p[axis] <= med]; b = [i for i, p in zip(v, pts) if p[axis] > med]
        out[(k[0], k[1], 0)] = a; out[(k[0], k[1], 1)] = b
    return out
gl = split_big(gl)
states = {}; state_of = {}
cnt_by_c = collections.Counter()
for k in sorted(gl, key=lambda k: (k[0], min(label_pt[i][1] for i in gl[k]))):
    cnt_by_c[k[0]] += 1; sid = f'{k[0].lower()}_{cnt_by_c[k[0]]}'
    states[sid] = dict(id=sid, country=k[0], provinces=sorted(gl[k]))
    for i in gl[k]: state_of[i] = sid
# eyalet merkezleri / adlari
for sid, s in states.items():
    cs = sorted([(prov_city[p][1], prov_city[p][0], p) for p in s['provinces'] if p in prov_city], key=lambda t: (-t[0], t[1]))
    s['cities'] = [c[1] for c in cs]
    if cs: s['center'] = cs[0][2]; s['name'] = f'{cs[0][1]} Bölgesi'
    else:
        cxm = np.mean([label_pt[p][0] for p in s['provinces']]); cym = np.mean([label_pt[p][1] for p in s['provinces']])
        s['center'] = min(s['provinces'], key=lambda p: (label_pt[p][0] - cxm) ** 2 + (label_pt[p][1] - cym) ** 2)
        s['name'] = f'{s["id"]} Bölgesi'
# ulke baskent eyaleti merkezini baskent il yap
for code, cp in capital_of.items():
    if cp in state_of: states[state_of[cp]]['center'] = cp
# bazi ozel eyalet adlari
SPECIAL = {'Berlin': 'Reich Merkezi', 'Paris': 'Île-de-France', 'Brüksel': 'Brabant', 'Amsterdam': 'Kuzey Hollanda', 'Lüksemburg': 'Lüksemburg',
           'Essen': 'Ruhr', 'Metz': 'Lorraine', 'Strasbourg': 'Alsace', 'Lille': 'Nord', 'Köln': 'Köln-Aachen', 'Liège': 'Liège-Wallonya', 'Saarbrücken': 'Saar'}
for sid, s in states.items():
    if s['cities']:
        top = s['cities'][0]
        if top in SPECIAL: s['name'] = SPECIAL[top] + ' Bölgesi' if top not in ('Lüksemburg', 'Paris') else SPECIAL[top]
names_seen = collections.Counter(s['name'] for s in states.values())
for sid, s in states.items():
    if names_seen[s['name']] > 1:
        s['name'] = f"{s['name']} ({'Kuzey' if label_pt[s['center']][1] < np.mean([label_pt[p][1] for p in s['provinces']]) else 'Güney'})"
for sid, s in states.items(): pass

# ---- arazi (HOI4 ornekleme)
t = np.array(Image.open(f'{SRC}/../work/src_assets/Terrain_map.png')) if os.path.exists(f'{SRC}/../work/src_assets/Terrain_map.png') else np.array(Image.open('/home/claude/work/src_assets/Terrain_map.png'))
hf = json.load(open(f'{WORK}/hoi4_fit.json'))
def mil(lat): r = np.radians(lat); return 1.25 * np.log(np.tan(np.pi / 4 + 0.4 * r))
IDX = {0: 'plains', 1: 'mountain', 2: 'forest', 3: 'hills', 7: 'marsh'}
terrain = {}
for i in range(1, N + 1):
    sl = objs[i - 1]; yy, xx = np.nonzero(lab[sl] == i)
    yy = yy[::7] + sl[0].start; xx = xx[::7] + sl[1].start
    lo, la = crop_ll(xx, yy)
    hx = np.clip(np.round(hf['a'] + hf['kx'] * lo).astype(int), 0, t.shape[1] - 1)
    hy = np.clip(np.round(hf['c'] - hf['d'] * mil(la)).astype(int), 0, t.shape[0] - 1)
    v = t[hy, hx]; votes = collections.Counter(int(a) for a in v if int(a) in IDX)
    terrain[i] = IDX[votes.most_common(1)[0][0]] if votes else 'plains'
def dkm(lo1, la1, lo2, la2):
    return math.hypot((lo1 - lo2) * 111.0 * math.cos(math.radians((la1 + la2) / 2)), (la1 - la2) * 111.0)
def terr_rules(i, cur):
    lo, la = rep_ll[i]; c = country[i]
    if c == 'OUT': return 'mountain' if outkind[i] in ('CH', 'IT') else 'mountain'
    if dkm(lo, la, 5.4, 50.0) < 70 or dkm(lo, la, 4.8, 49.75) < 40 or dkm(lo, la, 6.3, 50.15) < 35: return 'forest'     # Ardennes / Eifel bati
    if dkm(lo, la, 7.0, 48.1) < 45 or dkm(lo, la, 8.1, 48.0) < 50 or dkm(lo, la, 6.0, 46.8) < 60: return 'mountain'   # Vosges / Kara Orman / Jura
    if dkm(lo, la, 6.6, 50.1) < 40 or dkm(lo, la, 7.5, 49.8) < 45: return 'hills'                                     # Eifel / Hunsruck
    if c == 'NED':
        if lo < 5.3 and la > 51.3: return 'marsh'
        return 'plains' if cur != 'forest' else 'forest'
    if c in ('BEL', 'LUX') and la > 50.55 and lo < 5.7 and cur != 'forest': return 'plains'
    if c == 'FRA' and la > 49.3 and lo < 4.5: return 'plains'
    if c == 'FRA' and 48.3 < la < 49.6 and 3.3 < lo < 5.3: return 'plains'
    if c == 'FRA' and 47.8 < la < 49.6 and 1.0 < lo < 3.5: return 'plains'
    if c == 'FRA' and 47.6 < la < 49.0 and 7.3 < lo < 8.1: return 'plains'
    if c == 'GER' and la > 51.0 and 6.0 < lo < 9.0 and cur != 'forest': return 'plains'
    if c == 'GER' and la > 52.0 and cur not in ('marsh',): return 'plains'
    return cur
for i in range(1, N + 1): terrain[i] = terr_rules(i, terrain[i])
for p, (n, rk, fl) in prov_city.items():
    if rk >= 2: terrain[p] = 'urban'
for p in (city_prov['Essen'], city_prov['Dortmund'], city_prov['Duisburg'], city_prov['Düsseldorf']): terrain[p] = 'urban'
print('arazi', collections.Counter(terrain[i] for i in playable))

# ---- altyapi
infra = {}
base = {'plains': 3, 'hills': 2, 'forest': 2, 'mountain': 1, 'marsh': 2, 'urban': 3}
for i in range(1, N + 1):
    v = base.get(terrain[i], 2)
    if i in prov_city: rk = prov_city[i][1]; v += 2 if rk >= 2 else (1 if rk == 1 else 0)
    if country[i] in ('GER', 'NED', 'BEL', 'LUX'): v += 1
    infra[i] = int(min(5, max(1, v)))
# ---- kiyi
coastal = set()
for a, b in ((lab[:, :-1], lab[:, 1:]), (lab[:-1, :], lab[1:, :])):
    m = (a == 0) & (b > 0); coastal.update(np.unique(b[m]).tolist()); m = (b == 0) & (a > 0); coastal.update(np.unique(a[m]).tolist())
# ---- iklim
def climate(lo, la, c):
    if c == 'OUT': return 'continental'
    if la < 44.3 and lo > 2.0: return 'mediterranean'
    if (lo < 2.5 and la > 46.5) or (la > 50.0 and lo < 9.0) or (c == 'GER' and la > 52.2): return 'atlantic'
    return 'continental'
clim = {i: climate(rep_ll[i][0], rep_ll[i][1], country[i]) for i in range(1, N + 1)}

# ---- fabrikalar / kaynaklar / tahkimat
FACT = {'Paris': (14, 7), 'Lyon': (5, 3), 'Marseille': (3, 1), 'Lille': (4, 3), 'Toulouse': (2, 2), 'Bordeaux': (2, 1), 'Nantes': (2, 2),
        'Saint-Étienne': (1, 3), 'Metz': (2, 2), 'Strasbourg': (2, 1), 'Mulhouse': (1, 1), 'Rouen': (2, 1), 'Le Havre': (1, 1), 'Reims': (1, 1),
        'Nancy': (1, 1), 'Bourges': (1, 2), 'Orléans': (1, 1), 'Rennes': (1, 1), 'Tours': (1, 0), 'Dijon': (1, 1), 'Clermont-Ferrand': (2, 1),
        'Brüksel': (3, 1), 'Anvers': (3, 1), 'Gent': (1, 0), 'Liège': (2, 3), 'Charleroi': (1, 2), 'Namur': (0, 1),
        'Amsterdam': (3, 0), 'Rotterdam': (3, 1), 'Lahey': (1, 0), 'Eindhoven': (2, 1), 'Utrecht': (1, 0), 'Lüksemburg': (1, 2),
        'Berlin': (20, 12), 'Essen': (9, 6), 'Dortmund': (4, 3), 'Duisburg': (4, 3), 'Düsseldorf': (5, 3), 'Köln': (6, 3), 'Frankfurt': (5, 2),
        'Mannheim': (3, 2), 'Stuttgart': (5, 3), 'Hannover': (4, 2), 'Hamburg': (7, 3), 'Bremen': (3, 2), 'Kassel': (2, 3), 'Braunschweig': (2, 2),
        'Karlsruhe': (2, 1), 'Saarbrücken': (2, 2), 'Mainz': (1, 1), 'Wuppertal': (2, 1), 'Bielefeld': (1, 1), 'Münster': (1, 0), 'Kiel': (2, 2),
        'Würzburg': (1, 0), 'Kaiserslautern': (1, 0), 'Aachen': (1, 1), 'Osnabrück': (1, 1)}
for sid, s in states.items():
    ctr = s['center']; s['climate'] = clim[ctr]
    rk_sum = sum(prov_city[p][1] for p in s['provinces'] if p in prov_city)
    s['slots'] = int(min(12, 2 + rk_sum + (1 if s['cities'] else 0)))
    civ = mil = 0
    for p in s['provinces']:
        if p in prov_city: c_, m_ = FACT.get(prov_city[p][0], (0, 0)); civ += c_; mil += m_
    s['civ'] = civ; s['mil'] = mil
    s['infra'] = int(round(np.mean([infra[p] for p in s['provinces']]))); s['res'] = {}
nearest_all = ndi.distance_transform_edt(lab == 0, return_distances=False, return_indices=True)
def prov_at(lon, lat):
    x, y = to_crop(lon, lat); xi = min(max(int(round(x)), 0), W - 1); yi = min(max(int(round(y)), 0), H - 1)
    p = int(lab[yi, xi])
    if p == 0: p = int(lab[nearest_all[0][yi, xi], nearest_all[1][yi, xi]])
    return p
prov_res = collections.defaultdict(dict)
for (typ, la, lo, amt) in DEPOSITS:
    p = prov_at(lo, la)
    if country[p] == 'OUT': continue
    prov_res[p][typ] = prov_res[p].get(typ, 0) + amt
    s = states[state_of[p]]; s['res'][typ] = s['res'].get(typ, 0) + amt
bunk = {i: 0 for i in range(1, N + 1)}
assert len(BUNKERS) == 40, len(BUNKERS)
BUNK_C = ['FRA'] * 16 + ['GER'] * 12 + ['BEL'] * 6 + ['NED'] * 6
for (bla, blo, lv, r), bc in zip(BUNKERS, BUNK_C):
    for i in playable:
        if country[i] != bc: continue
        lo, la = rep_ll[i]
        if dkm(lo, la, blo, bla) <= r: bunk[i] = max(bunk[i], lv)
    p = prov_at(blo, bla)
    if country[p] != bc: p = nearest_prov(*[int(round(v)) for v in to_crop(blo, bla)], bc)
    bunk[p] = max(bunk[p], lv)
# Karakter: bunker olan ilde sehir yoksa da arazi dagli/tepelik kalsin
print('tahkimatli il', sum(1 for v in bunk.values() if v > 0), collections.Counter(bunk.values()))

# ---- nehirler
def catmull(pts, n=20):
    pts = [pts[0]] + pts + [pts[-1]]; out = []
    for i in range(1, len(pts) - 2):
        p0, p1, p2, p3 = [np.array(q, float) for q in pts[i - 1:i + 3]]
        for k in range(n):
            tt = k / n
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * tt + (2 * p0 - 5 * p1 + 4 * p2 - p3) * tt ** 2 + (-p0 + 3 * p1 - 3 * p2 + p3) * tt ** 3))
    out.append(np.array(pts[-2], float)); return out
SS = 2
rimg = Image.new('RGBA', (W * SS, H * SS), (0, 0, 0, 0)); rd = ImageDraw.Draw(rimg)
river_edges = set()
for name, big, wp in RIVERS:
    xy = [to_crop(lo, la) for la, lo in wp]
    dense = catmull(xy, 20)
    rd.line([(p[0] * SS, p[1] * SS) for p in dense], fill=(58, 120, 200, 255), width=(6 if big else 4) * SS, joint='curve')
    prev = 0
    for p, q in zip(dense, dense[1:]):
        L = int(max(abs(q[0] - p[0]), abs(q[1] - p[1]))) + 1
        for k in range(L):
            x = int(round(p[0] + (q[0] - p[0]) * k / L)); y = int(round(p[1] + (q[1] - p[1]) * k / L))
            if 0 <= x < W and 0 <= y < H:
                c = int(lab[y, x])
                if c > 0:
                    if prev > 0 and c != prev and c in adj.get(prev, ()):
                        river_edges.add((min(c, prev), max(c, prev)))
                    prev = c
rimg = rimg.resize((W, H), Image.LANCZOS)
ra = np.array(rimg); ra[..., 3] = np.where(lab > 0, ra[..., 3], 0); rimg = Image.fromarray(ra)
rimg.save(f'{OUTDIR}/assets/maps/west/rivers.png', optimize=True)
river_nb = collections.defaultdict(list)
for a, b in river_edges: river_nb[a].append(b); river_nb[b].append(a)
print('nehir kenari', len(river_edges))

# ---- il adlari (sehirsizler: en yakin sehir + yon)
DIRN = ['Doğusu', 'Güneydoğusu', 'Güneyi', 'Güneybatısı', 'Batısı', 'Kuzeybatısı', 'Kuzeyi', 'Kuzeydoğusu']
placed = [(p, prov_city[p][0]) for p in prov_city]
names = {}
for i in range(1, N + 1):
    if i in prov_city: names[i] = prov_city[i][0]; continue
    if country[i] == 'OUT': continue
    cands = [(p, n) for p, n in placed if country[p] == country[i]]
    p, n = min(cands, key=lambda t: (label_pt[t[0]][0] - label_pt[i][0]) ** 2 + (label_pt[t[0]][1] - label_pt[i][1]) ** 2)
    dx = label_pt[i][0] - label_pt[p][0]; dy = label_pt[i][1] - label_pt[p][1]
    ang = math.degrees(math.atan2(dy, dx)) % 360; k = int(((ang + 22.5) % 360) // 45)
    names[i] = f'{n} {DIRN[k]}'
seen = collections.Counter()
for i in sorted(names):
    nm = names[i]
    if i in prov_city: seen[nm] += 1; continue
    seen[nm] += 1
    if seen[nm] > 1: names[i] = f'{nm} {["", "II", "III", "IV", "V"][min(seen[nm] - 1, 4)]}'
oc = collections.Counter()
for i in range(1, N + 1):
    if country[i] == 'OUT': oc[outkind[i]] += 1; names[i] = f'{OUTNAME[outkind[i]]} {oc[outkind[i]]}'

# ---- JSON
provs = []
for i in range(1, N + 1):
    c = country[i]
    provs.append(dict(id=i, name=names[i], state=state_of.get(i, ''), country=c, blocked=(c in ('OUT', 'BEL', 'NED', 'LUX')),
                      label=list(label_pt[i]), area=int(area[i]), terrain=terrain[i], infra=infra[i], bunk=int(bunk[i]),
                      neighbors=sorted(adj.get(i, [])), rivers=sorted(river_nb.get(i, [])),
                      city=(dict(name=prov_city[i][0], rank=prov_city[i][1]) if i in prov_city else None),
                      coastal=(i in coastal), climate=clim[i], res=prov_res.get(i, {}),
                      port=bool(i in prov_city and 'p' in prov_city[i][2])))
json.dump(dict(map_w=W, map_h=H, provinces=provs), open(f'{OUTDIR}/data/west/provinces.json', 'w'), ensure_ascii=False)
sj = []
for sid, s in states.items():
    sj.append(dict(id=sid, name=s['name'], country=s['country'], provinces=s['provinces'], center=s['center'], slots=s['slots'],
                   civ=s['civ'], mil=s['mil'], infra=s['infra'], climate=s['climate'], res=s['res'], cities=s['cities']))
json.dump(sj, open(f'{OUTDIR}/data/west/states.json', 'w'), ensure_ascii=False)
idimg = np.zeros((H, W, 3), np.uint8); idimg[..., 0] = lab & 255; idimg[..., 1] = (lab >> 8) & 255
Image.fromarray(idimg).save(f'{OUTDIR}/assets/maps/west/province_id.png', optimize=True)
SIDE = {'FRA': 'REP', 'GER': 'NAC', 'BEL': 'POR', 'NED': 'POR', 'LUX': 'POR', 'OUT': 'OUT'}
ctrl = {i: SIDE[country[i]] for i in range(1, N + 1)}
json.dump({str(k): v for k, v in ctrl.items()}, open(f'{OUTDIR}/data/west/start_control.json', 'w'))
pickle.dump(dict(N=N, W=W, H=H, country=country, label_pt=label_pt, names=names, city_prov=city_prov, prov_city=prov_city, capital_of=capital_of,
                 state_of=state_of, states=states, terrain=terrain, bunk=bunk, adj={k: sorted(v) for k, v in adj.items()}, area=area, CX0=CX0, CY0=CY0,
                 rep_ll=rep_ll, outkind=outkind), open(f'{WORK}/wf_stage_c.pkl', 'wb'))
# ---- kontrol goruntuleri
TC = {'plains': (235, 235, 150), 'hills': (214, 170, 110), 'mountain': (130, 130, 140), 'forest': (110, 170, 100), 'urban': (120, 120, 120), 'marsh': (100, 140, 120)}
pal = np.zeros((N + 1, 3), np.uint8); pal[0] = (203, 229, 253)
for i in range(1, N + 1): pal[i] = TC.get(terrain[i], (200, 200, 200)) if country[i] != 'OUT' else (170, 170, 170)
im = Image.fromarray(pal[lab]); im.paste(rimg, (0, 0), rimg)
dr = ImageDraw.Draw(im)
edge = np.zeros(lab.shape, bool); edge[:, 1:] |= lab[:, 1:] != lab[:, :-1]; edge[1:, :] |= lab[1:, :] != lab[:-1, :]
arr = np.array(im); arr[edge & (lab > 0)] = (60, 60, 60); im = Image.fromarray(arr); dr = ImageDraw.Draw(im)
for i in range(1, N + 1):
    if i in prov_city:
        x, y = label_pt[i]; dr.text((x - 20, y - 5), prov_city[i][0], fill=(0, 0, 0))
    if bunk[i] > 0:
        x, y = label_pt[i]; dr.text((x - 4, y + 8), f'B{bunk[i]}', fill=(200, 0, 0))
im.save(f'{WORK}/wf_check_terrain.png'); print('ok', im.size)
