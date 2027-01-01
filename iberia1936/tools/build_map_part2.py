"""Part 2: provinces.json / states.json / start scenario / images."""
import numpy as np, json, math, os, collections
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
from build_map_part1 import *
from cities import CITIES, OUTSIDE
from rivers import RIVERS, DEPOSITS

OUT = '/home/claude/game'
st = np.load(f'{WORK}/stage1.npz'); fine = st['fine']; coarse = st['coarse']
adjraw = {int(k): set(v) for k, v in json.load(open(f'{WORK}/adj.json')).items()}
N = int(fine.max())
print('provinces', N)

# ---------- basic per-province geometry
ids = np.arange(N + 1)
area = np.bincount(fine.ravel(), minlength=N + 1)
objs = ndi.find_objects(fine)
label_pt = {}; rep_ll = {}
for i in range(1, N + 1):
    sl = objs[i - 1]
    if sl is None: continue
    m = (fine[sl] == i)
    dt = ndi.distance_transform_edt(np.pad(m, 1))[1:-1, 1:-1]
    yy, xx = np.unravel_index(np.argmax(dt), dt.shape)
    label_pt[i] = (int(xx + sl[1].start), int(yy + sl[0].start))
    rep_ll[i] = px2ll(label_pt[i][0] + cx0, label_pt[i][1] + cy0)

# coarse majority per fine province
coarse_of = {}
for i in range(1, N + 1):
    sl = objs[i - 1]
    c = coarse[sl][fine[sl] == i]; c = c[c > 0]
    coarse_of[i] = int(np.bincount(c).argmax()) if len(c) else 0
    if coarse_of[i] == 38: coarse_of[i] = 34   # Campo de Gibraltar sliver -> Cadiz region

# ---------- city -> province (nearest land pixel)
dist_idx = ndi.distance_transform_edt(fine == 0, return_distances=False, return_indices=True)
def prov_at(lon, lat):
    x, y = ll2px(lon, lat); x = int(round(x - cx0)); y = int(round(y - cy0))
    x = min(max(x, 0), W - 1); y = min(max(y, 0), H - 1)
    p = fine[y, x]
    if p == 0:
        yy, xx = dist_idx[0][y, x], dist_idx[1][y, x]; p = fine[yy, xx]
    return int(p)

city_prov = {}
for (n, la, lo, rk, sd) in CITIES: city_prov[n] = prov_at(lo, la)
SPM_CITIES = {'Tetuán', 'Ceuta', 'Melilla', 'Larache'}

# ---------- mainland reachability (graph from Madrid)
mad = city_prov['Madrid']
seen = {mad}; q = collections.deque([mad])
while q:
    a = q.popleft()
    for b in adjraw.get(a, ()):
        if b not in seen: seen.add(b); q.append(b)
mainland = seen

# ---------- country per province
region_cities = collections.defaultdict(list)
for (n, la, lo, rk, sd) in CITIES:
    if n in SPM_CITIES: continue
    p = city_prov[n]; region_cities[coarse_of[p]].append(sd)
region_country = {}
for c in set(coarse_of.values()):
    sds = region_cities.get(c, [])
    if 'P' in sds: region_country[c] = 'POR'
    elif any(s in ('R', 'N') for s in sds): region_country[c] = 'ESP'
    else: region_country[c] = None
def border_lat(lon):
    pts = [(-1.78, 43.37), (-0.70, 43.0), (0.0, 42.80), (0.7, 42.70), (1.4, 42.50), (2.0, 42.45), (3.17, 42.43), (4.0, 42.43)]
    if lon <= pts[0][0]: return 44.3
    for (l1, a1), (l2, a2) in zip(pts, pts[1:]):
        if l1 <= lon <= l2: return a1 + (a2 - a1) * (lon - l1) / (l2 - l1)
    return pts[-1][1]
country = {}
for i in range(1, N + 1):
    lon, lat = rep_ll[i]
    rc = region_country.get(coarse_of[i])
    if i in mainland:
        if rc == 'POR': country[i] = 'POR'
        elif lat <= border_lat(lon) and rc == 'ESP': country[i] = 'ESP'
        elif lat <= border_lat(lon) and rc is None and lat > 36.0: country[i] = 'ESP'   # city-less Spanish regions
        else: country[i] = 'OUT'
    else:
        if 38.4 < lat < 40.3 and 1.0 < lon < 4.7: country[i] = 'ESP'
        elif lat < 36.4 and -6.5 < lon < -1.85 and lat > 34.75: country[i] = 'SPM'
        else: country[i] = 'OUT'
# fix: mainland provinces whose region has no city but are clearly Spain were handled; check counts
print(collections.Counter(country.values()))

# ---------- states
state_of = {}; states = {}
def add_state(sid, name, country_, provs):
    states[sid] = dict(id=sid, name=name, country=country_, provinces=sorted(provs))
    for p in provs: state_of[p] = sid
by_coarse = collections.defaultdict(list)
for i in range(1, N + 1):
    if country[i] in ('ESP', 'POR') and i in mainland: by_coarse[(country[i], coarse_of[i])].append(i)
for (cty, c), provs in sorted(by_coarse.items()):
    add_state(f'{cty.lower()}_{c}', f'{cty}-{c}', cty, provs)
# islands (connected comps among ESP islands)
isl = [i for i in range(1, N + 1) if country[i] == 'ESP' and i not in mainland]
seen2 = set(); k = 0
for s in isl:
    if s in seen2: continue
    comp = []; q = collections.deque([s]); seen2.add(s)
    while q:
        a = q.popleft(); comp.append(a)
        for b in adjraw.get(a, ()):
            if b in isl and b not in seen2: seen2.add(b); q.append(b)
    lons = [rep_ll[a][0] for a in comp]; lats = [rep_ll[a][1] for a in comp]
    lo = float(np.mean(lons)); la = float(np.mean(lats))
    if lo > 3.6: nm = 'Menorca'
    elif 2.0 < lo <= 3.6 and la > 39.0: nm = 'Mallorca'
    elif lo < 2.0: nm = 'Ibiza'
    else: nm = f'Baleares{k}'
    if f'isl_{nm.lower()}' in states: nm = 'Formentera' if nm == 'Ibiza' else nm + ' II'
    k += 1
    add_state(f'isl_{nm.lower()}', nm, 'ESP', comp)
# Spanish Morocco: split by longitude
spm = [i for i in range(1, N + 1) if country[i] == 'SPM']
for i in spm:
    lon = rep_ll[i][0]
    key, nm = ('spm_w', 'Ceuta-Tetuán') if lon < -4.7 else (('spm_c', 'Rif Orta') if lon < -3.4 else ('spm_e', 'Melilla'))
    states.setdefault(key, dict(id=key, name=nm, country='SPM', provinces=[]))
    states[key]['provinces'].append(i); state_of[i] = key

# attach cities to provinces; pick state centre
prov_city = {}
for (n, la, lo, rk, sd) in CITIES:
    p = city_prov[n]
    if p not in prov_city or prov_city[p][1] < rk: prov_city[p] = (n, rk, sd)
state_cities = collections.defaultdict(list)
for p, (n, rk, sd) in prov_city.items():
    if p in state_of: state_cities[state_of[p]].append((rk, n, p))
for sid, s in states.items():
    cs = sorted(state_cities.get(sid, []), key=lambda t: (-t[0], t[1]))
    s['cities'] = [c[1] for c in cs]
    if cs: s['center'] = cs[0][2]
    else:
        cxm = np.mean([label_pt[p][0] for p in s['provinces']]); cym = np.mean([label_pt[p][1] for p in s['provinces']])
        s['center'] = min(s['provinces'], key=lambda p: (label_pt[p][0] - cxm) ** 2 + (label_pt[p][1] - cym) ** 2)
json.dump({k: dict(name=v['name'], country=v['country'], cities=v['cities'], n=len(v['provinces'])) for k, v in states.items()},
          open(f'{WORK}/states_draft.json', 'w'), ensure_ascii=False, indent=1)
for k, v in states.items(): print(k, v['name'], v['country'], len(v['provinces']), v['cities'][:6])
np.savez_compressed(f'{WORK}/stage2.npz')
import pickle
pickle.dump(dict(label_pt=label_pt, rep_ll=rep_ll, coarse_of=coarse_of, country=country, state_of=state_of, states=states,
                 city_prov=city_prov, prov_city=prov_city, mainland=mainland, adjraw=adjraw, area=area), open(f'{WORK}/stage2.pkl', 'wb'))
