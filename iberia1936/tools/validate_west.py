#!/usr/bin/env python3
"""Batı Cephesi veri doğrulaması (referanslar, simetri, bağlantı)."""
import json, collections, sys
from pathlib import Path
D = Path(__file__).resolve().parent.parent / 'data' / 'west'
prov = json.load(open(D / 'provinces.json'))['provinces']; P = {p['id']: p for p in prov}
st = json.load(open(D / 'states.json')); T = json.load(open(D / 'templates.json'))
sc = json.load(open(D / 'scenario.json')); meta = json.load(open(D / 'meta.json')); ft = json.load(open(D / 'focus_tree.json'))
cities = {p['city']['name']: p['id'] for p in prov if p['city']}
bad = []
def chk(c, m):
    if not c: bad.append(m)
for u in sc['units']:
    chk(u['tpl'] in T, ('tpl', u['tpl'])); chk(not P[u['prov']]['blocked'], ('blocked', u['city']))
for n in meta['neutrals']:
    for u in n['units']: chk(u['city'] in cities and u['tpl'] in T, ('nu', u))
for d in meta['decisions']:
    for e in d['effects']:
        if e['t'] == 'spawn': chk(e['city'] in cities and e['tpl'] in T, ('dec', d['id']))
for s, l in ft.items():
    for f in l:
        for e in f['effects']:
            if e['t'] == 'spawn': chk(e['city'] in cities, ('focus', f['id']))
            if e['t'] == 'state_build': chk(e['state'] in [x['id'] for x in st], ('state', e['state']))
for p in prov:
    for n in p['neighbors']: chk(p['id'] in P[n]['neighbors'], ('asym', p['id'], n))
    for r in p['rivers']: chk(r in p['neighbors'], ('river', p['id'], r))
    chk(p['id'] < 512, 'id>=512')
for s in st:
    chk(s['center'] in s['provinces'], ('center', s['id']))
print('il', len(prov), 'eyalet', len(st), 'sorun', bad if bad else 'yok')
sys.exit(1 if bad else 0)
