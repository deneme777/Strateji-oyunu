"""Writes templates / balance / scenario / events JSON (hand-authored game data)."""
import json, pickle, sys
sys.path.insert(0, '/home/claude/game/tools')
OUT = '/home/claude/game/data'
st = pickle.load(open('/home/claude/work/stage2.pkl', 'rb'))
city_prov = st['city_prov']

templates = {
 "milicia":      dict(name="Milis Taburu",      org=35, hp=40, atk=5,  df=8,  speed=1.0,  sup=1.0, cost=14),
 "guardia":      dict(name="Asalto/Sivil Muhafız", org=50, hp=45, atk=8, df=10, speed=1.0, sup=1.0, cost=28),
 "regular":      dict(name="Muvazzaf Tümen",    org=55, hp=50, atk=9,  df=11, speed=1.0,  sup=1.1, cost=30),
 "brigada_mixta":dict(name="Karma Tugay",       org=52, hp=50, atk=9,  df=11, speed=1.0,  sup=1.0, cost=28),
 "requete":      dict(name="Requeté (Karlist)", org=45, hp=40, atk=8,  df=9,  speed=1.0,  sup=0.9, cost=22),
 "falange":      dict(name="Falanj Milisi",     org=36, hp=36, atk=6,  df=8,  speed=1.0,  sup=0.9, cost=12),
 "regulares":    dict(name="Regulares (Fas)",   org=65, hp=50, atk=13, df=11, speed=1.15, sup=1.0, cost=40),
 "legion":       dict(name="Yabancı Lejyon",    org=72, hp=55, atk=15, df=12, speed=1.1,  sup=1.1, cost=45),
 "gudari":       dict(name="Bask Gudari",       org=45, hp=42, atk=7,  df=10, speed=1.0,  sup=1.0, cost=22),
 "intl":         dict(name="Enternasyonal Tugay", org=62, hp=45, atk=13, df=12, speed=1.0, sup=1.1, cost=40),
 "ctv":          dict(name="İtalyan CTV",       org=62, hp=50, atk=12, df=11, speed=1.2,  sup=1.3, cost=40),
 "tank":         dict(name="Zırh Taburu",       org=50, hp=28, atk=17, df=7,  speed=1.3,  sup=1.6, cost=55),
}
balance = dict(
 start_date="1936-07-18T00:00:00", end_date="1939-04-01T00:00:00",
 move_base_hours=14.0, zoc_mult=1.6,
 terrain_move={"plains":1.0,"hills":1.3,"mountain":2.0,"forest":1.4,"marsh":1.8,"urban":1.0,"desert":1.15},
 terrain_att={"plains":1.0,"hills":0.85,"mountain":0.6,"forest":0.85,"marsh":0.75,"urban":0.8,"desert":1.0},
 terrain_def={"plains":1.0,"hills":1.2,"mountain":1.5,"forest":1.15,"marsh":1.0,"urban":1.3,"desert":1.0},
 river_att=0.75, fort_per_level=0.12, width=6,
 k_org=0.055, k_hp=0.020, k_moral=0.35, counter=0.85,
 weather_att={"clear":1.0,"rain":0.9,"snow":0.8,"heat":0.95,"mud":0.85},
 weather_move={"clear":1.0,"rain":0.85,"snow":0.7,"heat":0.95,"mud":0.75},
 hub_cap_power=1.0, hub_cap_range=14.0, hub_state_power=0.9, hub_state_isolated=0.45, hub_state_range=3.2,
 supply_capacity=14.0, local_stock_days=40.0,
 out_supply_org=3.0, out_supply_moral=1.5, low_supply_org=2.0, low_supply_moral=0.5,
 org_regen_day=0.06, moral_regen_day=1.0,
 build_cost=dict(infra=30, civ=60, mil=60, fort=40), build_daily_cap=10.0, train_days=18,
 equip_per_mil_day=0.5,
)
generals = [
 dict(id=1, name="José Miaja", side="REP", atk=2, df=4), dict(id=2, name="Vicente Rojo", side="REP", atk=3, df=3),
 dict(id=3, name="Sebastián Pozas", side="REP", atk=2, df=3), dict(id=4, name="Asensio Torrado", side="REP", atk=2, df=2),
 dict(id=5, name="Buenaventura Durruti", side="REP", atk=3, df=1), dict(id=6, name="Francisco Llano", side="REP", atk=2, df=2),
 dict(id=11, name="Francisco Franco", side="NAC", atk=4, df=4), dict(id=12, name="Emilio Mola", side="NAC", atk=3, df=3),
 dict(id=13, name="Queipo de Llano", side="NAC", atk=3, df=2), dict(id=14, name="Miguel Cabanellas", side="NAC", atk=2, df=3),
 dict(id=15, name="Juan Yagüe", side="NAC", atk=5, df=2), dict(id=16, name="Antonio Aranda", side="NAC", atk=2, df=4),
 dict(id=17, name="Varela", side="NAC", atk=4, df=3), dict(id=18, name="Kindelán", side="NAC", atk=2, df=2),
]
armies = [
 dict(key="rep_centro", side="REP", name="Madrid Savunma Ordusu", general=1),
 dict(key="rep_cat", side="REP", name="Katalonya Kolonları", general=5),
 dict(key="rep_norte", side="REP", name="Kuzey Ordusu (Euzkadi)", general=3),
 dict(key="rep_asturias", side="REP", name="Asturias Cephesi", general=6),
 dict(key="rep_levante", side="REP", name="Levante Ordusu", general=2),
 dict(key="rep_sur", side="REP", name="Güney Ordusu", general=4),
 dict(key="nac_africa", side="NAC", name="Afrika Ordusu", general=11),
 dict(key="nac_norte", side="NAC", name="Kuzey Ordusu (Mola)", general=12),
 dict(key="nac_sur", side="NAC", name="Güney Ordusu (Queipo)", general=13),
 dict(key="nac_aragon", side="NAC", name="Aragón Ordusu", general=14),
 dict(key="nac_galicia", side="NAC", name="Galiçya Kuvveti", general=None),
 dict(key="nac_oviedo", side="NAC", name="Oviedo Garnizonu", general=16),
 dict(key="nac_palma", side="NAC", name="Mallorca Kuvveti", general=None),
 dict(key="nac_alcazar", side="NAC", name="Toledo Alcázarı", general=None),
]
U = []  # (side, tpl, city, n, army, tags)
def u(side, tpl, city, n, army, tags=()): U.append(dict(side=side, tpl=tpl, prov=city_prov[city], city=city, n=n, army=army, tags=list(tags)))
# --- Cumhuriyetçiler
u("REP","milicia","Madrid",4,"rep_centro"); u("REP","guardia","Madrid",2,"rep_centro"); u("REP","regular","Madrid",1,"rep_centro")
u("REP","milicia","Guadalajara",1,"rep_centro"); u("REP","milicia","Cuenca",1,"rep_centro")
u("REP","milicia","Barcelona",4,"rep_cat"); u("REP","guardia","Barcelona",2,"rep_cat"); u("REP","milicia","Lleida",2,"rep_cat")
u("REP","milicia","Tarragona",1,"rep_cat"); u("REP","milicia","Girona",1,"rep_cat")
u("REP","gudari","Bilbao",3,"rep_norte"); u("REP","milicia","San Sebastián",1,"rep_norte"); u("REP","milicia","Santander",2,"rep_norte")
u("REP","milicia","Gijón",3,"rep_asturias"); u("REP","milicia","Oviedo",2,"rep_asturias")
u("REP","regular","Valencia",1,"rep_levante"); u("REP","milicia","Valencia",2,"rep_levante"); u("REP","milicia","Albacete",1,"rep_levante")
u("REP","milicia","Alicante",1,"rep_levante"); u("REP","regular","Cartagena",1,"rep_levante"); u("REP","milicia","Murcia",1,"rep_levante"); u("REP","milicia","Castellón",1,"rep_levante")
u("REP","milicia","Jaén",1,"rep_sur"); u("REP","milicia","Almería",1,"rep_sur"); u("REP","milicia","Málaga",2,"rep_sur"); u("REP","guardia","Málaga",1,"rep_sur")
u("REP","milicia","Badajoz",2,"rep_sur"); u("REP","guardia","Badajoz",1,"rep_sur"); u("REP","milicia","Ciudad Real",1,"rep_sur")
u("REP","milicia","Toledo",2,"rep_centro"); u("REP","milicia","Mahón",1,"rep_levante"); u("REP","milicia","Ibiza",1,"rep_levante")
# --- Milliyetçiler
u("NAC","legion","Tetuán",1,"nac_africa",["africa"]); u("NAC","regulares","Tetuán",1,"nac_africa",["africa"])
u("NAC","regulares","Ceuta",1,"nac_africa",["africa"]); u("NAC","legion","Melilla",1,"nac_africa",["africa"]); u("NAC","regulares","Melilla",1,"nac_africa",["africa"])
u("NAC","requete","Pamplona",3,"nac_norte"); u("NAC","regular","Pamplona",1,"nac_norte"); u("NAC","regular","Burgos",1,"nac_norte"); u("NAC","falange","Burgos",1,"nac_norte")
u("NAC","requete","Vitoria",1,"nac_norte"); u("NAC","regular","Soria",1,"nac_norte"); u("NAC","regular","Valladolid",1,"nac_norte"); u("NAC","falange","Valladolid",1,"nac_norte")
u("NAC","regular","Salamanca",1,"nac_norte"); u("NAC","falange","Segovia",1,"nac_norte"); u("NAC","falange","Ávila",1,"nac_norte")
u("NAC","regular","Sevilla",1,"nac_sur"); u("NAC","falange","Sevilla",1,"nac_sur"); u("NAC","regular","Cádiz",1,"nac_sur")
u("NAC","regular","Córdoba",1,"nac_sur"); u("NAC","regular","Granada",1,"nac_sur"); u("NAC","falange","Huelva",1,"nac_sur"); u("NAC","falange","Algeciras",1,"nac_sur")
u("NAC","regular","Zaragoza",2,"nac_aragon"); u("NAC","regular","Huesca",1,"nac_aragon"); u("NAC","falange","Teruel",1,"nac_aragon")
u("NAC","regular","A Coruña",1,"nac_galicia"); u("NAC","falange","Vigo",1,"nac_galicia"); u("NAC","falange","Ourense",1,"nac_galicia")
u("NAC","regular","Oviedo",1,"nac_oviedo"); u("NAC","guardia","Oviedo",1,"nac_oviedo")
u("NAC","regular","Palma",1,"nac_palma"); u("NAC","falange","Palma",1,"nac_palma")
u("NAC","guardia","Toledo",1,"nac_alcazar",["alcazar"])

# --- ek birlikler (cephe doldurma)
u("NAC","falange","León",1,"nac_norte"); u("NAC","regular","León",1,"nac_norte"); u("NAC","falange","Zamora",1,"nac_norte")
u("NAC","falange","Cáceres",2,"nac_sur"); u("NAC","falange","Logroño",1,"nac_norte"); u("NAC","falange","Palencia",1,"nac_norte")
u("NAC","falange","Lugo",1,"nac_galicia"); u("NAC","falange","Pontevedra",1,"nac_galicia"); u("NAC","falange","Jerez",1,"nac_sur")
u("NAC","requete","Pamplona",2,"nac_norte"); u("NAC","requete","Vitoria",1,"nac_norte"); u("NAC","falange","Soria",1,"nac_norte")
u("NAC","falange","Zaragoza",2,"nac_aragon"); u("NAC","falange","Huesca",1,"nac_aragon"); u("NAC","regular","Teruel",1,"nac_aragon")
u("NAC","falange","Burgos",1,"nac_norte"); u("NAC","falange","Salamanca",1,"nac_norte"); u("NAC","falange","Granada",1,"nac_sur")
u("NAC","falange","Córdoba",1,"nac_sur"); u("NAC","regular","Sevilla",1,"nac_sur"); u("NAC","falange","Santiago",1,"nac_galicia")
u("REP","milicia","Madrid",2,"rep_centro"); u("REP","milicia","Talavera",1,"rep_centro"); u("REP","milicia","Guadalajara",1,"rep_centro")
u("REP","milicia","Barcelona",1,"rep_cat"); u("REP","milicia","Lleida",1,"rep_cat"); u("REP","milicia","Albacete",1,"rep_levante")
u("REP","gudari","Bilbao",1,"rep_norte"); u("REP","milicia","Santander",1,"rep_norte"); u("REP","milicia","Mérida",1,"rep_sur")
u("REP","milicia","Linares",1,"rep_sur"); u("REP","milicia","Cuenca",1,"rep_centro"); u("REP","milicia","Almadén",1,"rep_sur")
u("REP","milicia","Guernica",1,"rep_norte"); u("REP","milicia","Castellón",1,"rep_levante"); u("REP","guardia","Valencia",1,"rep_levante")

# --- cephe yakini ek 'levy' birlikleri: her sinir bolgesi icin ~2 birlik (hat + saldiri yogunlasmasi)
import math
_PJ = json.load(open('/home/claude/game/data/provinces.json'))['provinces']
_P = {p['id']: p for p in _PJ}
_CT = {int(k): v for k, v in json.load(open('/home/claude/game/data/start_control.json')).items()}
def _near_front(side, hops=2):
    fr = {}
    for a, p in _P.items():
        if p['blocked'] or _CT[a] != side: continue
        thr = sum(1 for b in p['neighbors'] if not _P[b]['blocked'] and _CT[b] in ('REP', 'NAC') and _CT[b] != side)
        if thr: fr[a] = thr
    order = sorted(fr, key=lambda a: -fr[a]); seen = {a: 0 for a in fr}; q = list(order)
    while q:
        a = q.pop(0)
        if seen[a] >= hops: continue
        for b in _P[a]['neighbors']:
            if _P[b]['blocked'] or _CT[b] != side or b in seen: continue
            seen[b] = seen[a] + 1; q.append(b)
    return sorted(seen, key=lambda a: (seen[a], -fr.get(a, 0)))
def _add_levy(side, target):
    have = sum(x['n'] for x in U if x['side'] == side)
    cands = _near_front(side)
    existing = [x for x in U if x['side'] == side]
    i = 0; added = 0
    while have + added < target and cands:
        pv = cands[i % len(cands)]; i += 1
        pos = _P[pv]['label']
        near = min(existing, key=lambda x: (_P[x['prov']]['label'][0] - pos[0]) ** 2 + (_P[x['prov']]['label'][1] - pos[1]) ** 2)
        st = _P[pv]['state']
        if side == 'REP': tpl = 'gudari' if st in ('esp_10', 'esp_9') else 'milicia'
        else: tpl = 'requete' if st in ('esp_11', 'esp_10', 'esp_13') else ('regular' if added % 6 == 5 else 'falange')
        U.append(dict(side=side, tpl=tpl, prov=pv, city=_P[pv]['name'], n=1, army=near['army'], tags=[]))
        added += 1
    return added
print('levy REP', _add_levy('REP', 100), 'NAC', _add_levy('NAC', 96))
scenario = dict(
 sides=dict(
  REP=dict(name="Cumhuriyetçiler", color=[0.84,0.27,0.27], capital=city_prov["Madrid"], equipment=45, trainable=["milicia","brigada_mixta"]),
  NAC=dict(name="Milliyetçiler", color=[0.22,0.33,0.74], capital=city_prov["Burgos"], equipment=40, trainable=["falange","requete","regular"]),
 ),
 generals=generals, armies=armies, units=U)
def eff(**k): return k
events = [
 dict(id="start", date="1936-07-18", side="ALL", title="Alzamiento — İç Savaş Başlıyor",
      text="Ordunun bir kısmı Cumhuriyet'e karşı ayaklandı. Fas'ta ve yarımadanın birçok yerinde garnizonlar taraf seçti. Şehirler ve eyalet merkezleri ikmal için hayati: hatları tutun, kuşatılmayın.",
      options=[dict(text="Başla", effects=[])]),
 dict(id="airlift", date="1936-07-25", side="NAC", title="Boğaz Hava Köprüsü",
      text="Donanma Cumhuriyetçilerde kaldı; Afrika Ordusu'nu denizden geçirmek tehlikeli. Alman nakliye uçaklarıyla bir hava köprüsü kurulabilir.",
      options=[dict(text="Afrika Ordusu'nu Sevilla'ya hava ile geçir (+5 moral)", effects=[eff(t="teleport_tag",tag="africa",city="Sevilla"),eff(t="moral",side="NAC",v=5),eff(t="log",text="Afrika Ordusu Boğaz'ı geçti.")]),
               dict(text="Şimdilik bekle", effects=[])]),
 dict(id="axis_aid", date="1936-08-20", side="NAC", title="Alman ve İtalyan Yardımı",
      text="Berlin ve Roma silah ve uçak sevkiyatı gönderiyor.",
      options=[dict(text="Teşekkürle kabul et (+30 teçhizat, Lejyon eğitilebilir)", effects=[eff(t="equipment",side="NAC",v=30),eff(t="unlock",side="NAC",tpl="legion")])]),
 dict(id="franco", date="1936-10-01", side="NAC", title="Franco Başkomutan",
      text="Generaller Franco'yu Generalísimo ilan etti. Komuta birliği morali yükseltiyor.",
      options=[dict(text="Tamam (+8 moral)", effects=[eff(t="moral",side="NAC",v=8)])]),
 dict(id="soviet_aid", date="1936-10-20", side="REP", title="Sovyet Yardımı",
      text="Odessa'dan gelen gemiler tank ve silah getirdi.",
      options=[dict(text="Kabul et (+35 teçhizat, Zırh Taburu, 1 tank Madrid'de)", effects=[eff(t="equipment",side="REP",v=35),eff(t="unlock",side="REP",tpl="tank"),eff(t="spawn",side="REP",tpl="tank",city="Madrid",n=1)])]),
 dict(id="intl_brigades", date="1936-11-08", side="REP", title="Enternasyonal Tugaylar",
      text="Gönüllüler Madrid'e ulaştı.",
      options=[dict(text="Madrid'e sevk et (+2 tugay, +5 moral)", effects=[eff(t="spawn",side="REP",tpl="intl",city="Madrid",n=2),eff(t="moral",side="REP",v=5),eff(t="unlock",side="REP",tpl="intl")])]),
 dict(id="condor", date="1936-11-15", side="NAC", title="Condor Lejyonu",
      text="Alman hava ve zırh desteği geldi.",
      options=[dict(text="Kabul et (+20 teçhizat, +3 moral)", effects=[eff(t="equipment",side="NAC",v=20),eff(t="moral",side="NAC",v=3)])]),
 dict(id="ctv", date="1937-02-01", side="NAC", title="İtalyan CTV Geldi",
      text="İtalyan gönüllü kolordusu Sevilla'da.",
      options=[dict(text="Cepheye sür (+3 İtalyan CTV)", effects=[eff(t="spawn",side="NAC",tpl="ctv",city="Sevilla",n=3),eff(t="unlock",side="NAC",tpl="ctv")])]),
 dict(id="popular_army", date="1937-03-01", side="REP", title="Halk Ordusu",
      text="Milisler düzenli ordu yapısına dönüştürülüyor.",
      options=[dict(text="Milisleri Karma Tugay'a dönüştür (+5 moral)", effects=[eff(t="convert",side="REP",src="milicia",dst="brigada_mixta"),eff(t="moral",side="REP",v=5)]),
               dict(text="Milis yapısını koru", effects=[])]),

 dict(id="mob_nac1", date="1936-08-02", side="NAC", silent=True, title="Falanj ve Requeté seferberliği: +5 birlik",
      text="", options=[dict(text="", effects=[eff(t="spawn",side="NAC",tpl="falange",city="Burgos",n=2),eff(t="spawn",side="NAC",tpl="requete",city="Pamplona",n=2),eff(t="spawn",side="NAC",tpl="falange",city="Valladolid",n=1)])]),
 dict(id="mob_rep1", date="1936-08-05", side="REP", silent=True, title="Halk milisleri seferberliği: +6 birlik",
      text="", options=[dict(text="", effects=[eff(t="spawn",side="REP",tpl="milicia",city="Madrid",n=2),eff(t="spawn",side="REP",tpl="milicia",city="Valencia",n=1),eff(t="spawn",side="REP",tpl="milicia",city="Albacete",n=1),eff(t="spawn",side="REP",tpl="milicia",city="Barcelona",n=2)])]),
 dict(id="mob_nac2", date="1936-11-20", side="NAC", silent=True, title="Yeni askerlik sınıfı çağrıldı: +6 birlik",
      text="", options=[dict(text="", effects=[eff(t="spawn",side="NAC",tpl="regular",city="Burgos",n=2),eff(t="spawn",side="NAC",tpl="regular",city="Sevilla",n=2),eff(t="spawn",side="NAC",tpl="regular",city="Zaragoza",n=2)])]),
 dict(id="mob_rep2", date="1936-12-10", side="REP", silent=True, title="Karma Tugaylar oluşturuldu: +6 birlik",
      text="", options=[dict(text="", effects=[eff(t="spawn",side="REP",tpl="brigada_mixta",city="Madrid",n=2),eff(t="spawn",side="REP",tpl="brigada_mixta",city="Valencia",n=2),eff(t="spawn",side="REP",tpl="brigada_mixta",city="Barcelona",n=2)])]),
]
for name, obj in (('templates', templates), ('balance', balance), ('scenario_1936', scenario), ('events', events)):
    json.dump(obj, open(f'{OUT}/{name}.json', 'w'), ensure_ascii=False, indent=1)
print('units', sum(x['n'] for x in U), 'REP', sum(x['n'] for x in U if x['side']=='REP'), 'NAC', sum(x['n'] for x in U if x['side']=='NAC'))
