"""data/sea_links.json uretir: liman baglantilari ve deniz bolgeleri (v0.6)."""
import json, os
ROOT = os.path.join(os.path.dirname(__file__), '..')
P = json.load(open(f'{ROOT}/data/provinces.json'))['provinces']
city = {p['city']['name']: p['id'] for p in P if p['city']}
links = [("strait","Ceuta","Algeciras",3),("strait","Ceuta","Cádiz",8),("strait","Tetuán","Algeciras",5),("strait","Larache","Cádiz",12),
 ("alboran","Ceuta","Málaga",10),("alboran","Tetuán","Málaga",10),("alboran","Melilla","Málaga",20),("alboran","Melilla","Almería",14),
 ("alboran","Melilla","Murcia",22),
 ("balearic","Palma","Valencia",14),("balearic","Palma","Barcelona",14),("balearic","Palma","Alicante",16),("balearic","Palma","Tarragona",14),
 ("balearic","Mahón","Barcelona",18),("balearic","Mahón","Palma",8),("balearic","Ibiza","Valencia",10),("balearic","Ibiza","Alicante",8),("balearic","Ibiza","Palma",6),
 ("biscay","Santander","Bilbao",4),("biscay","Bilbao","San Sebastián",3),("biscay","San Sebastián","Santander",6),("biscay","Santander","Oviedo",5),
 ("biscay","Oviedo","A Coruña",10),("biscay","Santander","A Coruña",14)]
out = [dict(region=r, a=a, b=b, hours=h) for r, a, b, h in links if a in city and b in city and city[a] != city[b]]
regions = {"strait": {"name": "Cebelitarık Boğazı", "control": "REP"}, "alboran": {"name": "Alborán Denizi", "control": "REP"},
           "balearic": {"name": "Balear Denizi", "control": "REP"}, "biscay": {"name": "Kantabri Denizi", "control": ""}}
json.dump(dict(regions=regions, links=out), open(f'{ROOT}/data/sea_links.json', 'w'), ensure_ascii=False, indent=1)
print(len(out), 'links')
