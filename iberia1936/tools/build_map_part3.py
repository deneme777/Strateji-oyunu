"""Part 3: terrain, infra, rivers, resources, start scenario, final files."""
import numpy as np, json, math, os, collections, pickle
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
from build_map_part1 import *
from cities import CITIES
from rivers import RIVERS, DEPOSITS
import build_map_part2 as P2   # re-uses (re-runs) stage 2 in-process

OUT = '/home/claude/game'
fine = P2.fine; N = P2.N
label_pt = P2.label_pt; rep_ll = P2.rep_ll; country = P2.country; state_of = P2.state_of; states = P2.states
prov_city = P2.prov_city; city_prov = P2.city_prov; adjraw = P2.adjraw; area = P2.area; mainland = P2.mainland

# ---------------- terrain from HoI4 terrain map (inverse sampling)
t = np.array(Image.open('/home/claude/src/Terrain_map.png').convert('RGB')).astype(int)
TCOL = {'plains': (248,255,153), 'mountain': (157,192,208), 'hills': (255,129,66), 'forest': (89,199,85),
        'desert': (255,63,0), 'urban': (120,120,120), 'marsh': (76,96,35), 'jungle': (127,191,0)}
tnames = list(TCOL); tcols = np.array([TCOL[k] for k in tnames])
xW0, xE0, yN0, yS0 = 229, 2715, 2558, 4806; lonW0, lonE0 = -9.5, 3.32; latN0, latS0 = 43.79, 36.0
SX0 = (xE0 - xW0) / (lonE0 - lonW0); SY0 = (yS0 - yN0) / (latN0 - latS0)
ku, kv, u0, v0 = 12.2, 18.2, 2778.0, 1453.08
objs = ndi.find_objects(fine)
terrain = {}
for i in range(1, N + 1):
    sl = objs[i - 1]
    ys, xs = np.nonzero(fine[sl] == i)
    ys = ys[::6] + sl[0].start; xs = xs[::6] + sl[1].start
    xf = xs + cx0; yf = ys + cy0
    lonB = lonW0 + (xf - xW0) / SX0; latB = latN0 - (yf - yN0) / SY0
    u = np.clip(np.round(u0 + ku * lonB).astype(int), 0, t.shape[1] - 1)
    v = np.clip(np.round(v0 - kv * latB).astype(int), 0, t.shape[0] - 1)
    cols = t[v, u]
    votes = collections.Counter()
    for c in map(tuple, cols):
        d = np.abs(tcols - np.array(c)).sum(axis=1)
        j = int(d.argmin())
        if d[j] <= 12: votes[tnames[j]] += 1
    terrain[i] = votes.most_common(1)[0][0] if votes else 'hills'
for p, (n, rk, sd) in prov_city.items():
    if rk >= 2: terrain[p] = 'urban'
for k in list(terrain):
    if terrain[k] == 'jungle': terrain[k] = 'forest'
print('terrain', collections.Counter(terrain[i] for i in range(1, N + 1) if country[i] in ('ESP', 'SPM')))

# ---------------- infra
infra = {}
base = {'plains': 3, 'hills': 2, 'forest': 2, 'mountain': 1, 'desert': 1, 'marsh': 1, 'urban': 3}
for i in range(1, N + 1):
    v = base.get(terrain[i], 2)
    if i in prov_city:
        rk = prov_city[i][1]; v += 2 if rk >= 2 else (1 if rk == 1 else 0)
    if country[i] == 'SPM': v = max(1, v - 1)
    infra[i] = int(min(5, v))

# ---------------- coastal flag
sea = (fine == 0); coastal = set()
for a, b in ((fine[:, :-1], fine[:, 1:]), (fine[:-1, :], fine[1:, :])):
    m = (a == 0) & (b > 0); coastal.update(np.unique(b[m]).tolist())
    m = (b == 0) & (a > 0); coastal.update(np.unique(a[m]).tolist())

# ---------------- climate
def climate(lon, lat, cty):
    if cty == 'SPM': return 'mediterranean'
    if lat > 42.1 and lon < -1.4: return 'atlantic'
    if cty == 'POR' and lon < -7.0 and lat > 39.5: return 'atlantic'
    if lon > -1.6 and lat < 42.6: return 'mediterranean'
    if lat < 37.6 and lon > -5.0: return 'mediterranean'
    if lat < 37.9 and lon < -5.5: return 'mediterranean'
    return 'continental'
clim = {i: climate(rep_ll[i][0], rep_ll[i][1], country[i]) for i in range(1, N + 1)}

# ---------------- state naming + economy
NAMES = {'esp_8': 'Galicia', 'esp_9': 'Asturias-Cantabria', 'esp_10': 'Euskadi', 'esp_11': 'Navarra', 'esp_12': 'León-Zamora',
         'esp_13': 'Burgos-La Rioja', 'esp_14': 'Valladolid-Palencia', 'esp_15': 'Zaragoza', 'esp_16': 'Huesca-Teruel',
         'esp_17': 'Cataluña', 'esp_19': 'Salamanca', 'esp_20': 'Cuenca-Guadalajara', 'esp_22': 'Madrid-Toledo',
         'esp_24': 'Valencia', 'esp_25': 'Extremadura', 'esp_29': 'La Mancha', 'esp_30': 'Murcia-Albacete',
         'esp_33': 'Córdoba-Jaén', 'esp_34': 'Sevilla-Cádiz', 'esp_35': 'Málaga-Granada',
         'por_18': 'Minho-Trás-os-Montes', 'por_21': 'Beira Interior', 'por_23': 'Porto-Coimbra',
         'por_28': 'Ribatejo-Alentejo', 'por_32': 'Lisboa-Algarve'}
for sid, nm in NAMES.items():
    if sid in states: states[sid]['name'] = nm
FACT = {'Barcelona': (12, 3), 'Madrid': (8, 3), 'Bilbao': (7, 3), 'Valencia': (5, 1), 'Sevilla': (4, 1), 'Zaragoza': (3, 1),
        'Málaga': (2, 0), 'Gijón': (3, 1), 'Oviedo': (2, 2), 'Santander': (2, 1), 'Cartagena': (2, 1), 'Valladolid': (2, 0),
        'Murcia': (1, 0), 'Palma': (1, 0), 'A Coruña': (2, 1), 'Ferrol': (1, 1), 'Cádiz': (2, 0), 'Córdoba': (1, 0),
        'Granada': (1, 0), 'Toledo': (1, 1), 'Burgos': (1, 0), 'Pamplona': (1, 0), 'San Sebastián': (2, 1), 'Alicante': (1, 0),
        'Vigo': (1, 0), 'Salamanca': (1, 0), 'Tetuán': (1, 0), 'Melilla': (0, 0), 'Linares': (0, 1), 'Guernica': (0, 1)}
for sid, s in states.items():
    ctr = s['center']
    s['climate'] = clim[ctr]
    rk_sum = sum(prov_city[p][1] for p in s['provinces'] if p in prov_city)
    s['slots'] = int(min(12, 2 + rk_sum + (1 if s['cities'] else 0)))
    civ = mil = 0
    for p in s['provinces']:
        if p in prov_city:
            c, m = FACT.get(prov_city[p][0], (0, 0)); civ += c; mil += m
    s['civ'] = civ; s['mil'] = mil
    s['infra'] = int(round(np.mean([infra[p] for p in s['provinces']])))
    s['res'] = {}

# ---------------- resources
prov_res = collections.defaultdict(dict)
for (typ, la, lo, amt) in DEPOSITS:
    p = P2.prov_at(lo, la)
    prov_res[p][typ] = prov_res[p].get(typ, 0) + amt
    if p in state_of:
        s = states[state_of[p]]; s['res'][typ] = s['res'].get(typ, 0) + amt

# ---------------- rivers (raster + edges)
def catmull(pts, n=24):
    pts = [pts[0]] + pts + [pts[-1]]; out = []
    for i in range(1, len(pts) - 2):
        p0, p1, p2, p3 = [np.array(q, float) for q in pts[i - 1:i + 3]]
        for k in range(n):
            tt = k / n
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * tt + (2 * p0 - 5 * p1 + 4 * p2 - p3) * tt ** 2 + (-p0 + 3 * p1 - 3 * p2 + p3) * tt ** 3))
    out.append(np.array(pts[-2], float)); return out
SS = 2
rimg = Image.new('RGBA', (W * SS, H * SS), (0, 0, 0, 0)); rd = ImageDraw.Draw(rimg)
river_edges = set(); river_provs = collections.defaultdict(set)
for name, wp in RIVERS:
    xy = []
    for la, lo in wp:
        x, y = ll2px(lo, la); xy.append((x - cx0, y - cy0))
    # extend last segment seaward so the line reaches the coast (clipped to land later)
    a, b = np.array(xy[-2]), np.array(xy[-1]); xy.append(tuple(b + (b - a) * 0.6))
    dense = catmull(xy, 20)
    wdt = 6 if name in ('Ebro', 'Duero', 'Tajo', 'Guadiana', 'Guadalquivir') else 4
    rd.line([(p[0] * SS, p[1] * SS) for p in dense], fill=(58, 120, 200, 255), width=wdt * SS, joint='curve')
    # edges: walk 1-px steps
    prev = 0
    for p, q in zip(dense, dense[1:]):
        L = int(max(abs(q[0] - p[0]), abs(q[1] - p[1]))) + 1
        for k in range(L):
            x = int(round(p[0] + (q[0] - p[0]) * k / L)); y = int(round(p[1] + (q[1] - p[1]) * k / L))
            if 0 <= x < W and 0 <= y < H:
                c = int(fine[y, x])
                if c > 0:
                    river_provs[c].add(name)
                    if prev > 0 and c != prev and c in adjraw.get(prev, ()):
                        river_edges.add((min(c, prev), max(c, prev)))
                    prev = c
rimg = rimg.resize((W, H), Image.LANCZOS)
ra = np.array(rimg); ra[..., 3] = np.where(fine > 0, ra[..., 3], 0); rimg = Image.fromarray(ra)
rimg.save(f'{OUT}/assets/maps/rivers.png', optimize=True)
river_nb = collections.defaultdict(list)
for a, b in river_edges: river_nb[a].append(b); river_nb[b].append(a)
print('river edges', len(river_edges))

# ---------------- province names
names = {}; counter = collections.Counter()
for i in range(1, N + 1):
    if i in prov_city: names[i] = prov_city[i][0]
    elif i in state_of:
        sn = states[state_of[i]]['name']; counter[sn] += 1; names[i] = f'{sn} {counter[sn]}'
    else: names[i] = f'Dış Bölge {i}'

# ---------------- provinces.json
provs = []
for i in range(1, N + 1):
    c = country[i]
    provs.append(dict(id=i, name=names[i], state=state_of.get(i, ''), country=c, blocked=(c in ('OUT', 'POR')),
                      label=list(label_pt[i]), area=int(area[i]), terrain=terrain[i], infra=infra[i],
                      neighbors=sorted(adjraw.get(i, [])), rivers=sorted(river_nb.get(i, [])),
                      city=(dict(name=prov_city[i][0], rank=prov_city[i][1]) if i in prov_city else None),
                      coastal=(i in coastal), climate=clim[i], res=prov_res.get(i, {})))
json.dump(dict(map_w=W, map_h=H, provinces=provs), open(f'{OUT}/data/provinces.json', 'w'), ensure_ascii=False)
sj = []
for sid, s in states.items():
    sj.append(dict(id=sid, name=s['name'], country=s['country'], provinces=s['provinces'], center=s['center'],
                   slots=s['slots'], civ=s['civ'], mil=s['mil'], infra=s['infra'], climate=s['climate'], res=s['res'], cities=s['cities']))
json.dump(sj, open(f'{OUT}/data/states.json', 'w'), ensure_ascii=False)

# ---------------- province id texture
idimg = np.zeros((H, W, 3), np.uint8); idimg[..., 0] = fine & 255; idimg[..., 1] = (fine >> 8) & 255
Image.fromarray(idimg).save(f'{OUT}/assets/maps/province_id.png', optimize=True)

# ---------------- start control: nearest anchor
anchors = [(n, ll2px(lo, la), sd) for (n, la, lo, rk, sd) in CITIES if sd in ('R', 'N') and n not in P2.SPM_CITIES]
def side_for(i):
    c = country[i]
    if c == 'SPM': return 'NAC'
    if c == 'POR': return 'POR'
    if c == 'OUT': return 'OUT'
    ix, iy = label_pt[i][0] + cx0, label_pt[i][1] + cy0
    isl_p = i not in mainland
    best = None
    for (n, (ax, ay), sd) in anchors:
        a_isl = city_prov[n] not in mainland
        if a_isl != isl_p: continue
        d = (ax - ix) ** 2 + (ay - iy) ** 2
        if best is None or d < best[0]: best = (d, sd)
    return 'REP' if best[1] == 'R' else 'NAC'
ctrl = {i: side_for(i) for i in range(1, N + 1)}
ctrl[city_prov['Oviedo']] = 'REP'
ctrl[city_prov['Toledo']] = 'REP'
cnt = collections.Counter(ctrl.values()); print('start control', cnt)
json.dump({str(k): v for k, v in ctrl.items()}, open(f'{OUT}/data/start_control.json', 'w'))
pickle.dump(dict(ctrl=ctrl, terrain=terrain, names=names, infra=infra), open(f'{WORK}/stage3.pkl', 'wb'))

# ---------------- verification renders
TC = {'plains': (235, 235, 150), 'hills': (214, 170, 110), 'mountain': (130, 130, 140), 'forest': (110, 170, 100),
      'desert': (230, 190, 120), 'urban': (120, 120, 120), 'marsh': (100, 140, 120)}
pal = np.zeros((N + 1, 3), np.uint8); pal[0] = (203, 229, 253)
for i in range(1, N + 1): pal[i] = TC.get(terrain[i], (200, 200, 200)) if country[i] in ('ESP', 'SPM', 'POR') else (170, 170, 170)
im = Image.fromarray(pal[fine]); im.paste(rimg, (0, 0), rimg)
im.resize((W // 3, H // 3), Image.LANCZOS).save(f'{WORK}/check_terrain_rivers.png')
CC = {'REP': (210, 80, 80), 'NAC': (70, 100, 190), 'POR': (120, 170, 120), 'OUT': (170, 170, 170)}
pal2 = np.zeros((N + 1, 3), np.uint8); pal2[0] = (203, 229, 253)
for i in range(1, N + 1): pal2[i] = CC[ctrl[i]]
Image.fromarray(pal2[fine]).resize((W // 3, H // 3), Image.NEAREST).save(f'{WORK}/check_control.png')
