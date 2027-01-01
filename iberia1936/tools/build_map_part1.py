"""Part 1: fine-province labelling, adjacency, projection helpers -> /home/claude/work/stage1.npz"""
import numpy as np, math, json, os, sys
from PIL import Image
from scipy import ndimage as ndi

SRC = '/home/claude/src'
WORK = '/home/claude/work'; os.makedirs(WORK, exist_ok=True)

# ---- MapChart projection: affine fit (lon,lat)->(x,y) from landmarks (Cabo da Roca, Tarifa, Estaca de Bares, Mallorca, Touriñán)
_AX, _BX, _CX = 242.12, -6.51, 2777.4
_AY, _BY, _CY = -2.68, -288.82, 15195.0
_M = np.array([[_AX, _BX], [_AY, _BY]]); _Minv = np.linalg.inv(_M)
def ll2px(lon, lat): return _AX*lon + _BX*lat + _CX, _AY*lon + _BY*lat + _CY
def px2ll(x, y):
    v = _Minv @ np.array([x - _CX, y - _CY]); return float(v[0]), float(v[1])
def px2ll_arr(x, y):
    dx = np.asarray(x) - _CX; dy = np.asarray(y) - _CY
    return _Minv[0,0]*dx + _Minv[0,1]*dy, _Minv[1,0]*dx + _Minv[1,1]*dy

CROP = (150, 2380, 3642, 5250)   # x0,y0,x1,y1  in MapChart pixels
cx0, cy0, cx1, cy1 = CROP
W, H = cx1 - cx0, cy1 - cy0

def load_crop(name):
    im = np.array(Image.open(f'{SRC}/{name}').convert('RGB')).astype(np.int16)
    return im[cy0:cy1, cx0:cx1]

def label_map(im, min_area=120):
    land = (np.abs(im - 240).max(axis=2) <= 6)
    lab, n = ndi.label(land)
    areas = ndi.sum(land, lab, range(1, n + 1))
    keep = np.zeros(n + 1, bool); keep[1:] = areas >= min_area
    lab = np.where(keep[lab], lab, 0)
    sea = (np.abs(im - np.array([203, 229, 253])).max(axis=2) <= 8)
    sea = ndi.binary_closing(sea, iterations=1)
    # fill every non-labelled pixel with the nearest label, then put sea back to 0
    idx = ndi.distance_transform_edt(lab == 0, return_distances=False, return_indices=True)
    full = lab[idx[0], idx[1]]
    # sea pixels: sea colour and farther than 2px from any land label
    d_to_land = ndi.distance_transform_edt(lab == 0)
    full = np.where(sea & (d_to_land > 1.5), 0, full)
    # re-compact ids
    ids = np.unique(full); ids = ids[ids > 0]
    remap = np.zeros(full.max() + 1, np.int32); remap[ids] = np.arange(1, len(ids) + 1)
    return remap[full].astype(np.int32), len(ids)

if __name__ == '__main__':
    im2 = load_crop('MapChart_Map_CU3O8fni.png')
    im1 = load_crop('MapChart_Map_9K57q58V.png')
    fine, nf = label_map(im2, 120)
    coarse, nc = label_map(im1, 600)
    print('fine provinces', nf, 'coarse regions', nc, 'size', W, H)
    # adjacency with shared border length
    pairs = {}
    for a, b in ((fine[:, :-1], fine[:, 1:]), (fine[:-1, :], fine[1:, :])):
        m = (a != b) & (a > 0) & (b > 0)
        aa = np.minimum(a[m], b[m]); bb = np.maximum(a[m], b[m])
        key = aa.astype(np.int64) * 100000 + bb
        u, c = np.unique(key, return_counts=True)
        for k, cnt in zip(u, c): pairs[int(k)] = pairs.get(int(k), 0) + int(cnt)
    adj = {}
    for k, cnt in pairs.items():
        a, b = divmod(k, 100000)
        if cnt >= 4:
            adj.setdefault(a, set()).add(b); adj.setdefault(b, set()).add(a)
    print('adjacency pairs', sum(len(v) for v in adj.values()) // 2)
    np.savez_compressed(f'{WORK}/stage1.npz', fine=fine, coarse=coarse)
    json.dump({str(k): sorted(v) for k, v in adj.items()}, open(f'{WORK}/adj.json', 'w'))
    # quick preview: random colours
    rng = np.random.default_rng(1)
    pal = rng.integers(60, 230, (nf + 1, 3)).astype(np.uint8); pal[0] = (203, 229, 253)
    Image.fromarray(pal[fine]).resize((W // 3, H // 3), Image.NEAREST).save(f'{WORK}/fine_preview.png')
    pal2 = rng.integers(60, 230, (nc + 1, 3)).astype(np.uint8); pal2[0] = (203, 229, 253)
    Image.fromarray(pal2[coarse]).resize((W // 3, H // 3), Image.NEAREST).save(f'{WORK}/coarse_preview.png')
