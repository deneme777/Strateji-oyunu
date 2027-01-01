#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""data/borders.json uretici.
province_id.png piksel haritasindan, birbiriyle komsu olan her il cifti icin
ortak sinirin orta cizgisini (poliline) cikarir. Cephe hattinin gercek siniri
takip etmesi icin kullanilir (HOI4 tarzi).

Cikti: data/borders.json
  {"pairs": {"a|b": [[[x,y],...], ...], ...}}   a < b, koordinatlar harita piksel uzayinda
Sadece REP/NAC tarafindan kontrol edilebilen (savas konusu olan) il ciftleri dahil edilir.
"""
import json
import math
import sys
from collections import defaultdict
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
EPS = 1.5          # RDP basitlestirme toleransi (harita px)
MIN_CHAIN = 3      # daha kisa zincirler atlanir


def rdp(points, eps):
    """Iteratif Ramer-Douglas-Peucker."""
    n = len(points)
    if n < 3:
        return points
    keep = [False] * n
    keep[0] = keep[-1] = True
    stack = [(0, n - 1)]
    while stack:
        i, j = stack.pop()
        if j <= i + 1:
            continue
        ax, ay = points[i]
        bx, by = points[j]
        dx, dy = bx - ax, by - ay
        l2 = dx * dx + dy * dy
        best, bi = -1.0, i
        for k in range(i + 1, j):
            px, py = points[k]
            if l2 == 0.0:
                d2 = (px - ax) ** 2 + (py - ay) ** 2
            else:
                t = ((px - ax) * dx + (py - ay) * dy) / l2
                t = max(0.0, min(1.0, t))
                qx, qy = ax + t * dx, ay + t * dy
                d2 = (px - qx) ** 2 + (py - qy) ** 2
            if d2 > best:
                best, bi = d2, k
        if best > eps * eps:
            keep[bi] = True
            stack.append((i, bi))
            stack.append((bi, j))
    return [p for p, k in zip(points, keep) if k]


def build_chains(point_set):
    """Kume icindeki noktalari 8-komsulukla zincir/poliline'lara baglar (2x uzayda)."""
    nbrs = {}
    for (x, y) in point_set:
        lst = []
        for dx in (-2, 0, 2):
            for dy in (-2, 0, 2):
                if dx == 0 and dy == 0:
                    continue
                q = (x + dx, y + dy)
                if q in point_set:
                    lst.append(q)
        nbrs[(x, y)] = lst
    used = set()
    out = []
    for start in point_set:
        if start in used:
            continue
        chain = [start]
        used.add(start)
        # ileri yon
        cur = start
        while True:
            cand = [q for q in nbrs[cur] if q not in used]
            if not cand:
                break
            if len(chain) >= 2:
                d = (cur[0] - chain[-2][0], cur[1] - chain[-2][1])
                cand.sort(key=lambda q: -((q[0] - cur[0]) * d[0] + (q[1] - cur[1]) * d[1]))
            cur = cand[0]
            chain.append(cur)
            used.add(cur)
        # geri yon
        if len(nbrs[start]) > 1:
            cur = start
            while True:
                cand = [q for q in nbrs[cur] if q not in used]
                if not cand:
                    break
                if len(chain) >= 2:
                    d = (cur[0] - chain[1][0], cur[1] - chain[1][1])
                    cand.sort(key=lambda q: -((q[0] - cur[0]) * d[0] + (q[1] - cur[1]) * d[1]))
                cur = cand[0]
                chain.insert(0, cur)
                used.add(cur)
        out.append(chain)
    return out


def main():
    scn = sys.argv[1] if len(sys.argv) > 1 else "iberia"
    neutral_ok = len(sys.argv) > 2 and sys.argv[2] == "neutral"
    root = Path(sys.argv[3]) if len(sys.argv) > 3 else ROOT
    img = Image.open(root / "assets" / "maps" / scn / "province_id.png").convert("RGB")
    arr = np.asarray(img, dtype=np.int32)
    h, w = arr.shape[0], arr.shape[1]
    ids = arr[:, :, 0] + arr[:, :, 1] * 256

    sc = json.loads((root / "data" / scn / "start_control.json").read_text())
    playable = np.zeros(int(ids.max()) + 1, dtype=bool)
    for k, s in sc.items():
        if s in ("REP", "NAC") or (neutral_ok and s == "POR"):
            playable[int(k)] = True

    pairs = defaultdict(set)  # (lo, hi) -> set of doubled-int points

    # dikey komsular: (x,y) ile (x+1,y) -> paylasilan kenar x=x+1 dikey segmenti
    A = ids[:, :-1]
    B = ids[:, 1:]
    m = (A != B) & playable[A] & playable[B]
    ys, xs = np.nonzero(m)
    lo = np.minimum(A[m], B[m])
    hi = np.maximum(A[m], B[m])
    for x, y, l, hh in zip(xs, ys, lo, hi):
        pairs[(int(l), int(hh))].add((2 * (int(x) + 1), 2 * int(y) + 1))

    # yatay komsular: (x,y) ile (x,y+1) -> paylasilan kenar y=y+1 segmenti
    A2 = ids[:-1, :]
    B2 = ids[1:, :]
    m2 = (A2 != B2) & playable[A2] & playable[B2]
    ys2, xs2 = np.nonzero(m2)
    lo2 = np.minimum(A2[m2], B2[m2])
    hi2 = np.maximum(A2[m2], B2[m2])
    for x, y, l, hh in zip(xs2, ys2, lo2, hi2):
        pairs[(int(l), int(hh))].add((2 * int(x) + 1, 2 * (int(y) + 1)))

    out = {}
    total_pts = 0
    for (a, b), pset in pairs.items():
        if len(pset) < MIN_CHAIN:
            continue
        polys = []
        for chain in build_chains(pset):
            if len(chain) < MIN_CHAIN:
                continue
            simp = rdp(chain, EPS * 2.0)
            if len(simp) < 2:
                continue
            poly = [[round(p[0] / 2.0, 1), round(p[1] / 2.0, 1)] for p in simp]
            polys.append(poly)
            total_pts += len(poly)
        if polys:
            out["%d|%d" % (a, b)] = polys

    doc = {"map_w": w, "map_h": h, "pairs": out}
    dst = root / "data" / scn / "borders.json"
    dst.write_text(json.dumps(doc, separators=(",", ":")))
    print("pairs:", len(out), "total_points:", total_pts,
          "size_kb:", round(dst.stat().st_size / 1024.0, 1))


if __name__ == "__main__":
    sys.exit(main())
