#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Nehirleri il sinirlari uzerinden yeniden uretir (rivers.png + provinces.json "rivers").
Gercek nehir rotasi (rivers.py / wf_rivers.py) referans alinir; cizgi yalnizca iki ilin
ORTAK SINIRINDA ilerler, boylece sehirlerin icinden gecmez ve kesintisizdir.
Calistirma: proje kokunde  python3 tools/rivers_on_borders.py"""
import json, sys, collections
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'tools'))
import rivers as IB
import wf_rivers as WF
import wf_cities as WFC

SS = 2
BIG_IB = ('Ebro', 'Duero', 'Tajo', 'Guadiana', 'Guadalquivir')

def catmull(pts, n=30):
    pts = [pts[0]] + pts + [pts[-1]]; out = []
    for i in range(1, len(pts) - 2):
        p0, p1, p2, p3 = [np.array(q, float) for q in pts[i - 1:i + 3]]
        for k in range(n):
            t = k / n
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t ** 2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    out.append(np.array(pts[-2], float)); return np.array(out)

def west_projection(provs):
    """(enlem, boylam) -> piksel: sehir adlari uzerinden ikinci derece en kucuk kareler."""
    lab = {p['city']['name']: p['label'] for p in provs if p.get('city')}
    A, B = [], []
    for c in WFC.CITIES:
        if c[0] in lab:
            u, v = c[2] - 5.0, c[1] - 47.0
            A.append([1, u, v, u * u, u * v, v * v]); B.append(lab[c[0]])
    A, B = np.array(A), np.array(B, float)
    keep = np.ones(len(A), bool)
    for _ in range(3):   # aykiri sehirleri ele
        coef = np.linalg.lstsq(A[keep], B[keep], rcond=None)[0]
        res = np.linalg.norm(A @ coef - B, axis=1)
        keep = res < max(25.0, 2.5 * np.median(res))
    print('  projeksiyon: %d sehir, medyan sapma %.1f px' % (keep.sum(), np.median(res)))
    def f(la, lo):
        u, v = lo - 5.0, la - 47.0
        return tuple(np.array([1, u, v, u * u, u * v, v * v]) @ coef)
    return f

def iberia_projection(provs):
    def f(la, lo):
        return (242.12 * lo - 6.51 * la + 2777.4 - 150, -2.68 * lo - 288.82 * la + 15195.0 - 2380)
    return f

def rdp(pts, eps):
    keep = np.zeros(len(pts), bool); keep[0] = keep[-1] = True
    st = [(0, len(pts) - 1)]
    while st:
        i, j = st.pop()
        if j <= i + 1:
            continue
        a, b = pts[i], pts[j]; d = b - a; q = pts[i + 1:j] - a
        L = np.hypot(*d)
        dist = np.abs(q[:, 0] * d[1] - q[:, 1] * d[0]) / L if L > 1e-9 else np.hypot(q[:, 0], q[:, 1])
        k = int(np.argmax(dist))
        if dist[k] > eps:
            keep[i + 1 + k] = True; st += [(i, i + 1 + k), (i + 1 + k, j)]
    return pts[keep]

def chaikin(p, n=2):
    for _ in range(n):
        q = 0.75 * p[:-1] + 0.25 * p[1:]; r = 0.25 * p[:-1] + 0.75 * p[1:]
        m = np.empty((2 * len(q), 2)); m[0::2] = q; m[1::2] = r
        p = np.vstack([p[:1], m, p[-1:]])
    return p

def build(scn, proj_factory, rivers):
    print(scn)
    ddir = ROOT / 'data' / scn; mdir = ROOT / 'assets/maps' / scn
    data = json.load(open(ddir / 'provinces.json', encoding='utf-8'))
    provs = data['provinces']
    proj_fn = proj_factory(provs)
    im = np.array(Image.open(mdir / 'province_id.png').convert('RGB')).astype(np.int32)
    lab = im[..., 0] + 256 * im[..., 1]
    H, W = lab.shape
    nb = {p['id']: set(p['neighbors']) for p in provs}
    # --- sinir kafesi: kenar = iki farkli il arasindaki piksel catlagi
    U, V, PA, PB = [], [], [], []
    vid = lambda x, y: y * (W + 1) + x
    ys, xs = np.nonzero((lab[:, 1:] != lab[:, :-1]) & (lab[:, 1:] > 0) & (lab[:, :-1] > 0))
    U.append(vid(xs + 1, ys)); V.append(vid(xs + 1, ys + 1)); PA.append(lab[ys, xs]); PB.append(lab[ys, xs + 1])
    ys, xs = np.nonzero((lab[1:, :] != lab[:-1, :]) & (lab[1:, :] > 0) & (lab[:-1, :] > 0))
    U.append(vid(xs, ys + 1)); V.append(vid(xs + 1, ys + 1)); PA.append(lab[ys, xs]); PB.append(lab[ys + 1, xs])
    U, V, PA, PB = map(np.concatenate, (U, V, PA, PB))
    nodes, inv = np.unique(np.concatenate([U, V]), return_inverse=True)
    iu, iv = inv[:len(U)], inv[len(U):]
    XY = np.stack([nodes % (W + 1), nodes // (W + 1)], 1).astype(float)
    tree = cKDTree(XY)
    pair_of = {}
    for a, b, x, y in zip(iu.tolist(), iv.tolist(), PA.tolist(), PB.tolist()):
        pair_of[(a, b)] = pair_of[(b, a)] = (min(x, y), max(x, y))
    n = len(nodes)
    rimg = Image.new('RGBA', (W * SS, H * SS), (0, 0, 0, 0)); rd = ImageDraw.Draw(rimg)
    edges = set()
    for name, big, wp in rivers:
        course = catmull([proj_fn(la, lo) for la, lo in wp])
        mask = np.ones((H, W), bool)
        for p, q in zip(course, course[1:]):
            L = int(np.abs(q - p).max()) + 1
            for k in range(L + 1):
                x, y = (p + (q - p) * k / L).round().astype(int)
                if 0 <= x < W and 0 <= y < H:
                    mask[y, x] = False
        if mask.all():
            continue
        dist = ndi.distance_transform_edt(mask)
        px = np.minimum(XY[:, 0].astype(int), W - 1); py = np.minimum(XY[:, 1].astype(int), H - 1)
        dn = dist[py, px]
        wgt = 1.0 + (0.5 * (dn[iu] + dn[iv]) / 18.0) ** 2
        G = coo_matrix((np.concatenate([wgt, wgt]), (np.concatenate([iu, iv]), np.concatenate([iv, iu]))), shape=(n, n)).tocsr()
        # capalar: rota boyunca ~120 px arayla, sinira en yakin kose
        anchors = []
        acc = 1e9
        for i, p in enumerate(course):
            if i:
                acc += float(np.hypot(*(p - course[i - 1])))
            if (acc >= 120 or i == len(course) - 1) and -40 <= p[0] < W + 40 and -40 <= p[1] < H + 40:
                d, j = tree.query(p)
                if d <= 110 and (not anchors or anchors[-1] != j):
                    anchors.append(int(j)); acc = 0
        path = []
        chunks = []
        for s, t in zip(anchors, anchors[1:]):
            _, pred = dijkstra(G, indices=s, return_predecessors=True)
            if pred[t] < 0:   # ayri kara parcasi: cizgi burada bolunur
                if len(path) > 1:
                    chunks.append(path)
                path = []
                continue
            seg = [t]
            while seg[-1] != s:
                seg.append(int(pred[seg[-1]]))
            seg.reverse()
            path += seg if not path else seg[1:]
        if len(path) > 1:
            chunks.append(path)
        for path in chunks:
            clean, pos = [], {}
            for v in path:   # geri donus / ilmekleri at
                if v in pos:
                    for w in clean[pos[v] + 1:]:
                        del pos[w]
                    del clean[pos[v] + 1:]
                else:
                    pos[v] = len(clean); clean.append(v)
            if len(clean) < 2:
                continue
            cnt = collections.Counter(pair_of[(a, b)] for a, b in zip(clean, clean[1:]))
            edges |= {e for e, c in cnt.items() if c >= 8 and e[1] in nb.get(e[0], ())}
            line = chaikin(rdp(XY[clean], 2.0))
            rd.line([(float(x) * SS, float(y) * SS) for x, y in line], fill=(58, 120, 200, 255), width=(6 if big else 4) * SS, joint='curve')
    rimg = rimg.resize((W, H), Image.LANCZOS)
    ra = np.array(rimg); ra[..., 3] = np.where(lab > 0, ra[..., 3], 0)
    Image.fromarray(ra).save(mdir / 'rivers.png', optimize=True)
    river_nb = collections.defaultdict(set)
    for a, b in edges:
        river_nb[a].add(b); river_nb[b].add(a)
    old = sum(len(p['rivers']) for p in provs) // 2
    for p in provs:
        p['rivers'] = sorted(river_nb.get(p['id'], []))
    json.dump(data, open(ddir / 'provinces.json', 'w', encoding='utf-8'), ensure_ascii=False)
    mind = [float(np.hypot(*(np.argwhere(ra[..., 3] > 128)[:, ::-1] - np.array(p['label'])).T).min()) for p in provs if p.get('city')]
    print('  nehir kenari %d -> %d | sehir merkezine en yakin nehir: min %.0f px, medyan %.0f px' % (old, len(edges), min(mind), float(np.median(mind))))

if __name__ == '__main__':
    build('iberia', iberia_projection, [(n, n in BIG_IB, wp) for n, wp in IB.RIVERS])
    build('west', west_projection, WF.RIVERS)
