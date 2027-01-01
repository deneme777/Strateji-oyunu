# -*- coding: utf-8 -*-
"""Bati Cephesi 1940 senaryo verisi: sablonlar, denge, birlikler, olaylar, hedefler, meta.
Kullanim: python3 tools/build_west_data.py   (map dosyalari once build_west_a/b ile uretilmis olmali)"""
import json, collections
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent
D = ROOT / 'data' / 'west'
prov = json.load(open(D / 'provinces.json'))['provinces']
states = json.load(open(D / 'states.json'))
by_city = {p['city']['name']: p['id'] for p in prov if p['city']}
by_name = {p['name']: p['id'] for p in prov}
def P(n):
    if n in by_city: return by_city[n]
    if n in by_name: return by_name[n]
    raise KeyError(n)
def state_of_city(n):
    pid = P(n)
    for s in states:
        if pid in s['provinces']: return s['id']
    raise KeyError(n)

# ---------------------------------------------------------------- sablonlar
T = {
 # Almanya
 'ger_inf':   dict(name='Alman Piyade Tümeni', org=60, hp=56, atk=11, df=12, speed=1.0, sup=1.0, cost=30, man=60, moral=78),
 'ger_inf2':  dict(name='Alman Yedek/Landwehr Tümeni', org=48, hp=48, atk=8, df=10, speed=1.0, sup=1.0, cost=20, man=40, moral=66),
 'ger_jager': dict(name='Alman Dağ Avcıları', org=62, hp=52, atk=12, df=12, speed=1.0, sup=1.0, cost=34, man=60, moral=82),
 'ger_mot':   dict(name='Motorlu Piyade Tümeni', org=58, hp=54, atk=12, df=11, speed=1.35, sup=1.3, cost=42, man=55, moral=80, cls='mot'),
 'panzer':    dict(name='Panzer Tümeni', org=55, hp=52, atk=22, df=12, speed=1.5, sup=1.9, cost=12, man=45, moral=84, cls='arm', eqt='tank', days=26),
 'para':      dict(name='Fallschirmjäger', org=60, hp=40, atk=14, df=10, speed=1.0, sup=0.9, cost=36, man=30, moral=88),
 'ss_vt':     dict(name='SS-Verfügungstruppe', org=66, hp=54, atk=14, df=12, speed=1.2, sup=1.3, cost=44, man=50, moral=86, cls='mot'),
 # Fransa
 'fra_inf':   dict(name='Fransız Piyade Tümeni', org=58, hp=56, atk=9, df=12, speed=1.0, sup=1.0, cost=28, man=55, moral=64),
 'fra_res':   dict(name='Fransız Yedek Tümeni (Série B)', org=44, hp=46, atk=6, df=10, speed=1.0, sup=1.0, cost=18, man=40, moral=54),
 'fra_colonial': dict(name='Sömürge Tümeni (Afrika)', org=56, hp=52, atk=9, df=11, speed=1.0, sup=1.0, cost=26, man=50, moral=70),
 'fra_fort':  dict(name='Kale Garnizonu (Maginot)', org=66, hp=54, atk=4, df=15, speed=0.55, sup=0.8, cost=24, man=45, moral=72, cls='fort'),
 'fra_mot':   dict(name='Motorlu Piyade (DIM)', org=56, hp=52, atk=10, df=11, speed=1.3, sup=1.3, cost=38, man=50, moral=66, cls='mot'),
 'dlm':       dict(name='DLM (Hafif Mekanize Tümen)', org=54, hp=48, atk=16, df=11, speed=1.35, sup=1.6, cost=8, man=35, moral=70, cls='arm', eqt='tank', days=24),
 'dcr':       dict(name='DCR (Zırhlı Tümen, B1 bis)', org=58, hp=52, atk=20, df=14, speed=1.15, sup=1.8, cost=11, man=40, moral=70, cls='arm', eqt='tank', days=28),
 # Ingiltere
 'bef_inf':   dict(name='İngiliz Piyade Tümeni (BEF)', org=58, hp=54, atk=10, df=12, speed=1.0, sup=1.1, cost=30, man=55, moral=76),
 'bef_tank':  dict(name='İngiliz Zırhlı Tugayı (Matilda)', org=52, hp=40, atk=17, df=15, speed=0.95, sup=1.6, cost=6, man=25, moral=76, cls='arm', eqt='tank', days=20),
 # Belcika / Hollanda
 'bel_inf':   dict(name='Belçika Piyade Tümeni', org=50, hp=50, atk=8, df=10, speed=1.0, sup=1.0, cost=20, man=40, moral=62),
 'bel_chas':  dict(name='Chasseurs Ardennais', org=56, hp=46, atk=8, df=12, speed=1.0, sup=0.9, cost=24, man=35, moral=70),
 'bel_cav':   dict(name='Belçika Mekanize Süvari', org=46, hp=44, atk=10, df=9, speed=1.3, sup=1.2, cost=22, man=30, moral=64, cls='mot'),
 'bel_fort':  dict(name='Belçika Kale Garnizonu (Liège/Namur)', org=60, hp=50, atk=3, df=14, speed=0.5, sup=0.8, cost=20, man=30, moral=66, cls='fort'),
 'ned_inf':   dict(name='Hollanda Piyade Tümeni', org=46, hp=44, atk=7, df=9, speed=1.0, sup=1.0, cost=18, man=35, moral=58),
 'ned_gren':  dict(name='Hollanda Grenadier/Jager', org=54, hp=46, atk=8, df=10, speed=1.0, sup=1.0, cost=22, man=30, moral=66),
}
json.dump(T, open(D / 'templates.json', 'w'), ensure_ascii=False, indent=1)

# ---------------------------------------------------------------- denge
bal = json.load(open(ROOT / 'data' / 'iberia' / 'balance.json'))
bal.update({
 'start_date': '1940-04-01T00:00:00', 'end_date': '1941-01-01T00:00:00',
 'terrain_att_arm': {'plains': 1.15, 'hills': 0.85, 'mountain': 0.45, 'forest': 0.65, 'marsh': 0.55, 'urban': 0.6, 'desert': 1.1},
 'bunker_per_level': 0.18, 'arm_vs_bunker': 0.07, 'combined_arms': 0.10, 'fort_unit_bunker': 0.08, 'overrun_org': 0.35,
 'train_days': 20,
})
bal['terrain_move'].update({'marsh': 1.6})
json.dump(bal, open(D / 'balance.json', 'w'), indent=1)

# ---------------------------------------------------------------- generaller / ordular
G = [
 (1, 'Maurice Gamelin', 'REP', 2, 3), (2, 'Georges Blanchard', 'REP', 2, 3), (3, 'Henri Giraud', 'REP', 2, 2), (4, 'André Corap', 'REP', 1, 2),
 (5, 'Charles Huntziger', 'REP', 2, 3), (6, 'Charles Condé', 'REP', 2, 3), (7, 'Victor Requin', 'REP', 2, 3), (8, 'Charles Bourret', 'REP', 1, 3),
 (9, 'Jean Garchery', 'REP', 2, 2), (10, 'Alphonse Georges', 'REP', 2, 4), (11, 'Lord Gort', 'REP', 2, 3), (12, 'Charles de Gaulle', 'REP', 4, 2),
 (13, 'René Olry', 'REP', 1, 4),
 (21, 'Fedor von Bock', 'NAC', 3, 3), (22, 'Gerd von Rundstedt', 'NAC', 3, 4), (23, 'Wilhelm von Leeb', 'NAC', 2, 4), (24, 'Walter von Reichenau', 'NAC', 4, 2),
 (25, 'Georg von Küchler', 'NAC', 3, 2), (26, 'Günther von Kluge', 'NAC', 3, 3), (27, 'Wilhelm List', 'NAC', 3, 3), (28, 'Ernst Busch', 'NAC', 2, 3),
 (29, 'Heinz Guderian', 'NAC', 5, 2), (30, 'Ewald von Kleist', 'NAC', 3, 2), (31, 'Erwin von Witzleben', 'NAC', 2, 3), (32, 'Friedrich Dollmann', 'NAC', 2, 3),
 (33, 'Erwin Rommel', 'NAC', 5, 1),
]
generals = [dict(id=i, name=n, side=s, atk=a, df=d) for i, n, s, a, d in G]
A = [
 ('f_1', 'REP', '1. Ordu (Kuzey)', 2), ('f_7', 'REP', '7. Ordu (Sahil)', 3), ('f_9', 'REP', '9. Ordu (Meuse)', 4), ('f_2', 'REP', '2. Ordu (Sedan)', 5),
 ('f_3', 'REP', '3. Ordu (Metz)', 6), ('f_4', 'REP', '4. Ordu (Saar)', 7), ('f_5', 'REP', '5. Ordu (Alsace)', 8), ('f_8', 'REP', '8. Ordu (Belfort)', 9),
 ('f_res', 'REP', 'Genel Yedek / Zırhlı Kuvvetler', 12), ('f_alp', 'REP', 'Alp Ordusu', 13), ('bef', 'REP', 'İngiliz Seferi Kuvveti (BEF)', 11),
 ('g_18', 'NAC', '18. Ordu (Hollanda)', 25), ('g_6', 'NAC', '6. Ordu (Belçika)', 24), ('g_4', 'NAC', '4. Ordu (Ardennes)', 26), ('g_pz', 'NAC', 'Panzergruppe Kleist', 30),
 ('g_12', 'NAC', '12. Ordu', 27), ('g_16', 'NAC', '16. Ordu', 28), ('g_1', 'NAC', '1. Ordu (Saar)', 31), ('g_7', 'NAC', '7. Ordu (Yukarı Ren)', 32), ('g_res', 'NAC', 'OKH Yedeği', None),
]
armies = [dict(key=k, side=s, name=n, general=g) for k, s, n, g in A]

# (sehir, sablon, adet, ordu, taraf)
OOB = [
 # ---- Almanya
 ('Kleve', 'ger_inf', 3, 'g_18'), ('Kleve', 'panzer', 1, 'g_18'), ('Kleve', 'ger_mot', 1, 'g_18'), ('Münster', 'ger_inf', 2, 'g_18'), ('Lingen', 'ger_inf', 1, 'g_18'), ('Rheine', 'ger_inf', 1, 'g_18'),
 ('Mönchengladbach', 'ger_inf', 3, 'g_6'), ('Aachen', 'ger_inf', 5, 'g_6'), ('Aachen', 'panzer', 2, 'g_6'), ('Köln', 'ger_inf', 2, 'g_6'), ('Köln', 'para', 2, 'g_6'), ('Bonn', 'ger_inf', 2, 'g_6'),
 ('Prüm', 'panzer', 2, 'g_4'), ('Prüm', 'ger_mot', 1, 'g_4'), ('Prüm', 'ger_inf', 3, 'g_4'),
 ('Trier', 'panzer', 3, 'g_pz'), ('Trier', 'ger_mot', 2, 'g_pz'), ('Koblenz', 'panzer', 2, 'g_pz'), ('Koblenz', 'ger_mot', 1, 'g_pz'),
 ('Trier', 'ger_inf', 2, 'g_16'), ('Koblenz', 'ger_inf', 3, 'g_12'), ('Mainz', 'ger_inf', 3, 'g_12'),
 ('Saarbrücken', 'ger_inf', 5, 'g_1'), ('Kaiserslautern', 'ger_inf', 5, 'g_1'),
 ('Mannheim', 'ger_inf', 2, 'g_7'), ('Karlsruhe', 'ger_inf', 3, 'g_7'), ('Baden-Baden', 'ger_inf', 2, 'g_7'), ('Offenburg', 'ger_inf', 2, 'g_7'),
 ('Freiburg', 'ger_inf', 2, 'g_7'), ('Freiburg', 'ger_jager', 1, 'g_7'), ('Lörrach', 'ger_inf', 1, 'g_7'),
 ('Frankfurt', 'ger_inf', 3, 'g_res'), ('Kassel', 'ger_inf2', 3, 'g_res'), ('Hannover', 'ger_inf2', 3, 'g_res'), ('Berlin', 'ger_inf2', 4, 'g_res'), ('Berlin', 'ss_vt', 2, 'g_res'),
 ('Würzburg', 'ger_inf2', 2, 'g_res'), ('Stuttgart', 'ger_inf', 2, 'g_res'), ('Siegen', 'ger_inf2', 2, 'g_res'), ('Gießen', 'ger_mot', 1, 'g_res'),
 # ---- Fransa
 ('Lille', 'fra_inf', 3, 'f_1'), ('Lille', 'dlm', 1, 'f_1'), ('Lille', 'fra_mot', 1, 'f_1'), ('Cambrai', 'fra_inf', 2, 'f_1'), ('Cambrai', 'dcr', 1, 'f_res'),
 ('Lille', 'bef_inf', 3, 'bef'), ('Arras', 'bef_inf', 3, 'bef'), ('Arras', 'bef_tank', 1, 'bef'), ('Cambrai', 'bef_inf', 2, 'bef'), ('Amiens', 'bef_inf', 1, 'bef'),
 ('Dunkerque', 'fra_inf', 2, 'f_7'), ('Dunkerque', 'fra_mot', 1, 'f_7'), ('Calais', 'fra_res', 1, 'f_7'),
 ('Hirson', 'fra_inf', 2, 'f_9'), ('Hirson', 'fra_res', 1, 'f_9'), ('Charleville', 'fra_res', 2, 'f_9'), ('Charleville', 'fra_inf', 1, 'f_9'), ('Charleville', 'dlm', 1, 'f_9'),
 ('Sedan', 'fra_res', 2, 'f_2'), ('Sedan', 'fra_inf', 1, 'f_2'), ('Verdun', 'fra_inf', 2, 'f_2'), ('Verdun', 'fra_res', 1, 'f_2'), ('Bar-le-Duc', 'fra_inf', 1, 'f_2'),
 ('Reims', 'dcr', 2, 'f_res'), ('Reims', 'dlm', 1, 'f_res'),
 ('Metz', 'fra_fort', 4, 'f_3'), ('Metz', 'fra_inf', 2, 'f_3'), ('Nancy', 'fra_inf', 3, 'f_3'), ('Nancy', 'dcr', 1, 'f_res'), ('Toul', 'fra_inf', 2, 'f_3'), ('Toul', 'fra_res', 2, 'f_3'),
 ('Sarreguemines', 'fra_fort', 2, 'f_4'), ('Sarreguemines', 'fra_inf', 2, 'f_4'), ('Sarreguemines Batısı', 'fra_fort', 1, 'f_4'), ('Sarreguemines Batısı', 'fra_inf', 1, 'f_4'),
 ('Bitche', 'fra_fort', 3, 'f_4'), ('Bitche', 'fra_inf', 1, 'f_4'),
 ('Strasbourg', 'fra_fort', 2, 'f_5'), ('Strasbourg', 'fra_inf', 2, 'f_5'), ('Colmar', 'fra_inf', 2, 'f_5'), ('Mulhouse', 'fra_inf', 1, 'f_5'),
 ('Belfort', 'fra_inf', 1, 'f_8'), ('Belfort', 'fra_fort', 1, 'f_8'), ('Épinal', 'fra_res', 2, 'f_8'), ('Besançon', 'fra_inf', 2, 'f_8'), ('Dijon', 'fra_inf', 2, 'f_res'),
 ('Paris', 'fra_res', 3, 'f_res'), ('Rouen', 'fra_res', 2, 'f_res'), ('Orléans', 'fra_res', 2, 'f_res'), ('Amiens', 'fra_res', 1, 'f_res'), ('Troyes', 'fra_inf', 1, 'f_res'), ('Chaumont', 'fra_res', 1, 'f_res'),
 ('Lyon', 'fra_colonial', 2, 'f_alp'), ('Grenoble', 'fra_inf', 3, 'f_alp'), ('Nice', 'fra_res', 1, 'f_alp'), ('Marseille', 'fra_colonial', 2, 'f_alp'),
 ('Toulouse', 'fra_colonial', 2, 'f_res'), ('Bordeaux', 'fra_res', 1, 'f_res'),
]
GER_T = {t for t in T if t.startswith(('ger_', 'panzer', 'para', 'ss_'))}
units = []
for city, tpl, n, army in OOB:
    side = 'NAC' if tpl in GER_T else 'REP'
    units.append(dict(side=side, tpl=tpl, prov=P(city), city=city, n=n, army=army, tags=[]))
cap = {'REP': P('Paris'), 'NAC': P('Berlin')}
scenario = {
 'sides': {
  'REP': dict(name='Müttefikler (Fransa)', color=[0.20, 0.42, 0.85], capital=cap['REP'], equipment=80,
              trainable=['fra_inf', 'fra_res', 'fra_colonial', 'fra_fort', 'fra_mot', 'dlm', 'dcr']),
  'NAC': dict(name='Almanya', color=[0.36, 0.37, 0.42], capital=cap['NAC'], equipment=90,
              trainable=['ger_inf', 'ger_inf2', 'ger_mot', 'panzer', 'ger_jager']),
 },
 'generals': generals, 'armies': armies, 'units': units,
}
json.dump(scenario, open(D / 'scenario.json', 'w'), ensure_ascii=False, indent=1)
print('birlik', sum(u['n'] for u in units if u['side'] == 'REP'), sum(u['n'] for u in units if u['side'] == 'NAC'))

# ---------------------------------------------------------------- tarafsizlar
def U(city, tpl, n): P(city); return dict(city=city, tpl=tpl, n=n)
bel_units = [U('Ypres', 'bel_inf', 1), U('Kortrijk', 'bel_inf', 1), U('Gent', 'bel_inf', 2), U('Anvers', 'bel_inf', 2), U('Turnhout', 'bel_inf', 1),
             U('Leuven', 'bel_inf', 2), U('Leuven', 'bel_cav', 1), U('Brüksel', 'bel_inf', 1), U('Mons', 'bel_inf', 1), U('Charleroi', 'bel_inf', 1),
             U('Hasselt', 'bel_inf', 1), U('Liège', 'bel_inf', 1), U('Liège', 'bel_fort', 2), U('Namur', 'bel_inf', 1), U('Namur', 'bel_fort', 1),
             U('Marche', 'bel_chas', 1), U('Bastogne', 'bel_chas', 1), U('Verviers', 'bel_inf', 1)]
ned_units = [U('Den Helder', 'ned_inf', 1), U('Haarlem', 'ned_inf', 1), U('Amsterdam', 'ned_inf', 1), U('Lahey', 'ned_gren', 1), U('Lahey', 'ned_inf', 1),
             U('Rotterdam', 'ned_inf', 1), U('Arnhem', 'ned_inf', 1), U('Breda', 'ned_inf', 1), U('Eindhoven', 'ned_inf', 1), U('Maastricht', 'ned_inf', 1),
             U('Zwolle', 'ned_inf', 1), U('Groningen', 'ned_inf', 1)]
neutrals = [
 dict(tag='BEL', name='Belçika', ally='REP', army_name='Belçika Ordusu', units=bel_units,
      desc='Tarafsız. Liège/Namur kaleleri ve Albert Kanalı hattı. Saldırıya uğrarsa Müttefiklere katılır; o zamana kadar Fransız/İngiliz birlikleri giremez.'),
 dict(tag='NED', name='Hollanda', ally='REP', army_name='Hollanda Ordusu', units=ned_units,
      desc='Tarafsız. Nehir ve sular ("Fortress Holland") yürüyüşü ve zırh saldırısını yavaşlatır.'),
 dict(tag='LUX', name='Lüksemburg', ally='REP', army_name='Lüksemburg Jandarması', units=[],
      desc='Tarafsız, neredeyse savunmasız. Ardennes ve Sedan yönündeki en kısa yol buradan geçer.'),
]

# ---------------------------------------------------------------- kararlar
decisions = [
 dict(id='uk_div', side='REP', name='İngiltere: Piyade Takviyesi', desc='Cherbourg\'a 2 İngiliz piyade tümeni (BEF) çıkarır. Benelüks dahil her yerde kullanılabilir.', pp=30, max=6, cd=18, hold='Cherbourg',
      effects=[dict(t='spawn', side='REP', city='Cherbourg', tpl='bef_inf', n=2, tags=['BEF'])], msg='İngiliz takviye tümenleri Cherbourg\'a çıktı.'),
 dict(id='uk_tank', side='REP', name='İngiltere: Zırhlı Tugay (Matilda)', desc='Le Havre\'a 1 İngiliz zırhlı tugayı (zırh teçhizatı harcamaz).', pp=40, max=3, cd=28, hold='Le Havre',
      effects=[dict(t='spawn', side='REP', city='Le Havre', tpl='bef_tank', n=1, tags=['BEF'])], msg='İngiliz zırhlı tugayı Le Havre\'a çıktı.'),
 dict(id='uk_air', side='REP', name='İngiltere: RAF Avcı/Bombardıman Desteği', desc='+10 avcı, +4 yakın destek, +4 bombardıman teçhizatı.', pp=35, max=4, cd=20,
      effects=[dict(t='eq', side='REP', item='fighter', v=10), dict(t='eq', side='REP', item='cas', v=4), dict(t='eq', side='REP', item='bomber', v=4)], msg='RAF filoları Fransa\'ya konuşlandı.'),
 dict(id='uk_benelux', side='REP', name='İngiltere: Anvers Çıkarması', desc='Belçika savaşa girdikten sonra Anvers limanına 2 İngiliz tümeni çıkarır (Benelüks cephesi).', pp=30, max=3, cd=15, req='war:BEL', hold='Anvers',
      effects=[dict(t='spawn', side='REP', city='Anvers', tpl='bef_inf', n=2, tags=['BEF'])], msg='İngiliz tümenleri Anvers\'e çıktı.'),
 dict(id='fr_colonial', side='REP', name='Sömürge Seferberliği (Afrika Ordusu)', desc='Marseille\'e 2 sömürge tümeni getirir.', pp=40, max=3, cd=25, hold='Marseille',
      effects=[dict(t='spawn', side='REP', city='Marseille', tpl='fra_colonial', n=2)], msg='Sömürge tümenleri Marseille\'e ulaştı.'),
 dict(id='ger_para_be', side='NAC', name='Fallschirmjäger: Belçika Kaleleri', desc='Eben-Emael tarzı hava indirme: Liège çevresine 2 paraşütçü taburu iner. (Belçika savaştayken)', pp=35, max=2, cd=14, req='war:BEL', hold='Hasselt',
      effects=[dict(t='spawn', side='NAC', city='Hasselt', tpl='para', n=2)], msg='Paraşütçüler Albert Kanalı hattına indi.'),
 dict(id='ger_para_nl', side='NAC', name='Fallschirmjäger: Rotterdam/Lahey', desc='Hollanda savaştayken Rotterdam\'a hava indirme (2 tabur).', pp=35, max=2, cd=14, req='war:NED', hold='Rotterdam',
      effects=[dict(t='spawn', side='NAC', city='Rotterdam', tpl='para', n=2)], msg='Paraşütçüler Rotterdam çevresine indi.'),
 dict(id='ger_panzer_prog', side='NAC', name='Panzer Üretim Hızlandırma', desc='+8 zırh teçhizatı (yeni Panzer tümenleri için).', pp=40, max=3, cd=28,
      effects=[dict(t='eq', side='NAC', item='tank', v=8)], msg='Panzer üretimi hızlandırıldı.'),
 dict(id='ger_luft', side='NAC', name='Luftwaffe Seferberliği', desc='+8 avcı, +6 yakın destek, +6 bombardıman teçhizatı.', pp=35, max=4, cd=20,
      effects=[dict(t='eq', side='NAC', item='fighter', v=8), dict(t='eq', side='NAC', item='cas', v=6), dict(t='eq', side='NAC', item='bomber', v=6)], msg='Luftwaffe filoları takviye edildi.'),
]
help_extra = """BATI CEPHESİ 1940 — YENİLİKLER
DİPLOMASİ: Belçika, Hollanda ve Lüksemburg başta TARAFSIZDIR; bölgelerine kimse giremez (haritada renkli/gri). Almanya olarak üstteki Diplomasi düğmesinden "Savaş ilan et" (SG gerekir) ile ülkeyi savaşa sokarsın; ülke Müttefik tarafa geçer, ordusu belirir. Fransa olarak savaş ilan edemezsin: Almanya 10 Mayıs 1940'ta yapay zekâda otomatik ilan eder; Almanya sen isen zamanlama senin kararın.
ZIRH: Panzer, DLM, DCR ve İngiliz zırhlı tugayları açık arazide (ova, tepelik) çok güçlüdür; orman, dağ, şehir, bataklık ve nehir geçişinde zayıflar. Zırh + piyade birlikte saldırınca "birleşik silahlar" bonusu verir. Zırh tümenleri eğitilirken piyade değil ZIRH teçhizatı harcar: Üretim panelinde Zırh hattına fabrika ver. Bunker'lı bölgeye zırh saldırısı çok zayıflar.
BUNKER / MAGINOT: Haritada ▣ rozetli bölgeler tahkimatlıdır (1-5). Maginot Hattı (Metz–Bitche–Strasbourg) seviye 4-5, Siegfried Hattı seviye 2-3, Liège/Namur/Anvers kaleleri 3-4. Kale Garnizonu tümenleri bunker bölgesinde ek savunma kazanır ama yavaştır. Ardennes ve Sedan ise zayıf korunur — orman ve nehir (Meuse) yürüyüşü yavaşlatır.
İNGİLTERE: Karar panelinden (Milli → Kararlar) İngiliz piyade, zırhlı tugay ve RAF desteği iste; BEF birlikleri Cherbourg/Le Havre/Anvers limanlarına çıkar ve Fransa'da ve Benelüks'te serbestçe kullanılır.
ZAFER: Paris düşerse Fransa hükümeti bir kez taşınır; sonra başkent düşerse veya bölge kaybı %50'yi aşarsa Fransa çöker. Almanya ise bölgelerinin %65'ini kaybederse çöker. Süre sonu 1 Ocak 1941: puan farkı %12'den azsa beraberlik."""
meta = dict(
 id='west', title='Batı Cephesi 1940', seed=1940, cap_moves=1, min_prov=12, deploy=False,
 intro='Nisan 1940: Garip Savaş sürüyor. Almanya Batı Cephesi için hazırlanıyor; Fransa Maginot Hattı\'nın ve İngiliz seferi kuvvetinin arkasında bekliyor. Belçika ve Hollanda tarafsız. Tarafını seç:',
 side1_btn='Fransa ve Müttefikler (Paris)', side2_btn='Almanya (Berlin)',
 flags=['flag_fra', 'flag_ger'], side_tr=['-', 'Müttefik', 'Alman', 'Tarafsız', 'Dış'],
 war_name='Batı Cephesi 1940 (Nisan – Aralık 1940)', end_text='1 Ocak 1941', start_city='Paris',
 aggressor='NAC', attack_date='1940-05-10', declare_cost=15,
 collapse=dict(REP=0.50, NAC=0.35), manpower=dict(REP=700, NAC=800),
 eq_start=dict(REP=dict(tank=16, art=40, fighter=24, cas=8, bomber=10), NAC=dict(tank=26, art=44, fighter=34, cas=18, bomber=22)),
 ai_tank_w=0.16,
 neutral_colors=dict(BEL=[0.90, 0.82, 0.45], NED=[0.93, 0.68, 0.42], LUX=[0.86, 0.58, 0.62]),
 neutrals=neutrals, decisions=decisions, help_extra=help_extra,
)
json.dump(meta, open(D / 'meta.json', 'w'), ensure_ascii=False, indent=1)

# ---------------------------------------------------------------- olaylar
def ev(i, date, side, title, text, opts, silent=False):
    e = dict(id=i, date=date, side=side, title=title, text=text, options=opts)
    if silent: e['silent'] = True
    return e
def opt(t, *effects): return dict(text=t, effects=list(effects))
events = [
 ev('start', '1940-04-01', 'ALL', 'Garip Savaş — Batı Cephesi', 'Eylül 1939\'dan beri iki ordu birbirine bakıyor ama büyük çatışma yok. Fransa Maginot Hattı\'na ve İngiliz seferi kuvvetine güveniyor; Almanya Batı için hazırlanıyor. Belçika, Hollanda ve Lüksemburg tarafsız: onlara saldırı ancak savaş ilanıyla başlar (Diplomasi düğmesi). Hazırlık yap, sonra başlat.', [opt('Başla')]),
 ev('norway', '1940-04-09', 'ALL', 'Danimarka ve Norveç', 'Almanya Danimarka\'yı ve Norveç\'in kritik limanlarını ele geçirdi. Müttefiklerin dikkati kuzeye kaydı; Berlin\'de Batı hazırlıkları hızlanıyor.', [opt('Tamam', dict(t='moral', side='NAC', v=3), dict(t='pp', side='REP', v=-5))]),
 ev('gelb_nac', '1940-05-09', 'NAC', 'Fall Gelb: Emir Bekleniyor', 'Hava tahmini uygun. OKW hazır: Belçika ve Hollanda\'ya savaş ilanı için Diplomasi ekranını kullan. Ana darbe için Ardennes\'ten Sedan\'a (Sichelschnitt) zırh yığınağı yap; B Grubu Hollanda ve Belçika\'da dikkat çeksin.', [opt('Anlaşıldı (+20 SG, +5 moral)', dict(t='pp', side='NAC', v=20), dict(t='moral', side='NAC', v=5))]),
 ev('gelb_rep', '1940-05-09', 'REP', 'İstihbarat: Alman Hareketliliği', 'Rhin boyunca birlik hareketleri artıyor. Belçika tarafsızlığını koruyor; sınırı geçmeden onlara yardım edemezsin. Alman saldırısı gelirse Dyle Planı: mobil birliklerle Belçika\'ya ilerle. Ardennes\'i kolay geçilmez sanıp ihmal etme.', [opt('Anlaşıldı (+4 moral)', dict(t='moral', side='REP', v=4))]),
 ev('dow_BEL', '9999-01-01', 'ALL', 'Belçika Savaşta', 'Belçika silahlı kuvvetleri seferber oldu. Fransız ve İngiliz birlikleri artık Belçika topraklarına girebilir. Albert Kanalı, Liège ve Namur kaleleri Müttefik hattının parçası.', [opt('Tamam', dict(t='moral', side='REP', v=3), dict(t='moral', side='NAC', v=2))]),
 ev('dow_NED', '9999-01-01', 'ALL', 'Hollanda Savaşta', 'Hollanda ordusu savaşta. Sular ve nehir hatları ("Fortress Holland") savunmanın temeli; Alman zırhı bataklıkta ağır ilerler.', [opt('Tamam', dict(t='moral', side='REP', v=2))]),
 ev('dow_LUX', '9999-01-01', 'ALL', 'Lüksemburg İşgal Altında', 'Lüksemburg savaşa girdi ama direnemeyecek durumda. Ardennes\'e giden yol açıldı.', [opt('Tamam')]),
 ev('dunkirk', '1940-05-27', 'ALL', 'Dynamo: Manş\'ta Tahliye Hazırlığı', 'Kuzeydeki kuvvetler denize sıkışırsa İngiliz limanlarından tahliye mümkün. Gemiler Dunkerque, Calais ve Oostende hattını izliyor. Cephe çökmeden önce yedek toparlayın.', [opt('Tamam', dict(t='pp', side='REP', v=10))]),
 ev('italy', '1940-06-10', 'ALL', 'İtalya Savaşa Girdi', 'Mussolini Fransa\'ya savaş ilan etti. Güney Fransa\'da Alp cephesi açıldı (bu senaryoda İtalya doğrudan harekete geçmez; Fransız moralini etkiler).', [opt('Tamam', dict(t='moral', side='REP', v=-5), dict(t='moral', side='NAC', v=3))]),
 ev('battle_britain', '1940-08-13', 'ALL', 'Britanya Hava Savaşı', 'Luftwaffe filolarının çoğu Britanya\'ya çevrildi; Batı\'da hava desteği azaldı, RAF ise Fransa\'ya daha az uçak gönderebiliyor.', [opt('Tamam', dict(t='eq', side='NAC', item='fighter', v=-10), dict(t='eq', side='NAC', item='bomber', v=-8))]),
 ev('us_aid', '1940-09-01', 'REP', 'Amerikan Yardımı', 'Cash and Carry kapsamında Amerikan silahları geliyor.', [opt('Teşekkürler (+20 teçhizat, +4 zırh)', dict(t='equipment', side='REP', v=20), dict(t='eq', side='REP', item='tank', v=4))]),
 ev('winter', '1940-11-20', 'ALL', 'Kış Geliyor', 'Çamur ve kar yürüyüşü ve saldırıyı zorlaştırıyor; bunker ve nehir hatlarını tutanlar kazançlı.', [opt('Tamam')]),
]
json.dump(events, open(D / 'events.json', 'w'), ensure_ascii=False, indent=1)

# ---------------------------------------------------------------- milli hedefler / arastirma / deniz
sl = state_of_city('Metz'); sa = state_of_city('Strasbourg'); sr = state_of_city('Saarbrücken'); sru = state_of_city('Essen')
def eff(t, **k): d = dict(t=t, side='SELF'); d.update(k); return d
focus = {
 'REP': [
  dict(id='f_mob', name='Seferberlik Planı', days=8, req=[], desc='Yedekler çağrıldı: +60 bin insan gücü, +20 teçhizat.', effects=[eff('manpower', v=60), eff('equipment', v=20)]),
  dict(id='f_ind', name='Savaş Sanayisi Programı', days=14, req=['f_mob'], desc='Fabrikalar savaş üretimine geçiyor: +40 teçhizat, +30 SG.', effects=[eff('equipment', v=40), eff('pp', v=30)]),
  dict(id='f_dcr', name='Zırhlı Tümenler (DCR/DLM)', days=14, req=['f_mob'], desc='Zırh üretimi hızlanır: +10 zırh teçhizatı, Zırh araştırması +1.', effects=[eff('eq', item='tank', v=10), eff('tech', branch='arm', v=1)]),
  dict(id='f_maginot', name='Maginot Hattı Garnizonları', days=10, req=['f_mob'], desc='Lorraine ve Alsace\'ta +1 tahkimat, +3 moral.', effects=[eff('state_build', state=sl, k='fort', v=1), eff('state_build', state=sa, k='fort', v=1), eff('moral', v=3)]),
  dict(id='f_uk', name='İngiltere ile Ortak Karargâh', days=12, req=['f_mob'], desc='Gort ile eşgüdüm: +25 SG ve Cherbourg\'a 1 İngiliz tümeni.', effects=[eff('pp', v=25), eff('spawn', city='Cherbourg', tpl='bef_inf', n=1, tags=['BEF'])]),
  dict(id='f_air', name='Armée de l\'Air Modernizasyonu', days=14, req=['f_ind'], desc='+1 hava kanadı, +10 avcı teçhizatı.', effects=[eff('air', v=1), eff('eq', item='fighter', v=10)]),
  dict(id='f_doc', name='Hareketli Savunma Doktrini', days=16, req=['f_dcr'], desc='Doktrin +1, +4 moral.', effects=[eff('tech', branch='doc', v=1), eff('moral', v=4)]),
 ],
 'NAC': [
  dict(id='g_mob', name='Savaş Ekonomisi', days=8, req=[], desc='Dört Yıllık Plan ve savaş üretimi: +30 SG, +20 teçhizat.', effects=[eff('pp', v=30), eff('equipment', v=20)]),
  dict(id='g_panzer', name='Panzer Programı', days=12, req=['g_mob'], desc='+10 zırh teçhizatı, Zırh araştırması +1.', effects=[eff('eq', item='tank', v=10), eff('tech', branch='arm', v=1)]),
  dict(id='g_sichel', name='Sichelschnitt (Orak Darbesi) Planı', days=10, req=['g_mob'], desc='Ardennes\'ten Sedan\'a ana darbe planı: +5 moral, +20 SG.', effects=[eff('moral', v=5), eff('pp', v=20)]),
  dict(id='g_luft', name='Luftwaffe Genişletmesi', days=14, req=['g_mob'], desc='+1 hava kanadı, +10 avcı, +6 yakın destek teçhizatı.', effects=[eff('air', v=1), eff('eq', item='fighter', v=10), eff('eq', item='cas', v=6)]),
  dict(id='g_art', name='Kuşatma Topçusu (Maginot)', days=12, req=['g_mob'], desc='+12 topçu teçhizatı, Topçu araştırması +1.', effects=[eff('eq', item='art', v=12), eff('tech', branch='art', v=1)]),
  dict(id='g_mot', name='Motorizasyon', days=12, req=['g_panzer'], desc='Piyade araştırması +1, +40 bin insan gücü.', effects=[eff('tech', branch='inf', v=1), eff('manpower', v=40)]),
  dict(id='g_doc', name='Blitzkrieg Doktrini', days=15, req=['g_panzer'], desc='Doktrin +1, +5 moral.', effects=[eff('tech', branch='doc', v=1), eff('moral', v=5)]),
  dict(id='g_ss', name='SS-Verfügungstruppe Genişlemesi', days=12, req=['g_mob'], desc='SS motorlu tümeni eğitilebilir, +30 bin insan gücü.', effects=[eff('unlock', tpl='ss_vt'), eff('manpower', v=30)]),
 ],
}
json.dump(focus, open(D / 'focus_tree.json', 'w'), ensure_ascii=False, indent=1)
res = json.load(open(ROOT / 'data' / 'iberia' / 'research.json'))
res['arm']['desc'] = 'Seviye başına +%5 saldırı (zırh sınıfına ek +%5)'
json.dump(res, open(D / 'research.json', 'w'), ensure_ascii=False, indent=1)
json.dump(dict(regions={}, links=[]), open(D / 'sea_links.json', 'w'))
print('tamam', [p.name for p in sorted(D.glob('*.json'))])
