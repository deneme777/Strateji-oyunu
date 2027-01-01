# -*- coding: utf-8 -*-
"""Bati Cephesi harita hatti - kisim A: il secimi, birlestirme, yeniden etiketleme."""
import sys, os, json, math, pickle, collections
sys.path.insert(0, os.path.dirname(__file__))
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
import wf_common as C
from wf_common import ll2px, px2ll, SRC, WORK
from wf_cities import CITIES

fine = np.load(f'{WORK}/wf_fine_full.npy'); cof = np.load(f'{WORK}/coarse_in_fine.npy')
st = pickle.load(open(f'{WORK}/wf_stage_a.pkl', 'rb'))
label_pt0, area0, country0 = st['label_pt'], st['area'], st['country']
H0, W0 = fine.shape; N0 = int(fine.max())

# ---- hangi iller haritaya girer
def keep(i):
    x, y = label_pt0[i]; c = country0[i]
    if y < 1380 or y > 4760: return False
    if c in ('GB', 'DK'): return False
    if x > 3150 and y > 4400: return False          # Korsika / Sardinya
    if y > 5000: return False                        # Balear
    return True
sel = [i for i in range(1, N0 + 1) if i in label_pt0 and keep(i)]
print('secilen', len(sel))
# komsuluk (ham)
pairs = {}
for a, b in ((fine[:, :-1], fine[:, 1:]), (fine[:-1, :], fine[1:, :])):
    m = (a != b) & (a > 0) & (b > 0)
    aa = np.minimum(a[m], b[m]); bb = np.maximum(a[m], b[m])
    key = aa.astype(np.int64) * 100000 + bb
    u, c = np.unique(key, return_counts=True)
    for k, cnt in zip(u, c): pairs[int(k)] = pairs.get(int(k), 0) + int(cnt)
selset = set(sel)
adj = collections.defaultdict(dict)
for k, cnt in pairs.items():
    a, b = divmod(k, 100000)
    if a in selset and b in selset and cnt >= 4:
        adj[a][b] = cnt; adj[b][a] = cnt
# anakara bileseni (adalari at): Paris'e bagli olmayanlar
paris = None
x, y = ll2px(2.35, 48.86); paris = int(fine[int(y), int(x)])
seen = {paris}; q = collections.deque([paris])
while q:
    a = q.popleft()
    for b in adj[a]:
        if b not in seen: seen.add(b); q.append(b)
isl = [i for i in sel if i not in seen]
print('ada / kopuk iller', len(isl), [(i, country0[i], area0[i]) for i in isl][:30])
# Zeeland adalari vs Frizya adalari: ulke NL ve alan buyukse tut (ama kopuk -> en yakin ile baglanabilir degil) -> at
sel = [i for i in sel if i in seen]
selset = set(sel)
print('anakara', len(sel), collections.Counter(country0[i] for i in sel))

# ---- yabanci (OUT) bolgeleri: ulke + kaba bolge ile birlestir
group = {}                      # il -> yeni grup anahtari
for i in sel: group[i] = ('p', i)
for i in sel:
    if country0[i] in ('CH', 'IT', 'ES'):
        group[i] = ('o', country0[i], int(cof[label_pt0[i][1], label_pt0[i][0]]))
# ---- arka bolge birlestirme (2:1)
def ll_of(i):
    lo, la = px2ll(*label_pt0[i]); return float(lo), float(la)
def front_zone(i):
    c = country0[i]; lo, la = ll_of(i)
    if c in ('BE', 'NL', 'LU'): return True
    if c == 'DE': return lo < 8.6 or la > 53.0
    if c == 'FR':
        if la >= 48.2 and lo >= 1.2: return True
        if la >= 47.0 and lo >= 4.0: return True
        if la >= 49.0: return True
        return False
    return False
cap_area = 1.9 * np.median([area0[i] for i in sel if front_zone(i)])
print('cap_area', cap_area)
rear = [i for i in sel if country0[i] in ('FR', 'DE') and not front_zone(i)]
print('arka iller', len(rear), 'on iller', len([i for i in sel if front_zone(i) and country0[i] in ("FR","DE","BE","NL","LU")]))
rearset = set(rear)
cand = []
for a in rear:
    for b, cnt in adj[a].items():
        if b in rearset and a < b and country0[a] == country0[b]:
            ca = int(cof[label_pt0[a][1], label_pt0[a][0]]); cb = int(cof[label_pt0[b][1], label_pt0[b][0]])
            if ca != cb: continue
            tot = area0[a] + area0[b]
            if tot > cap_area * 2.1: continue
            cand.append((cnt / math.sqrt(tot), a, b))
cand.sort(reverse=True)
used = set()
for sc, a, b in cand:
    if a in used or b in used: continue
    used.add(a); used.add(b)
    group[b] = group[a]; group[b] = ('m', a)    # b, a ile birles
    group[a] = ('m', a)
# ikinci tur: yalniz kalan kucukleri komsuyla birlestir
for a in rear:
    if a in used: continue
    if area0[a] > 0.8 * cap_area: continue
    best = None
    for b, cnt in adj[a].items():
        if b in rearset and country0[b] == country0[a] and group[b][0] == 'm' and group[b] == ('m', b):
            pass
used_pairs = len(used) // 2
print('birlestirilen cift', used_pairs)

# ---- yeni etiketleme
keys = {}
newid = np.zeros(N0 + 1, np.int32); nid = 0
order = sorted(sel, key=lambda i: (label_pt0[i][1] // 150, label_pt0[i][0]))
for i in order:
    g = group[i]
    if g not in keys: nid += 1; keys[g] = nid
    newid[i] = keys[g]
N = nid
lab = newid[fine]
print('yeni il sayisi', N)
# yeni ulke / meta
ctry = {}
members = collections.defaultdict(list)
for i in sel: members[newid[i]].append(i)
for n, ms in members.items():
    cs = collections.Counter(country0[i] for i in ms)
    ctry[n] = cs.most_common(1)[0][0]
print(collections.Counter(ctry.values()))
np.save(f'{WORK}/wf_lab.npy', lab)
pickle.dump(dict(N=N, ctry=ctry, members={int(k): v for k, v in members.items()}, newid=newid), open(f'{WORK}/wf_stage_b.pkl', 'wb'))
