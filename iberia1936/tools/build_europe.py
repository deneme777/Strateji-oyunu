# Avrupa senaryosu: kiyi ve ulke sinirlari ulke haritasindan; il/eyalet/sehir/arazi/nehir ozgun uretilir.
import json,sys,numpy as np,cv2,math,collections
from PIL import Image,ImageDraw
from scipy import ndimage as ndi
from scipy.spatial import cKDTree
from scipy.cluster.vq import kmeans2
rng=np.random.default_rng(1939); S=2.8
A=np.array([(-5.35,36.13,286,624),(-9.5,38.78,247,585),(-4.77,48.36,301,443),(-5.7,50.06,286,404),(25.8,71.17,675,20),(10.6,57.74,500,281),(15.1,36.7,545,616),(26.3,35.2,703,637),(34.25,27.73,770,740),(43.35,12.65,888,950),(56.35,26.35,1045,759),(33.8,44.4,763,492),(-24.5,65.5,60,105)])
cx=np.polyfit(A[:,0],A[:,2]*1.2755-40,1); cy=np.polyfit(A[:,1],A[:,3]*1.2755,3)
def px(lon,lat): return float(np.polyval(cx,lon)*S), float(np.polyval(cy,lat)*S)
lats=np.linspace(5,75,3000); ys=np.polyval(cy,lats)*S
def ll(x,y): return (x/S-cx[1])/cx[0], float(np.interp(y,ys[::-1],lats[::-1]))
CN={'ISL':'İzlanda','IRL':'İrlanda','GBR':'Britanya','NOR':'Norveç','SWE':'İsveç','FIN':'Finlandiya','EST':'Estonya','LAT':'Letonya','LIT':'Litvanya','POL':'Polonya','GER':'Almanya','DEN':'Danimarka','NED':'Hollanda','BEL':'Belçika','LUX':'Lüksemburg','FRA':'Fransa','SUI':'İsviçre','AUT':'Avusturya','CZE':'Çekoslovakya','HUN':'Macaristan','ROU':'Romanya','YUG':'Yugoslavya','BUL':'Bulgaristan','GRE':'Yunanistan','ALB':'Arnavutluk','ITA':'İtalya','SPA':'İspanya','POR':'Portekiz','SOV':'Sovyetler','TUR':'Türkiye','SYR':'Suriye','PAL':'Filistin','JOR':'Ürdün','IRQ':'Irak','PER':'İran','SAU':'Suudi Arabistan','YEM':'Yemen','OMA':'Umman','EGY':'Mısır','LBY':'Libya','TUN':'Tunus','ALG':'Cezayir','MOR':'Fas','AFG':'Afganistan','AFR':'Fransız Afrikası'}
SEEDS="ISL -19 65;IRL -8 53;GBR -1.5 52.5;GBR -4 56.8;GBR -6.7 54.7;NOR 9 61;SWE 15 62;FIN 26 63;EST 25.8 58.8;LAT 25 56.9;LIT 24 55.4;POL 20 52;GER 10 51;GER 21 54.2;DEN 9 56;DEN 11.8 55.5;NED 5.6 52.2;BEL 4.6 50.7;FRA 2.5 47;FRA 9.1 42.1;SUI 8 46.8;AUT 14 47.4;CZE 16 49.6;HUN 19 47;ROU 25 46;YUG 19 44;BUL 25 42.7;GRE 22 39.5;GRE 25 35.2;ALB 20 41;ITA 12 43;ITA 14.3 37.6;ITA 9 40;SPA -4 40;POR -8 39.7;SOV 40 56;SOV 50 50;TUR 33 39;TUR 27.3 41.4;SYR 38 35;PAL 34.9 31.5;JOR 37 31;IRQ 44 33;PER 54 32;SAU 45 23;YEM 45 15.5;OMA 57 21;EGY 29 26;LBY 17 27;AFR 3 30;AFG 62.5 33;AFR 8 17;AFR -2 18;AFR -11 20;AFR 19 16;AFR 30 16;AFR 39 9"
CITY="""Reykjavik ISL -21.9 64.1 3;Dublin IRL -6.3 53.3 3;Cork IRL -8.5 51.9 1;Londra GBR -0.1 51.5 3;Birmingham GBR -1.9 52.5 2;Manchester GBR -2.2 53.5 2;Glasgow GBR -4.2 55.8 2;Plymouth GBR -4.1 50.4 1;Belfast GBR -5.9 54.6 1;Oslo NOR 10.7 59.9 3;Bergen NOR 5.4 60.4 1;Trondheim NOR 10.4 63.4 1;Narvik NOR 17.4 68.4 1;Stockholm SWE 18 59.3 3;Göteborg SWE 12 57.7 2;Lulea SWE 22 65.6 0;Helsinki FIN 25 60.2 3;Oulu FIN 25.5 65 0;Viipuri FIN 28.7 60.7 1;Tallinn EST 24.7 59.4 3;Riga LAT 24.1 56.9 3;Kaunas LIT 23.9 54.9 3;Varşova POL 21 52.2 3;Poznan POL 16.9 52.4 2;Lodz POL 19.5 51.8 2;Krakow POL 19.9 50.1 2;Lwow POL 24 49.8 2;Wilno POL 25.3 54.7 1;Brest POL 23.7 52.1 1;Bialystok POL 23.2 53.1 1;Bydgoszcz POL 18 53.1 1;Berlin GER 13.4 52.5 3;Hamburg GER 10 53.5 2;Köln GER 7 50.9 2;Frankfurt GER 8.7 50.1 2;Münih GER 11.6 48.1 2;Stuttgart GER 9.2 48.8 1;Breslau GER 17 51.1 2;Stettin GER 14.6 53.4 1;Oppeln GER 17.9 50.7 1;Königsberg GER 20.5 54.7 2;Leipzig GER 12.4 51.3 1;Hannover GER 9.7 52.4 1;Kopenhag DEN 12.5 55.7 3;Aarhus DEN 10.2 56.2 1;Amsterdam NED 4.9 52.4 3;Rotterdam NED 4.5 51.9 2;Brüksel BEL 4.35 50.85 3;Anvers BEL 4.4 51.2 2;Liege BEL 5.6 50.6 1;Lüksemburg LUX 6.1 49.6 3;Paris FRA 2.35 48.85 3;Lille FRA 3.05 50.6 2;Calais FRA 1.85 50.9 1;Amiens FRA 2.3 49.9 1;Reims FRA 4 49.25 1;Metz FRA 6.2 49.1 1;Nancy FRA 6.2 48.7 1;Strasbourg FRA 7.6 48.6 2;Dijon FRA 5 47.3 1;Lyon FRA 4.8 45.75 2;Marsilya FRA 5.4 43.4 2;Toulouse FRA 1.4 43.6 1;Bordeaux FRA -0.6 44.8 1;Nantes FRA -1.55 47.2 1;Brest-Fr FRA -4.4 48.4 1;Cherbourg FRA -1.6 49.6 1;Bern SUI 7.45 46.95 3;Zürih SUI 8.5 47.4 1;Viyana AUT 16.4 48.2 3;Innsbruck AUT 11.4 47.3 0;Prag CZE 14.4 50.1 3;Brno CZE 16.6 49.2 1;Bratislava CZE 17.2 48.2 1;Budapeşte HUN 19 47.5 3;Debrecen HUN 21.6 47.5 1;Bükreş ROU 26.1 44.4 3;Cluj ROU 23.6 46.8 1;Kişinev ROU 28.8 47 1;Belgrad YUG 20.5 44.8 3;Zagreb YUG 16 45.8 2;Saraybosna YUG 18.4 43.85 1;Üsküp YUG 21.4 42 1;Sofya BUL 23.3 42.7 3;Atina GRE 23.7 38 3;Selanik GRE 22.9 40.6 2;Tiran ALB 19.8 41.3 3;Roma ITA 12.5 41.9 3;Milano ITA 9.2 45.5 2;Venedik ITA 12.3 45.45 1;Napoli ITA 14.3 40.85 2;Palermo ITA 13.4 38.1 1;Madrid SPA -3.7 40.4 3;Barselona SPA 2.15 41.4 2;Valencia SPA -0.4 39.5 1;Sevilla SPA -6 37.4 1;Bilbao SPA -2.9 43.25 1;Lizbon POR -9.1 38.75 3;Porto POR -8.6 41.15 1;Moskova SOV 37.6 55.75 3;Leningrad SOV 30.3 59.9 2;Minsk SOV 27.6 53.9 2;Kiev SOV 30.5 50.45 2;Odessa SOV 30.7 46.5 1;Harkov SOV 36.25 50 2;Stalingrad SOV 44.5 48.7 2;Rostov SOV 39.7 47.2 1;Smolensk SOV 32 54.8 1;Murmansk SOV 33.1 68.95 1;Arhangelsk SOV 40.5 64.5 1;Kazan SOV 49 55.8 1;Bakü SOV 49.8 40.4 2;Tiflis SOV 44.8 41.7 1;Sivastopol SOV 33.5 44.65 1;Ankara TUR 32.85 39.9 3;İstanbul TUR 28.95 41.05 2;İzmir TUR 27.15 38.45 2;Adana TUR 35.3 37 1;Erzurum TUR 41.3 39.9 1;Trabzon TUR 39.7 40.95 0;Şam SYR 36.3 33.5 3;Halep SYR 37.15 36.2 1;Kudüs PAL 35.2 31.8 2;Amman JOR 35.9 31.95 1;Bağdat IRQ 44.4 33.3 3;Basra IRQ 47.8 30.5 1;Musul IRQ 43.1 36.3 1;Tahran PER 51.4 35.7 3;Tebriz PER 46.3 38.1 1;İsfahan PER 51.7 32.65 1;Meşhed PER 59.6 36.3 1;Şiraz PER 52.5 29.6 1;Riyad SAU 46.7 24.7 3;Mekke SAU 39.8 21.4 2;Medine SAU 39.6 24.5 1;Sana YEM 44.2 15.35 3;Aden YEM 45 12.8 1;Maskat OMA 58.5 23.6 3;Kahire EGY 31.25 30.05 3;İskenderiye EGY 29.9 31.2 2;Asvan EGY 32.9 24.1 0;Trablus LBY 13.2 32.9 2;Bingazi LBY 20.1 32.1 1;Tobruk LBY 23.95 32.05 1;Tunus AFR 10.2 36.8 3;Cezayir AFR 3 36.75 3;Oran AFR -0.6 35.7 1;Rabat AFR -6.85 34 3;Marakeş AFR -8 31.6 1;Kabil AFG 62.2 34.35 1;Hartum AFR 32.5 15.6 2"""
TERR=[('desert',8,23,45,8),('desert',47,22,10,8),('desert',40,32,4,3),('desert',56,33,5,3),('desert',58,42,6,4),('marsh',27.5,52,3,.9),('mountain',10,46.6,5,1.1),('mountain',.5,42.7,2.5,.6),('mountain',24,47,3.5,1.4),('mountain',44,42.8,5,.9),('mountain',12,64,3,5),('mountain',13.6,42.3,1.2,2),('mountain',18.5,43.3,2.5,1.5),('mountain',34,37.2,6,.9),('mountain',42,39,4,1.6),('mountain',49,32.5,4,3),('mountain',52,36.2,4,.7),('mountain',-3,32.6,8,1.3),('mountain',41.5,19.5,1.8,4),('mountain',44,15.5,2,2),('mountain',21.8,39.8,1.5,2.5),('hills',-4,40,4,2.5),('hills',3,45,2.5,1.5),('hills',10,50.5,3,1.2),('hills',-4.5,57,1.8,1.6),('hills',33,39,7,2.5),('hills',24,42.5,4,1),('forest',26,63,10,4),('forest',42,59,20,4),('forest',28,54.5,5,1.8),('forest',5.5,50,1,.5),('forest',16,62,4,3),('forest',13,49,2,1)]
RIVERS="8.5 47.6,7.6 47.6,8 49,7 50.9,6 51.8,4.2 51.9;9.5 48,13.4 48.6,16.4 48.2,19 47.8,19 45.5,20.5 44.8,22.5 44.6,24 43.7,27 44,29.6 45.2;19 49.7,20 50.1,21.8 50.6,21 52.2,18.6 53,18.9 54.3;18.3 49.9,17 51.1,15 52.1,14.4 53.4;14.4 50.1,13.7 51,11.6 52.1,10 53.5,9 53.9;4.5 47.6,2.35 48.85,1 49.4,.2 49.45;4 45.5,3 47,1.9 47.9,.7 47.4,-2.1 47.3;6.1 46.2,4.8 45.75,4.6 43.6;7.5 44.7,9.7 45.1,12.4 44.95;-2.9 42.7,-.9 41.65,.8 40.7;-3 40,-6 39.6,-9.1 38.7;32 55,30.5 50.5,35 48.5,33 46.6,32 46.5;38.5 54,39.2 51.7,43.5 49.3,39.7 47.2;36 57,44 56.3,49 55.8,49.5 53,44.5 48.7,48 46.3;24 49,27.5 48.3,30.3 46.4;32.9 24,32.6 26,31 28,31.25 30,30.4 31.4;38 37.5,43.1 36.3,44.4 33.3,47.8 30.5;38.5 37,40 35,44 33,47.8 30.5,49 30;5.3 48,5.6 50.6,5.1 51.8;23.9 54.9,21.3 55.3;30 55.8,26 55.9,24.1 56.9"
C=np.array(Image.open(sys.argv[1]).convert('RGB').crop((2390,0,3790,1240))).astype(int)
sea=(C[...,2]-C[...,0])>50; white=(C.min(2)>200)
lab0,_=ndi.label(white); near=ndi.distance_transform_edt(~white,return_indices=True)[1]
codes=list(CN); comp={}
def nearest(x,y):
    x=min(max(int(x),0),1399); y=min(max(int(y),0),1239); return near[0,y,x],near[1,y,x]
seeds=[s.split() for s in SEEDS.split(';')]
for c,lo,la in seeds:
    x,y=px(float(lo),float(la)); comp.setdefault(lab0[nearest(x/S,y/S)],c)
x,y=(int(v/S) for v in px(6.1,49.8)); sz=np.bincount(lab0.ravel())
lux=sorted((k for k in np.unique(lab0[y-25:y+25,x-25:x+25]) if k and 30<sz[k]<900),key=lambda k:sz[k])
if lux: comp[lux[-1]]='LUX'
seeded=np.isin(lab0,list(comp)); i2=ndi.distance_transform_edt(~seeded,return_indices=True)[1]
lut=np.zeros(lab0.max()+1,np.uint8)
for k,pos in enumerate(ndi.find_objects(lab0),1):
    yy,xx=np.nonzero(lab0[pos]==k); y,x=yy[0]+pos[0].start,xx[0]+pos[1].start
    c=comp.get(k) or comp[lab0[i2[0,y,x],i2[1,y,x]]]; lut[k]=codes.index(c)+1
base=lut[lab0][near[0],near[1]]; base[sea]=0
Cu=cv2.medianBlur(cv2.resize(base,None,fx=S,fy=S,interpolation=cv2.INTER_NEAREST),7); H,W=Cu.shape
noise=lambda:cv2.resize(rng.standard_normal((H//30,W//30)).astype(np.float32),(W,H),interpolation=cv2.INTER_CUBIC)*7
nx,ny=noise(),noise()
pix={}; trees={}
for k in range(1,len(codes)+1):
    p=np.argwhere(Cu==k)
    if len(p): pix[codes[k-1]]=p; trees[codes[k-1]]=cKDTree(p[::3])
cities=[]
for s in CITY.split(';'):
    n,c,lo,la,r=s.split(); x,y=px(float(lo),float(la))
    if c in pix:
        q=pix[c][::3][trees[c].query((y,x))[1]]; cities.append((n.replace('Brest-Fr','Brest (FR)'),c,int(q[1]),int(q[0]),int(r)))
Ks,KX,KY=1.17,-688,32   # eski ulke koordinati -> MapChart il haritasi
def pxN(lo,la): x,y=px(lo,la); return Ks*x+KX, Ks*y+KY
def llN(x,y): return ll((x-KX)/Ks,(y-KY)/Ks)
def radius(x,y):
    lo,la=llN(x,y); return 52 if -11<lo<30 and 36<la<56 else 88
def load(f,T=None):
    a=np.array(Image.open(f).convert('RGB')).astype(np.int16)
    if T: a=cv2.warpAffine(a,np.float32([[T[0],0,T[1]],[0,T[0],T[2]]]),(3982,4124),flags=cv2.INTER_NEAREST,borderValue=(203,229,253))
    a=a[:4096]   # mobil doku siniri
    land=np.abs(a-240).max(2)<=8
    seac=(np.abs(a[...,0]-203)<14)&(np.abs(a[...,1]-229)<14)&(a[...,2]>244)
    l=ndi.label(land)[0]; l[np.bincount(l.ravel())[l]<60]=0
    dist,ind=ndi.distance_transform_edt(l==0,return_indices=True)
    fill=(l==0)&~seac&(dist<=4); l[fill]=l[ind[0],ind[1]][fill]
    return l
lab=load('tools/src/europe_provinces.png')
def compact(a):
    u=np.unique(a); r=np.zeros(u.max()+1,np.int32); r[u]=np.arange(len(u)); return r[a]
lab=compact(lab); N=int(lab.max()); H,W=lab.shape
Cn=cv2.warpAffine(Cu,np.float32([[Ks,0,KX],[0,Ks,KY]]),(W,H),flags=cv2.INTER_NEAREST)
def majority(a,b):
    m=(a>0)&(b>0); k,v=np.unique(a[m].astype(np.int64)*100000+b[m],return_counts=True)
    best={}
    for kk,vv in zip(k,v):
        i,j=divmod(int(kk),100000)
        if i not in best or vv>best[i][1]: best[i]=(j,vv)
    return {i:j for i,(j,_) in best.items()}
cmaj=majority(lab,Cn)
ind=ndi.distance_transform_edt(Cn==0,return_indices=True)[1]; cfull=majority(lab,Cn[ind[0],ind[1]])
pcty={i:codes[cmaj.get(i,cfull.get(i))-1] for i in range(1,N+1)}
by=collections.defaultdict(list)
yy,xx=np.nonzero(lab[::3,::3])
for y,x in zip(yy*3,xx*3): by[pcty[int(lab[y,x])]].append((y,x))
kd={c:cKDTree(v) for c,v in by.items()}; moved=[]
for nm,c,x,y,rk in cities:
    X,Y=Ks*x+KX,Ks*y+KY
    if c in kd and 0<=X<W and 0<=Y<H:
        d,k=kd[c].query((Y,X))
        if d<45: q=by[c][k]; moved.append((nm,c,int(q[1]),int(q[0]),rk))
cities=moved
pairs=collections.Counter(); coast=set()
for a,b in ((lab[:,:-1],lab[:,1:]),(lab[:-1],lab[1:])):
    m=a!=b
    k,v=np.unique(np.minimum(a[m],b[m]).astype(np.int64)*100000+np.maximum(a[m],b[m]),return_counts=True)
    for kk,vv in zip(k,v):
        i,j=divmod(int(kk),100000)
        if i==0: coast.add(j)
        elif vv>=4: pairs[(i,j)]+=int(vv)
adj=collections.defaultdict(set)
for i,j in pairs: adj[i].add(j); adj[j].add(i)
edge=np.zeros((H,W),bool); edge[:,:-1]|=lab[:,:-1]!=lab[:,1:]; edge[:-1]|=lab[:-1]!=lab[1:]
pos=ndi.maximum_position(ndi.distance_transform_edt(~edge),lab,range(1,N+1))
pt={i+1:(int(p[1]),int(p[0])) for i,p in enumerate(pos)}
area=np.bincount(lab.ravel()); ctry=dict(pcty)
pc={}
for nm,c,x,y,rk in cities:
    i=int(lab[y,x])
    if i and (i not in pc or pc[i][1]<rk): pc[i]=(nm,rk); ctry[i]=c
def terr(i):
    lo,la=llN(*pt[i])
    if i in pc and pc[i][1]>=2: return 'urban'
    for want in ('mountain','marsh','desert','hills','forest'):
        for t,a,b,ra,rb in TERR:
            if t==want and ((lo-a)/ra)**2+((la-b)/rb)**2<1: return t
    return 'plains'
T={i:terr(i) for i in pt}
segs=[(np.array(pxN(*map(float,a.split()))),np.array(pxN(*map(float,b.split())))) for line in RIVERS.split(';') for a,b in zip(line.split(','),line.split(',')[1:])]
def cross(a,b,c,d):
    s=lambda p,q,r:np.sign((q[0]-p[0])*(r[1]-p[1])-(q[1]-p[1])*(r[0]-p[0]))
    return s(a,b,c)!=s(a,b,d) and s(c,d,a)!=s(c,d,b)
rv=collections.defaultdict(set)
for i,j in pairs:
    if any(cross(np.array(pt[i]),np.array(pt[j]),c,d) for c,d in segs): rv[i].add(j); rv[j].add(i)
def nearcity(i):
    l=[(math.dist(pt[i],(x,y)),nm) for nm,c,x,y,_ in cities if c==ctry[i]]
    return min(l)[1] if l else CN[ctry[i]]
smaj=majority(lab,load('tools/src/europe_states.png',(1.026,-100,-12)))
grp=collections.defaultdict(list)
for i in pt: grp[(ctry[i],smaj.get(i,0))].append(i)
states=[]; st_of={}; used=set()
for (c,_),m in grp.items():
    cs=sorted((i for i in m if i in pc),key=lambda i:-pc[i][1])
    center=cs[0] if cs else m[len(m)//2]; nm=pc[center][0] if cs else nearcity(center); base_nm=nm; k=1
    while nm in used: k+=1; nm=f'{base_nm} {k}'
    used.add(nm); sid=f'{c.lower()}_{len(states)}'
    civ=(1 if len(m)>2 else 0)+sum(pc[i][1] for i in cs); mil=sum(1 for i in cs if pc[i][1]>=2)
    for i in m: st_of[i]=sid
    states.append(dict(id=sid,name=nm+' Bölgesi',country=c,provinces=m,center=center,slots=civ+mil+2,civ=civ,mil=mil,infra=3,climate='atlantic',res={},cities=[pc[i][0] for i in cs]))
side={}
for i in pt:
    c=ctry[i]; s='OUT'
    if c in ('FRA','GBR','POL'): s='REP'
    elif c in ('GER','AUT') or (c=='CZE' and llN(*pt[i])[0]<17): s='NAC'
    elif c in ('BEL','NED','LUX','DEN'): s='POR'
    side[i]=s
seen=collections.Counter(); provs=[]
for i in range(1,N+1):
    c=ctry[i]; nm=pc[i][0] if i in pc else nearcity(i)+' Kırsalı'; seen[nm]+=1
    if seen[nm]>1: nm=f'{nm} {seen[nm]}'
    foe={'FRA':('GER',4),'GER':('FRA',2),'FIN':('SOV',3)}.get(c)
    provs.append(dict(id=i,name=nm,state=st_of[i],country=c,blocked=side[i] in ('OUT','POR'),label=list(pt[i]),area=int(area[i]),terrain=T[i],
        infra=1 if T[i]=='desert' else (3 if radius(*pt[i])==52 else 2),bunk=foe[1] if foe and any(ctry[j]==foe[0] for j in adj[i]) else 0,
        neighbors=sorted(adj[i]),rivers=sorted(rv[i]),city=dict(name=pc[i][0],rank=pc[i][1]) if i in pc else None,coastal=i in coast,
        climate='atlantic',res={},port=bool(i in coast and i in pc)))
D='data/europe/'; M='assets/maps/europe/'
import os; os.makedirs(D,exist_ok=True); os.makedirs(M,exist_ok=True)
def dump(f,o): json.dump(o,open(D+f+'.json','w'),ensure_ascii=False)
def west(f): return json.load(open(f'data/west/{f}.json'))
dump('provinces',dict(map_w=W,map_h=H,provinces=provs)); dump('states',states); dump('sea_links',dict(regions={},links=[]))
dump('start_control',{str(i):side[i] for i in side})
for f in ('research','focus_tree'): dump(f,west(f))
dump('events',type(west('events'))())
b=west('balance'); b['start_date']='1939-08-25T00:00:00'; b['end_date']='1942-01-01T00:00:00'; dump('balance',b)
t=west('templates'); t['pol_inf']=dict(t['fra_res'],name='Polonya Piyade Tümeni'); t['uk_inf']=dict(t['bef_inf'],name='İngiliz Piyade Tümeni'); dump('templates',t)
cid={nm:int(lab[y,x]) for nm,c,x,y,rk in cities}
sc=west('scenario'); sc['sides']['REP'].update(name='Müttefikler',capital=cid['Paris']); sc['sides']['NAC']['capital']=cid['Berlin']
gen={s:[g['id'] for g in sc['generals'] if g['side']==s] for s in ('REP','NAC')}
AR={'p1':('NAC','Güney Ordu Grubu'),'p2':('NAC','Kuzey Ordu Grubu'),'p3':('NAC','Batı Duvarı'),'p4':('NAC','İhtiyat'),'a1':('REP','Maginot Ordusu'),'a2':('REP','Kuzeydoğu Ordusu'),'a3':('REP','Fransız İhtiyatı'),'a4':('REP','Polonya Ordusu')}
sc['armies']=[dict(key=k,side=s,name=nm,general=gen[s][n%len(gen[s])]) for n,(k,(s,nm)) in enumerate(AR.items())]
U="p1 ger_inf Breslau 8;p1 ger_inf Oppeln 6;p1 panzer Breslau 3;p1 ger_inf Viyana 5;p2 ger_inf Stettin 7;p2 panzer Stettin 2;p2 ger_inf Königsberg 5;p2 ger_mot Königsberg 2;p3 ger_inf2 Köln 6;p3 ger_inf2 Frankfurt 7;p3 ger_inf2 Stuttgart 5;p4 ger_inf Berlin 6;p4 panzer Leipzig 2;a1 fra_fort Strasbourg 7;a1 fra_fort Metz 7;a1 fra_inf Nancy 5;a2 fra_inf Lille 9;a2 fra_mot Reims 3;a2 dlm Amiens 2;a2 uk_inf Calais 5;a3 fra_inf Lyon 5;a3 fra_res Paris 6;a3 fra_res Dijon 4;a4 pol_inf Poznan 7;a4 pol_inf Lodz 8;a4 pol_inf Krakow 7;a4 pol_inf Varşova 6;a4 pol_inf Bydgoszcz 4;a4 pol_inf Bialystok 3"
sc['units']=[dict(side=AR[a][0],tpl=tp,prov=cid[c],city=c,n=round(int(k)*1.8),army=a,tags=[]) for a,tp,c,k in (s.split() for s in U.split(';'))]
dump('scenario',sc)
def pastel(c): h=codes.index(c)*0.61803%1; import colorsys; return [round(v,2) for v in colorsys.hsv_to_rgb(h,.28,.82)]
m=west('meta')
nb=m['neutrals'][0]
m.update(id='europe',title='Avrupa 1939',seed=1939,decisions=[],attack_date='1939-09-01',start_city='Berlin',war_name='Avrupa 1939',end_text='1 Ocak 1942',help_extra='',
  intro='Ağustos 1939: Almanya Polonya’ya göz dikmiş durumda; Fransa ve Britanya garanti verdi. Tarafını seç:',side1_btn='Müttefikler (Paris)',side2_btn='Almanya (Berlin)',
  manpower={'REP':900,'NAC':1300},neutral_colors={c:pastel(c) for c in CN},
  neutrals=[dict(nb,tag=tg,name=CN[tg],army_name=CN[tg]+' Ordusu',units=[dict(city=c,tpl=tp,n=round(k*1.8))]) for tg,c,tp,k in (('BEL','Brüksel','bel_inf',10),('NED','Amsterdam','ned_inf',7),('LUX','Lüksemburg','bel_inf',1),('DEN','Kopenhag','ned_inf',2))],
  countries=[[CN[c],*[int(v) for v in pxN(float(lo),float(la))]] for k,(c,lo,la) in enumerate(seeds) if c not in [s[0] for s in seeds[:k]] and 0<pxN(float(lo),float(la))[0]<W and 0<pxN(float(lo),float(la))[1]<H])
if 'LUX' in pix: m['countries'].append([CN['LUX'],*[int(v) for v in pxN(6.1,49.8)]])
m['neutrals']=[n for n in m['neutrals'] if n['tag'] in pix and n['units'][0]['city'] in cid]
dump('meta',m)
idimg=np.zeros((H,W,3),np.uint8); idimg[...,0]=lab&255; idimg[...,1]=(lab>>8)&255
Image.fromarray(idimg).save(M+'province_id.png',optimize=True)
ht=np.array([0]+[{'mountain':215,'hills':150}.get(T[i],85) for i in pt],np.float32)[lab]
ht=cv2.GaussianBlur(ht,(0,0),14)
rough=sum(cv2.resize(rng.standard_normal((H//s,W//s)).astype(np.float32),(W,H),interpolation=cv2.INTER_CUBIC)*a for s,a in ((40,.5),(14,.35),(6,.2)))
ht=np.clip(ht+rough*np.clip(ht-70,6,150)*.45,0,255)
gy,gx=np.gradient(ht); land=lab>0
bath=np.exp(-ndi.distance_transform_edt(~land)/45)*255
rel=(np.dstack([np.where(land,ht,bath),np.clip(128-gx*22,20,235),np.clip(128-gy*22,20,235),np.full((H,W),255)]).astype(np.uint8)&0xFC)[::2,::2]
Image.fromarray(rel,'RGBA').save(M+'relief.png',optimize=True)
ri=Image.new('RGBA',(W,H),(0,0,0,0)); d=ImageDraw.Draw(ri)
for a,bb in segs:
    k=max(2,int(math.dist(a,bb)/14)); p=[a+(bb-a)*t/k+(rng.normal(0,3.5,2) if 0<t<k else 0) for t in range(k+1)]
    d.line([tuple(q) for q in p],fill=(70,125,180,255),width=4,joint='curve')
ra=np.array(ri); ra[...,3]=np.where(land,ra[...,3],0); Image.fromarray(ra).save(M+'rivers.png',optimize=True)
prev=np.full((H,W,3),(60,95,140),np.uint8); pal=np.array([(0,0,0)]+[[int(v*255) for v in pastel(ctry[i])] for i in pt],np.uint8)
prev[land]=pal[lab][land]; prev[edge&land]=(70,70,70)
for i,(nm,rk) in pc.items():
    if rk>=2: cv2.circle(prev,pt[i],9,(20,20,20),-1)
Image.fromarray(prev).resize((W//3,H//3)).save('/tmp/prev.png')
print('il',N,'eyalet',len(states),'harita',W,H,'eksik sehir',[s.split()[0] for s in CITY.split(';') if s.split()[0] not in cid and s.split()[0]!='Brest-Fr'],'kopuk',sum(1 for i in pt if not adj[i]))
