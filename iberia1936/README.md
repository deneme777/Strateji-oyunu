# Grand Strateji — v0.50 (Godot 4.x, GL Compatibility)
## v0.50 — Fork portları: YZ savaş beyni, ses, "yerinde kal", insan gücü ekonomisi
Kullanıcının sağladığı bağımsız fork (v0.38.3c, farklı YZ yaklaşımı) satır satır analiz edildi; benzersiz ve değerli sistemler bu sürüme uyarlanıp optimize edildi, performans katmanıyla (v0.48) çakışan veya eksik olanlar bilinçli olarak alınmadı. **15/15 test** (13 eski + 2 yeni) ve Türkiye→Irak uçtan uca senaryosu ile doğrulandı; performans v0.48/v0.49 düzeyinde korundu.

**Yapay zekâ (en kritik düzeltme + strateji katmanı):**
- **ORDUSUZ TÜMENLER ARTIK SALDIRIR:** YZ'in eğittiği tümenler `army=-1` ile doğup hiçbir orduya atanmadığı için taarruz planlarına hiç giremiyordu (savunma hatlarında pasa çekiyorlardı). Yeni günlük atama (`_ai_assign_armies`) ordusuz tümenleri en küçük orduya katar; yarma fazında mızrak koluna öncelik verir.
- **"ORAK DARBESİ" FAZ SİSTEMİ (meta.ai_strategy):** Batı 1940'ta Alman YZ'i 4 fazlı plan yürütür: zırhlı kol Sedan → Saint-Quentin/Amiens → Calais/Dunkerque/Lille aşamalarını yarıp koridor açar, kanat orduları (16. Ordu, 12. Ordu, OKH) koridoru **cephede ilerleyen tek bir hatla** tutar, 2. fazda cepler temizlenir, 3. fazda genel taarruz (başkent öncelikli), yarma 60 günde tutmazsa 4. faza düşer. İberya'da Milliyetçiler Badajoz→Toledo→Santander kampanyası yürütür. Kodlanmış Sichelschnitt, senaryonun kendi stratejisi varken devre dışı kalır (iki sürücü itişmez). Fork'taki iki kayıt hatası düzeltildi: kanat hattı kayıtta `strat` bayrağını korur; faz ≥ 3'te hat silinip birlikler serbest kalır (eskiden sonsuza dek bağlı kalıyordu).
- **YORGUNLUK-DİNLENME:** mızrak kolunun ortalama örgüsü %45'in altına düşünce taarruzu kesip dinlenir, %70'e ekicince **güncel cepheden yeniden yol çizer** (6 gündür ilerleme yoksa da yol yenilenir). YZ artık örgüsüz ölüme saldırmaz.
- **HEDEF SOĞUMASI:** başarısız planın hedefleri 10 gün "soğur" — YZ ertesi gün aynı ölü hedefe tekrar tekrar plan kuramaz (eskiden yalnız Sichelschnitt ordusunda 48 saatlik such_cd vardı).
- **ORG TEMELLİ RİSK:** düşman cephesi yıpranmışsa (çıkış kenarındaki savunanların ortalama örgüsü < %60 veya boşsa) YZ hazırlık bonusu dolmadan vurur; "hem az hem yıpranmış" savunmaya kırmızı görüşte bile girer. Sağlam tahkimata (bunk ≥ 2) ve örgüsü yerinde savunana körlemesine saldırmaz.
- **SAVUNAN TAARRUZU:** savunan taraf artık boş bırakılan düşman sınırına (il boş + çevresinde en çok 2 birlik) planlı taarruzla girer; kaybettiğini geri almanın ötesine geçer.
- **SAVUNMA YOĞUNLUĞU YIĞILMAYA TEPKİ VERİR:** il başına ihtiyaç artık `max(yoğunluk, karşındaki düşman yığını × 0.4)`; tahkimatlı iller garnizon ölçüsüyle tutulur. Günlük dengeleme (`_rebalance`) fazlası olan hattan birlik bırakır, boştakiler doluluk oranı en düşük hatta akar (tahkimat ağırlıklı hatlar ihtiyacını asla aşmaz). Mızrak kolu (faz ≤ 1) savunmaya ve tahkimat nöbetine bağlanmaz; koridor illerinde `corridor_min` birlik kalır, nöbet zırhlıyı yemez.
- **EĞİTİM DİSİPLİNİ:** YZ insan gücü tabana (%25) düşmüşse, senaryo eşiği dolmuşsa (`ai_train_cap`: Batı/İberya NAC 8, Avrupa 10) veya 8+ tümen boştaysa yeni tümen eğitmez — insan gücü takviyeye kalır.

**Ekonomi ve emirler:**
- **ORANTILI TAKVİYE:** takviye maliyeti tümenin kurulus maliyetiyle orantılı (eskiden HP başına sabit ~2 adam: pahalı tümenler ucuz tümenlerle aynı bedeli ödüyordu). Stok biterse iyileşme yavaşlar — insangücüne gerçek anlam yüklenir.
- **EĞİTİM İPTALİ + İADE:** İnşa panelinde süren eğitimler artık görünür (kalan gün); İptal teçhizat ve insan gücünü geri verir.
- **KAPİTÜLASYON GANİMETİ:** ülke teslim olduğunda galibin işgalindeki şehirler ganimet verir (şehir rütbesi başına 10 teçhizat).
- **"YERİNDE KAL" EMRİ:** seçili birlikler kendi iline **çift dokunulunca** emirleri iptal olur ve hat/plan bu birlikleri artık oynatmaz; haritada gri **II** rozeti görünür. Yeni emir (hareket/saldırı/destek/hat/taarruz) tutmayı kaldırır.
- **SES SİSTEMİ:** 7 efekt (arayüz tık, panel açılış, ordu seçim, yürüyüş/saldırı emri, hava emri, inşaat bitişi) + 3 parçalık arka plan müziği (Kevin MacLeod, CC BY 3.0 — `assets/audio/music/README_MUZIK.txt`). Havuz 6 çalarlı, pitch titreşimli; dosya yok/bozuksa sessiz atlar (çökmez). Menüden "Ses efektleri" / "Arkaplan müziği" kapatılabilir.
- **DOKUNMATİK PANEL KAYDIRMA:** dikey parmak sürüklemesi panel içeriğini kaydırır (PC'de fare tekerleği aynı).
- **UZAK GÖRÜNÜMDE SAYAÇ GİZLEME:** Avrupa haritasında zum < 0,42 olunca birlik sayaçları gizlenir (harita okunur + çizim maliyeti düşer; İber/Batı buulaşamayacağı için etkilenmez).

**Bilinçli olarak ALINMAYANLAR (nedenleriyle):** üretim hatları paneli (fork'ta saniyede ~3 kartlık UI yeniden kurulum hatası + ekonomiyi baştan dengelemeyi gerektirir), gözlemci modu değişikliği (bende eşdeğeri var), garnizon emirleri UI'sı (~600 satır; savunma hatları bunu kapsıyor), destek-saldırı kısıtlaması (O(n²) tarama — Avrupa ölçeğinde v0.48 katmanını geriletir), fork'un ilkel `future_enemy`'si ve dengesiz sabitleri (k_org 0.055, nehir 0.82, yapı ×10-20 — v0.46 ayarları korundu). Hava paneli görev butonları ve hava üstünlüğü göstergesi zaten mevcut olduğundan alınmadı.

Doğrulama: 15/15 test (yeni: `fork_port.gd` — faz ilerlemesi [0,1,2,3], mızrak planları, koridor 22 il, kanat hattı kaydı, ordu ataması, eğitim kapıları, tut emri, orantılı takviye, iptal iadesi; `turkiye_irak_e2e.gd` — kullanıcı senaryosu birebir). Performans: gerekçe dönemi 184 ms/gün (kullanıcının 5-10 sn'lik takılması v0.48'de çözülmüştü), savaş 289 ms/gün, Batı gozlemci 215 ms/gün, İberya kampanyası 120 günde +88 il; faz/koridor kayıt-yüklemede kalıcı.



HOI4 tarzı, mobil uyumlu grand strateji. Üç senaryo: **İber 1936** (İspanya İç Savaşı, Temmuz 1936 – Nisan 1939), **Batı Cephesi 1940** (Fall Gelb, Nisan – Aralık 1940) ve **Avrupa 1936** (Ocak 1936 – 1945, savaş Eylül 1939'da başlar; Müttefikler ya da Almanya yanında ya da bağımsız bir ülkeyle oynanır). Açılışta senaryo menüsü çıkar; Menü → "Ana menü" ile geri dönülür. Her senaryonun kaydı ayrıdır (`user://save.json` İber, `user://save_west.json` Batı, `user://save_europe.json` Avrupa).

## v0.49 — Oynanış hataları: Boğaz geçişi, barış konferansı listesi, ilhak renkleri
Oyuncu testlerinden beş hata, birebir senaryolar yeniden canlandırılarak kök nedenine inilip düzeltildi (hepsi Godot 4.7 headless koşusuyla doğrulandı):

- **BOĞAZ GEÇİŞİ (Trakya ↔ Anadolu):** İstanbul ilinin komşuları yalnız Batı yakasındaydı — Boğaz'ın doğu yakasına hiç bağlantı yoktu; Trakya fiilen adaydı, birlikler denizi aşamıyordu (Avrupa senaryosunda deniz nakliye hatları da boş). İstanbul ↔ İstanbul Kırsalı 6/9 bağlantıları eklendi (HOI4'teki boğaz geçişi gibi): **İstanbul→Ankara artık 5 adım**. Geçiş İstanbul'u tutan tarafa açıktır; düşman İstanbul'u almadan karşıya geçemez.
- **Barış konferansı listesi (ülke savaşı):** Türkiye–Irak konferansında 27 **Alman** eyaleti listelenip alınabiliyordu. Artık ülke savaşında (loser_tags) yalnız mağlup ülkenin eyaletleri listelenir — doğrulama: konferans listesi {IRQ: 7}.
- **Barış konferansı listesi (ana savaş):** Batı 1940'ta Almanya kazanınca, merkezi hâlâ Fransız ellerinde olan eyaletler listede görünmüyordu → alınsa da o iller Fransa'da kalıyordu. Artık eyalet, **herhangi bir ili** düşman elindeyse ya da ülkesi kapitüle ettiyse listelenir. Doğrulama: 22/22 Fransız eyaleti listeleniyor; hepsi alınınca **0 il** Fransa'da kalıyor.
- **İlhak renkleri (Irak + Benelüks):** Siyasi harita ülke pastelini kontrol durumundan bağımsız gösteriyordu: Türkiye Irak'ı ilhak etse de Irak pasteli, Almanya Benelüks'ü alsa da Belçika pasteli görünüyordu. Yeni kural (HOI4 gibi): tarafın başlangıç toprağı ve tarafa bağlı ülkeler kendi renklerinde; **sonradan alınan yabancı toprak kontrol edenin rengi + asıl sahibin taraması**; barış konferansındaki **İlhak** illeri egemen toprak yapar (tarama kalkar, kalıcı olarak tarafın rengi — kayıt/yüklemede korunur). İşgal taraması da artık her ülke için çizilir (eskiden yalnız meta.neutrals üyeleri). Doğrulama: Irak 34/34 il Türkiye renginde (annex işaretli, kayıtta kalıcı); Belçika 19/19 il Alman renginde.
- **Müttefik ülke görünümü korunur:** Savaşa katılan Belçika/Hollanda (Müttefik yanında) kendi renklerinde kalır, "işgal" görünmez; toprakları Almanlarca işgal edilince Alman rengi + Belçika taraması çıkar.

`country_on_side()` (ülke bu tarafın mı?), `annex_provs` (ilhak kaydı, kayda yazılır) altyapısı eklendi. 13/13 test geçer; performans v0.48 düzeyinde korundu (barışta ~6 gün/sn, savaşta ~3 gün/sn).

## v0.48 — PERFORMANS: Avrupa 1936 oynanabilir hale geldi (22–35× hız)
Oyuncu geri bildirimi: "Türkiye ile Irak'a savaş sebebi oluşturunca oyun 5-10 saniye dönüyor, zamanı ilerletince sürekli takılıyor, oynanamaz." Profil (Godot 4.7 headless, gerçek senaryo): **bir oyun günü 5957 ms** — savaş gerekçesinin 45 günü en yüksek hızda ~80 saniye sürüyordu. Aşağıdaki dört katmanla günde **~170 ms (barış) / ~310 ms (savaş)**: 45 günlük bekleme **7.5 saniye** (6 gün/sn), savaş **3.2 gün/sn**. 13/13 test yeniden geçer; v0.47 geniş-hat mekaniği birebir korunur.

- **Cephe/BFS önbelleği (en büyük kazanım):** `front_enemy`/`bfs_enemy` (4946 il) her plan-önizlemesinde yeniden koşuyordu — YZ'nin tek günlük plan kurulumu ~50 önizleme × ~28 ms ≈ **5-6 saniye**. Sonuç artık (taraf, pre) başına önbellekli (`_snap_front`); teslimiyet savaş-paneli taramaları da ülke→il indeksiyle O(ülke_ili) (40 ülke × 4946 il = 164 ms → 3.4 ms).
- **"Gelecek düşman" haritası:** `future_enemy` il başına 10+ sözlük erişimi yapıyordu (sıcak BFS 33 ms, cephe 17 ms). Taraf başına bir kez kurulan `PackedByteArray` (etiket+ctrl sınıfı memo'lu kurulum 2.3 ms) + sıcak döngülerde satır-içi kontrol + `blocked`/`country` için yüklemede kurulan diziler: soğuk cephe+BFS **53 ms → 16.8 ms**.
- **Bayatlık sınırı:** savaşta her ele geçirme önbelleği tamamen düşürüyordu (günde 10-24 kez yeniden kurulum). Ele geçirmeler artık en fazla **3 oyun saati** bayatlıkla sınırlı; savaş ilanı / barış / ülke değiştirme / kayıt yükleme gibi yapısal değişimler `hard_invalidate_front` ile anında düşürür (duraklatılmış oyunda plan çizimi doğru kalır).
- **Palet disiplini:** `_daily` ve 6 saatlik cep kontrolü koşulsuz `colors_changed` yayınlıyordu; 4946 illik palet yeniden yapımı günde 4-5 kez (en yüksek hızda saniyede 20+) koşuyordu. Siyasi/arazi modunda palet yalnızca gerçek ctrl/cep değişiminde yeniden yapılır (`_palette_dirty`); ikmal/hava modları günlük tazeliğini korur.
- **YZ plan bakımı ucuzladı:** pasif planlar günde bir, bekleyen planlar ctrl değişimi ya da 12 saatte bir tazelenir (aktif taarruz her tick); `order_tick`'in çıkış-ili yük sayımı çağrı başına bir kez önhesaplanır. Kayıp sayacı/günlük gibi kalıcı maliyetler korunur.

Ölçüm öncesi → sonrası (aynı senaryo, aynı makine): oyun günü 5957 → 170 ms (barış) / 285 ms/saat → savaş günü ~310 ms; `ai_plan` 836 → 47 ms; cephe+BFS soğuk 53 → 17 ms; 40-ülke teslimiyet taraması 164 → 3.4 ms; adım/sn 5 → **145** (barış) ve 4 → **78** (savaş).

## v0.47 — Geniş taarruz hattı: ordu artık hattın TÜM genişliğinden ilerler (HOI4 "offensive line")
Oyuncu geri bildirimi: "ordu tek çizgi halinde ilerliyor, arada boşluklar kalıyor; oysa HOI4 gibi geniş hat çizilince tüm ordu en geniş hattan ağır ağır ilerlesin." HOI4 wiki (Battle plan) davranışı bu: birlikler ofansif hattın tüm genişliğine eşit yayılır ve cephe bir duvar gibi birlikte kayar. Kök nedenler ve düzeltmeler (`offense.gd › order_tick`):

- **ADİL PAY:** her kenar iline en fazla `saldiran sayısı / kenar sayısı` birlik saldırır (üst sınır tarz yığını). Eski kod yığın sınırına (8/10/14) kadar birimin komşusu olan TEK kenara yığılıyordu: 30 birliklik ordu 7 il genişliğinde hatta yalnız 1 kenara saldırıyor, cephenin %86'sı boş kalıyordu. Hat genişken pay incedir (geniş-hat taarruzu), cephe daralınca pay otomatik koyulaşır (dar koridor taarruzunun eski davranışı geri döner) — A/B ölçümü: eski kod %14 kapsamaya düşüp 10 birliği tek hedefe yığılıyor; yeni kod %100 kapsamayı tutuyor.
- **KAPSAMA GÜDÜMLÜ KONUMLANMA:** komşusu dolan birim artık "launch'ta sırasını bekliyor" deyip donmuyor; kapsanmayan kenar iline en uygun çıkış iline yürür ve hat boyunca yeniden konumlanır. Ordu sınırın tamamına yayılır — 14 sınır birliği + 16 arkadaki birlikle kurulan karışık ordunun konumu eski kodda 8-9 ilde kalırken yeni kodda 12-14 ile yayılıyor.
- **KALICI SEKTÖR ATAMASI (`assign`):** yola çıkan birlikler kenar yükü sayımına artık dahildir (rezervasyon tick'ler arasında korunur, kayda yazılır). Eskiden yoldakiler sayılmadığı için arkadaki her tick aynı "en iyi" kenara yollanıp ordu tek ayağa funnelliyordu.
- **TAKVİYE KİLİDİ DÜZELTİLDİ:** birimin kendi sektör rezervasyonu artık kendisini saldırıdan engellemiyor — org'ı bitip çekilen birlik toparlanınca kendi hedefine dönebiliyor (eski kod takviye akışını kesiyordu).
- **İkmal ölümü kapanı:** 12+ birliğin yığıldığı ilde org'suz kalan birlik artık konum değiştirebilir (ölüm ilinden kaçar; sağlıklı ilde yerinde dinlenir).
- **Doğrulama:** yenilebilir cephede geniş hatlı taarruz hedef kuşağın TAMAMINI (12/12 il: Metz–Mulhouse sınır bandı) 4 günde duvar gibi aldı ve plan tamamlandı; tam güçlü Maginot karşısında %100 kapsamayla gerçekçi sonuçsuzluk (HOI4 paritesi). 13/13 test Godot 4.7 headless ile geçti; iberia_smoke artık daha güçlü YZ taarruzlarını yansıtır (en büyük ordu seçer, ordu savaşta imha olursa emrin onunla gitmesi doğru davranış sayılır).

## v0.46.15 — Ülke savaşları oynanabilir oldu (Türkiye ↔ Irak oynanış testiyle doğrulandı)
Bu sürümün tüm bulguları **baştan sona gerçek bir oynanışla** ortaya çıktı: Avrupa 1936'da Türkiye seçildi, Irak üzerine savaş gerekçesi hazırlandı, savaş ilan edildi ve ülke işgal edilip ilhak edildi (aynı akış Suriye ile de yinelendi). Testin ilk koşusunda ülke-savaşı sistemi hiç çalışmıyordu:

- **Savaş ilan edilen ülke İLAN GÜNÜ kapitüle oluyordu (KRİTİK).** Ülkenin illeri savaşa girdiği tarafa geçerken teslimiyet ölçümü bunu "%100 işgal" sanıyordu: Türkiye Irak'a savaş açar açmaz "Irak kapitüle oldu" diye konferans açılıyor, kazanan hiç savaşmamış **Almanya** ilan ediliyor, imzalanan ilhak Türkiye'ye değil Almanya'ya uygulanıyordu. Artık diplomasİye ülkenin `war_side` (savaşa girdiği taraf) kaydediliyor; o tarafın kontrolündeki iller "eldekı/vatan" sayılır, işgal yalnız karşı tarafın kontrolüyle ölçülür. Doğrulama: ilan günü teslimiyet %0; kazanan = işgal eden taraf.
- **Ülke barışı ana savaşı bitirmiyordu → bitiriyordu (tam tersi düzeltildi).** Irak'la barış imzalarken BÜTÜN dünyanın savaşı ("Almanya ile ana savaş" dahil) sona eriyordu. Artık ülke savaşının barışı yalnız o ülkenin diplomatik durumunu sıfırlar; ana savaş akar.
- **Barış puanı ülke savaşında savaşılan ülkeden hesaplanır.** Eskiden kazanan tarafın haritadaki TÜM "işgalleri" puana sayılıyordu — hiç savaşmamış Almanya Irak savaşından 439 puanla çıkıyordu. Artık puan yalnız savaşılan ülkenin işgal edilen illerinden ve onun teslimiyetinden gelir.
- **Ülke savaşı sonrası erken saldırı açığı kapandı.** Irak savaşı "savaş başladı" bayrağını set ediyordu ve v0.46.14'ün ana-savaş kapısı yüzünden Türkiye 1937'de Almanya'ya yürüyebiliyordu. Yeni `main_war_active()`: ana taraf toprakları yalnız ana savaş tarihinden (attack_date) sonra açılır; ülke savaşları açmaz. Doğrulandı: 1937'de Almanya kapalı, Eylül 1939'da (YZ Belçika/Hollanda'ya savaş açınca) açık.
- **Ülke savaşı sonrası oyun donması düzeltildi.** Kapitülasyon bildirimi "SAVAŞ BİTTİ" panelini açıp oyunu durduruyordu; panel artık yalnız gerçek oyun sonunda açılır, ülke savaşlarından sonra oyun akar (barış konferansı paneli zaten açılır).

**Oynanış doğrulaması (gerçek kurallarla, sim seviyesinde):** Türkiye 15 tümenle başladı (generaller: Fevzi Çakmak, İsmet İnönü, Kazım Karabekir; TÜRKİYE odak ağacı yüklü, Montrö tamamlandı) → 45 günde Irak gerekçesi hazırlandı → Musul sınırından taarruz → **12 günde Irak %75 teslimiyetle kapitüle** → 439 yerine ülkeye özgü puanla 7 eyaletin TAMAMI talep edildi ve ilhak edildi (34/34 il) → kayıt/yükleme ilhakı korudu. Suriye varyantı: ilan günü teslimiyet %0, 17 günde 29/29 il, 5/5 eyalet ilhak. Coğrafi kural da doğrulandı: Türkiye'den Almanya'ya kara yolu Balkanlar (Bulgaristan/Yugoslavya) tarafsız-bloke olduğu kapalıdır; bu ülkelerle savaş açılarak açılır (HOI4 davranışı).
**Not:** "Ülkeyle başla" Türkiye'yi REP tarafına kurar; o ana dek Müttefiklerin (Fransa/Britanya/Polonya) senaryo orduları kaldırılır ve toprakları bağımsız renklerine döner — Türkiye, Almanya'ya karşı tek başına savaşan taraf olur (bilinçli tasarım, ileride ittifak sistemiyle genişletilebilir).

## v0.46.14 — Avrupa senaryosu onarımı ve kalıcı hata düzeltmeleri
- **Avrupa senaryosu artık hatasız çalışır:** YZ taarruz planı haritadaki OUT tarafsız ülkelere (Çekoslovakya/Avusturya/İsviçre...) bakarken her gün script hatası fırlatıp o günün YZ işini kesiyordu (`offense.gd › assess_detail`). Tarafsızlar sözlüğünde olmayan ülke tahmine artık girmez.
- **Oyuncu karşı tarafa saldırabilir (KRİTİK):** 1939'da YZ savaşı başlattığında diplomasİ durumu güncellenmediği için oyuncu Almanya/Fransa toprağına hiç giremiyor, sadece savunmada kalıyordu. Ana savaş başladıysa ana taraf toprakları artık serbesttir.
- **"Anında kapitülasyon" açığı kapandı:** Diplomasi panelinden ana savaş ülkelerine (Almanya, Fransa, Britanya...) savaş ilanı, onları hain tarafın yanına çevirip bedava 24 tümen doğuruyor ve teslimiyet hesabını %100 işgal sayıp oyunu tek tıkla bitiriyordu. Diplomatik savaş ilanı artık yalnız bağımsız ülkelere yapılabilir.
- **Barış konferansı artık gerçek:** Panel savaş bitmeden açılıp istediğin an her iki tarafın eyaletini "talep edip" savaşı tek taraflı bitirebiliyordu. Artık yalnızca bir tarafın teslim olduğu/kapitüle olduğu bir savaş sonunda açılır; talepler **kazanan** taraf perspektifinden uygulanır (oyuncu kaybettiyse şartları o seçemez); ülke savaşları sonrası oyun devam eder, ana savaş sonrası zafer ekranı çıkar.
- **Determinizm:** YZ inşaat sıralaması global RNG kullanan `Array.shuffle()` yüzünden her koşuda değişiyordu (senaryo `seed`i işlemsiz, testler kararsızdı). Tüm rastgelelik seed'li `world.rng` üzerinden akar (`_shuffled`).
- **Kayıp sayacı gerçek veriye bağlandı:** savaş panelindeki "Kayıp: XK" hiç artmıyordu; muharebe HP zayiatı artık kayıpları besliyor.
- **Kayda kaybolan durumlar geri gelir:** işgal saati (96 saatlik ikmal grasi), başkent muhafızları, "ülkeyle başla" sonrası taraf adı/renk ve ülke odak ağacı, barış puanı/talepleri.
- **Arayüz:** ülke kapitülasyonu/başkent düşme uyarıları (`side=0` yayınları) artık gösterilir; "Bu Ülkeyle Başla" listesinde haritada toprağı olmayan ülkeler çıkarıldı; menüdeki Avrupa senaryo adı "Avrupa 1939" yerine veriyle uyumlu "Avrupa 1936" oldu.
- **Hat/taarruz YZ:** aktif taarruzdaki birlikler artık ordu hat senkronuna yutulmaz (saldırı her 6 saatte kendiliğinden kesilmiyor); ölü birlik referansı YZ hat planını kesmiyor; çok aşamalı plan son hedef alınca YZ günlük turunda silinmek yerine bir sonraki aşamaya geçer.
- **Testler Godot 4.7 headless ile koşuldu:** geçenler `loadcheck, journal, stages, pocket_v25, line_draw, army_bar_state, army_bar_ui, save_load_west, iberia_smoke, v29, defense_lines, offense_line, offense_ai`. Bayatlayan kurulum varsayımları (ordusuz birlik kalmaması, tahkimat ağırlıklı dağılım, barış-dönemi ikmal kuralı) testlere yansıtıldı.

## v0.46
- Avrupa illeri ve eyaletleri artık MapChart haritalarından (`tools/src/`). Harita: MapChart.net (CC BY-SA 4.0).
- Yol bulma yığın (heap) kullanır; palet 8192 ile sınırlı 2 boyutlu dokuya geçti; Avrupa birlik sayısı x1,8.

## v0.45
- Avrupa 1939 senaryosu (`tools/build_europe.py`): üç kademeli yakınlaştırma.
- Savaş öncesi savunan YZ sınıra yalnız garnizon koyar; boş/zayıf bırakılan yere saldırır.
- Alman tümen kalitesi: saldırı ve savunma +%10, organizasyon +%8.

## v0.44
- 0.33.1 düzeltmeleri geri: ışınlanan/ölü birlik, tahkimat boşaltmama, az birlikte eşit hat dağıtımı.
- Savunan YZ bunkerlerde en az bunker seviyesi kadar birlik tutar.
- İzleyici modu: iki tarafın hat ve planları görünür, kayıt ezilmez.
- Hat düzenleme, çift dokunuş, başkent koruması düzeltildi.
- Benelüks: NED %60, BEL %70 işgalde yalnız o ordu teslim olur.
- Batı dengesi: İngiliz/sömürge takviyesi geç ve az, Fransız insan gücü düşük, panzer saldırısı +%10.
- YZ zayıf savunmaya erken saldırır ve yoklama yapar; Sichelschnitt sonrası Paris.

## v0.33
- **Benelüks ayrı ülkeler:** kendi rengi, kendi orduları; savaşa girince kendi topraklarını yapay zekâ yönetir (oyuncu komuta etmez).
- **Dokunuş:** ordu sayacı = orduyu seç; sayacın dışı = şehir; çift dokunuş = seçili birlikler oraya gider.
- **Savunma hattı:** “Plana ekle”, “Plan sil”; oto hat tek ülkeyi değil düşman cephesinin tamamını alır (sonradan savaşa giren kendiliğinden eklenmez).
- **Ordu:** “Böl ½” (hat da bölünür), “Destek saldırı” (mavi; yalnız süren saldırıya, ile girmez).
- **Oklar ve rozetler:** sarı hareket, kırmızı saldırı, mavi destek.
- **Nehirler:** il sınırlarından akar, muharebe verisi de buna göre (`tools/rivers_on_borders.py`; harita üreticilerinden sonra yeniden çalıştırılmalı).
- Ayrıca: yeni alınan ilde sahte kuşatma uyarısı, taarruzda tek ile yığılma, başkent iki kez taşınabilir (Batı).

## v0.32 — v0.31 görselleri + v0.29 düzeltmeleri

* v0.31'den alındı: kabartmalı harita ve deniz derinliği, işgal taraması, yeni birlik/muharebe simgeleri,
  HOI4 tarzı üst çubuk, "Hiçbiri", listeyi sürükleyerek kaydırma, çift dokunarak taşıma.
* v0.31 v0.28 tabanlıydı; v0.29 hata düzeltmeleri korundu.
* Düzeltildi: kayıt yazıları/durum satırı panellerle üst üste biniyordu; çift dokunma seçimi kaybettirebiliyordu;
  oyun akarken muharebe yokken birlikler 5 FPS ile takılıyordu.
* Başarım: duraklatılmışken 15 FPS; kabartma ve simgelerde mipmap.
* **Godot'ta çalıştırılmadı.**

## v0.29 — Günlükten çıkan hatalar

* **Geri çekilme döngüsü:** yenilen birlik saldırı altındaki iki il arasında saatte bir gidip geliyordu; iller
  düşmüyor, günlük "geri çekildi" ile doluyordu. Artık saldırı altındaki ile çekilinmez; güvenli komşu yoksa
  birlik yok olur.
* **Ana kara kendiliğinden kuşatılıyordu:** başkent Brüksel'e taşınıp Fransa'dan kopunca bütün ana kara
  ikmalsiz sayılıyordu. Ana vatan artık başkentsiz de ikmalli; hükümet güvenli ana kara şehrine taşınır.
* **Taarruz** hedef başına 3 yerine 8/10/14 birlik (tarza göre).
* **Günlük:** taraf adları düzeldi; büyük döküm parça parça kopyalanır.
* Test: `tests/v29.gd`. **Godot'ta çalıştırılmadı.**

## v0.28 — Savaş günlüğü

* Menü › **Savaş günlüğü**: iki tarafın komutları, biten muharebeler, el değiştiren iller, günlük durum
  (il, birlik, org, ikmal, teslimiyet %), ordular ve cephe yığınları. **Özeti** ya da **tamamını** kopyala.
* Kayıtla birlikte saklanır (en çok 8000 satır). Oyun kurallarına etkisi yok.
* Test: `tests/journal.gd`. **Godot'ta çalıştırılmadı.**

## v0.27 — Çok aşamalı taarruz

* Bir planda en çok **3 hedef hattı**. Plan varken şeridin 2. düğmesine bas, daha gerideki bölgeye dokun, **Aşama ekle**.
  Saldırı sürerken de eklenebilir. **Yeni hat** planı baştan çizer, **Aşama sil** son hattı kaldırır.
* Hat alınınca ordu aynı birliklerle sıradakine kendiliğinden geçer. Sıradaki hatlar haritada soluk ve numaralı.
* YZ tek aşamalı plan kullanmaya devam eder.
* Test: `tests/stages.gd`. **Godot'ta çalıştırılmadı.**

## v0.26 — Takılma ve ısınma (oyun kuralları aynı)

* Otomatik kayıt en çok dakikada bir (eskiden 7 oyun gününde bir: en hızda ~1,4 sn'de bir takılma).
* İkmal hesabı: il geçiş maliyetleri taraf başına bir kez. Taarruz koridoru: hedef başına BFS yerine tek yürüyüş.
* Dokunulmazken 30 FPS, dokunurken 60. Harita üstü çizim en çok ~30 FPS, cephe/hat çizgileri toplu çizilir.
* Nehir katmanı: mipmap açık, görünmezken hiç çizilmiyor (ilk açılışta yeniden içe aktarılır).
* Telefonda editör içinden çalıştırmak (hata ayıklama kipi) ek yük getirir; APK dışa aktarımı daha serin çalışır.
* **Godot'ta çalıştırılıp ölçülmedi.**

## v0.25 — Cep, kuşatma ve cephe dengesi (v0.24 oyun testi geri bildirimi)

* **Sarılmış başkent/liman hatası:** başkenti ya da limanı içeren cep "bağlı" sayılıp tam ikmal alıyordu. Artık
  `siege_min_provs` (12) ilden küçük parça kuşatılmıştır; liman cebi denizden sınırlı ikmal alır. Stokla yaşayan
  birlik org toparlamaz.
* **Kalabalık cep düşmüyordu:** çekilecek yeri ve ikmali olmayan birlik org'u bitince teslim olur.
* **Cephe genişliği:** her ek saldırı yönü +%50 (en çok 3 yön); savunan artık 1,6 kat değil eşit genişlikte.
* **Taarruz:** bir hedefe en çok 8 / 10 / 14 birlik (tarza göre), gereken birlik savunan sayısına göre de artar.
* **Cepleri temizle** (şeridin 4. düğmesi): ordunun boş birlikleri sarılmış düşmana kendiliğinden saldırır. YZ de kullanır.
* **Plan kaybolması:** ordunun tüm birlikleri yeni orduya geçince plan da geçer.
* Dev taarruz oku küçültüldü.
* Test: `tests/pocket_v25.gd`. **Testler Godot'ta çalıştırılmadı.**

## v0.24 — Savaş planları: YZ taarruzu, planlama bonusu, tarz, tarafsıza hat

* **YZ taarruz eder.** Rakip aynı komutlarla hedef hattı çizer, planlama bonusunu bekler, görüşü uygunsa yürütür,
  tıkanırsa planı bırakıp yenisini dener. Savunan taraf (Batı'da Fransa) yalnız kaybettiği yeri geri almaya çalışır.
* **Tarafsız ülkeye hat** (Belçika, Hollanda...). Savaş yokken çizilir; kartın oku açılırsa birlikler sınıra toplanır,
  savaş ilanıyla taarruz kendiliğinden başlar. Haritada mavi ok ve "savaş bekliyor", kartta saat işareti.
* **Planlama bonusu:** plan beklerken birikir (en çok %30 + komutan), taarruz sürerken erir; saldırı gücüne eklenir.
* **Tarz** (şeridin 3. düğmesi): Dikkatli / Dengeli / Agresif. Dengeli = v0.23 davranışı.
* **Görüş ayrıntısı:** karttaki tik/ünlem/çarpıya dokun: güç, oran, arazi, tahkimat, org, ikmal, bonus ve öneri.
* Testler: `tests/offense_ai.gd` (yeni), `tests/offense_line.gd`, `tests/army_bar_ui.gd`. **Bu sürümde testler
  çalıştırılmadı** (hazırlandığı ortamda Godot yoktu).

## v0.23 — Ofansif (taarruz) hattı (şeridin 2. düğmesi)
Savunma düğmesinin hemen sağındaki **ok + hedef çizgisi** düğmesi artık **HOI4'teki ofansif hat** gibi çalışır: savunma hattı **başlangıç**, ofansif hat **hedeftir**. Plan **ordulara** aittir ve ordu kartındaki düğmelerle yürür (ok = başlat, kare = durdur, YZ görüşü = planın değerlendirmesi).

**Akış:** bir ordu seç → şeritte 2. düğme → hedef hattının geçeceği **düşman** bölgelerine dokun → **Onayla** → kartta **ok** ile saldırıyı başlat.
- **Hedef hattı:** dokunulan düşman bölgeleri. Art arda dokunuşlar **düşman toprağından geçen en kısa zincirle** birleşir (kesintisiz hat); seçili bölgeye tekrar dokunmak kaldırır, **Geri al** son dokunuşu siler. **Hattın genişliği = hedef bölge sayısı.** Dokunulabilen bölge: cepheden düşman toprağı üzerinden ulaşılabilen düşman bölgesi.
- **Genişlik → ilerleme genişliği:** cepheden her hedef bölgeye giden **en kısa yolların birleşimi = koridor**. Hedef dar ise koridor dar (1 bölgelik hedef, 4 bölge derinde: 6 bölgelik bant), geniş ise geniş (10 bölgelik hedef: 32 bölgelik bant) — saldırı yalnızca bu bantta ilerler, yanlara taşmaz. Saldıran birlik sayısı hat genişliğiyle büyür (bölge başına ~3 birlik).
- **Savunma hattı bozulmaz:** ordunun savunma hattını tutan kısmı (hat bölge sayısı, ordunun en çok yarısı) saldırmaz, geride hatta kalır. Saldıranlar **hatta bağlı kalır** ama `manuel` sayılır: kalan birlikler hattı yeniden doldurur, saldırı bitince saldıranlar hatta döner; ele geçirilen bölgeler hat cephe olarak ilerler (v0.22 mantığı).
- **Yürütme:** her 3 saatte saldıranlar koridorun **cephe bölgelerine** (bize bitişik dusman bölgeleri) dağıtılır (bölge başına en çok 6); yorgun (org < %40) birlik dinlenir; biri alınınca koridor halkası ilerler. Eksilen saldıranlar ordunun dinç birlikleriyle tamamlanır. Hedeflerin hepsi alınınca plan tamamlanır, ordu kartı sıfırlanır. **Kare** düğme saldırıyı durdurur (plan kalır, ok ile yeniden başlatılır); Planı sil / yeni hat çizmek planı değiştirir.
- **YZ görüşü (kartta):** saldıracak birliklerin gücü ile koridordaki savunma gücü (cepheye yakın olan ağır sayılır; arazi, tahkimat) oranı: ≥1,25 yeşil tik · ≥0,70 sarı ünlem · altı kırmızı çarpı; koridorda düşman yoksa yeşil, hedefe kara yolu yoksa kırmızı.
- **Görünüm (GIF'teki gibi):** hedef hattı **gri** boyanır, taslakta koridor **soluk sarı**; hat genişliğinde, **içi boş, içinde iki sarı şerit olan geniş ok** (hat ne kadar genişse ok o kadar geniş); saldırı sürerken ok içinde koşan işaretler; okun ortasında saldıran birlik sayısı (`~N` = plan). Bu planla **ele geçirilen iller ordu renginin açık tonuyla** boyanır.
- Kapsam dışı (sonraki aşamalar): YZ'nin ofansif hat çizmesi/saldırması, çok aşamalı plan, planlama bonusu, deniz/hava desteği.

**Kod:** mantık `src/sim/offense.gd` (hedef hattı · koridor · ok geometrisi · plan · yürütme · görüş · kayıt); `world.gd` yalnız ince `cmd_offense_*` arayüzü, `offenses`/`off_units` verisi ve zaman adımı bağlantısı taşır; `defense.gd`'de `_prune_manual` saldıranları geri çağırmaz; çizim `overlay.gd` (`_draw_offense*`, il boyaması `map_view.gd › set_tint`); etkileşim `ui.gd` (`_off_*`); şerit düğmesi `plan_strip.gd`/`bar_theme.gd › icon_offense`. Test: `tests/offense_line.gd`.
**Bu ortamda Godot çalıştırılamadı** (v0.22'deki gibi sende çalıştırılacak): kod statik denetimden geçti; koridor/ilerleme algoritması gerçek West verisinde Python'da simüle edildi (tüm ele geçirmeler başlangıç koridoru içinde kaldı).

## v0.22 — Savunma hattı düzeltmeleri (Godot 4.7.2'de gerçek testlerle)
Kullanıcı geri bildirimindeki üç sorun da kök nedenine inilerek düzeltildi ve **bu kez Godot 4.7.2 (headless) ile gerçek motor testleri** koşuldu:

1. **"Tek şehre dokunup Oto hat'a basınca hat tek şehirde kalıyordu"** — kök neden: **Oto hat / Tek şehir** düğmeleri toggle (`toggled` sinyali) olarak bağlıydı ama işleyicileri parametresizdi (`_on_line_auto()`). Godot 4, `toggled` sinyalini bool ile çağırır; imza uymayınca çağrı **hata verip hiç çalışmaz** — yani düğmeler ölüydü, onay her zaman tek bölgeyi hatta alıyordu. İmzalar `_on_line_auto(_on: bool)` / `_on_line_single(_on: bool)` yapıldı; düğmeler artık gerçekten mod değiştirir (regresyon testi: `tests/line_draw.gd`).
2. **"Manuel ilerlemede hat bozuluyor, yeni ele geçirilen şehirlerde hat olmuyordu"** — yeni davranış (v0.22):
   - Elle hareket/saldırı emri verilen hat birliği **hatteden artık çıkmaz**; `line_manual` olarak işaretlenir, emri bitince (yol biter, muharebe biter) 6 saatlik bakımda otomatik olarak **hattına geri kazanılır** ve yeni cepheye yayılır.
   - Birlik düşman toprağı ele geçirirken, **ele geçirilen sınır bölgesi orada birliği bulunan hatta cephe olarak eklenir** (`Defense.on_captures`); cephe olmayan (içeride kalan) bölgeler bakımda hattan düşer — yani **hat cepheyle birlikte kayar**. (Kalıcı çıkarma hâlâ **Hattan çıkar** düğmesiyledir; kayıt/yüklemeye `line_manual` eklendi.)
3. **"Üst üste kurulan hat öncekileri siliyordu/gizliyordu"** — aynı sınır kenarını kaplayan hatlar artık **paralak kaydırılıp üst üste çizilir** (`overlay.gd › _offset_shared`): ilk hat sınırın tam üzerinde, sonrakiler sırayla düşman tarafına 5 piksel kayar; hepsi aynı anda görünür. Eski davranışta son çizilen (ince) hat öncekilerin üstünü kapatıyordu.

**Test (Godot 4.7.2 headless, hepsi geçer):** `tests/defense_lines.gd` (hat takibi: elle emir hatteden çıkarmaz · ele geçirilen il hatta girer · emri biten birlik hatta döner), `tests/line_draw.gd` (YENİ: Oto hat düğmesi UI akışı + paralak çizim), `tests/iberia_smoke.gd`, `tests/save_load_west.gd`, `tests/army_bar_state.gd`, `tests/army_bar_ui.gd`, `tests/loadcheck.gd`. Komut: `godot --headless --path . --script tests/<dosya>.gd`.

**Kod:** `src/sim/defense.gd` (`mark_manual`, `_prune_manual`, `on_captures`, tick budaması), `src/sim/world.gd` (`line_manual`, `cmd_move` çağrısı, `_update_control` yakalama listesi, kayıt/yükleme), `src/ui/ui.gd` (düğme imzaları), `src/view/overlay.gd` (`_offset_shared`, `LINE_GAP`).

## v0.21 — Savunma hattı (alt paneldeki 1. düğme çalışıyor)
Şerit 1. hücre (kalkan) artık **HOI4'teki savunma hattı emri** gibi çalışır. `OTO/MAN` etiketi ve uzun basış kalktı: otomatik/manuel seçimi düğmeye bastıktan sonra yapılır.

**Akış:** birlik ya da ordu seç → kalkan düğmesi → hattın geçeceği sınır bölgelerine dokun (vurgulanan kendi sınır bölgelerin) →
- **Tek bir bölgeye dokunduysan:** panelde **Tek şehir** · **Oto hat: <ülke>** (o ülkeyle olan *tüm* sınır) · **Onayla** · **İptal**. Tek şehirde yalnızca o bölgede hat kurulur; Oto hatta o ülkeyle olan bütün sınır boyunca tek tıkla birlikler dağıtılır (bölge birden çok ülkeyle sınırsa Oto hat düğmesine tekrar basmak sıradaki ülkeyi seçer).
- **Onaylamak yerine başka bölgelere de dokunursan:** elle (manuel) hat çizersin (birden çok ülkeyi ayırt etmeden); seçili bölgeye tekrar dokunmak kaldırır. Düşmanın yoğun saldırı beklenen yerine ekstra hat da böyle çizilir.

**Kurallar**
- Birlikler hat boyunca **eşit yayılır** (birlik azsa zincir boyunca eşit aralıkla; fazlalık düşmana bakan bölgelere), **yalnız kendi topraklarından** yürür (düşman/tarafsız bölgeye girmez; tuzak: dar çıkıntılar) ve yerlerinde durur. Yerinde olan birlik kımıldamaz; yeni hat/çıkarma sonrası en az hareket.
- Hat kurulurken bölgeleri **sabitlenir**: bir ülkeye (ör. Benelux'e) savaş ilan edilince hat İsviçre'den denize **kendiliğinden uzamaz**; o sınıra önceden hat çizmen gerekir — **tarafsız ülke sınırına da peşinen hat çizebilirsin**. Kaybedilen bölgeler hattan düşer.
- Bir birlik **tek hatta** bağlıdır; yeni hat çizersen seçili birlikler eski hatlarından ayrılır (hatsız kalan hat silinir). Bir orduyu **tamamen** seçip çizdiysen hat orduya bağlanır: orduya sonradan katılan birlikler hatta girer.
- v0.22'de **elle hareket/saldırı emri** birliği hattan **çıkarmez**: birlik `line_manual` işaretlenir, emri bitince hattına döner ve hat ilerlemeyi izler (ele geçirilen bölgeler hatta eklenir). Kalıcı çıkarma yalnızca sol paneldeki **Hattan çıkar** ile yapılır. Birlik satırında `Hat` yazar.
- **Görünüm:** hat haritada ordu renginde, **tırtıklı** (HOI4 cephe çizgisi gibi çapraz işaretli) çizgi; ordu rengi yoksa açık gri. Üst üste binen hatlar iç içe çizilir (alttaki kalın, üstteki ince). Yakınında kalkan simgeli **birlik sayısı** yazar; birlik bölgeden azsa `8/14` (birlik/bölge) sarı görünür. Çizim modunda çizilebilir sınırlar beyaz nabız atar, taslak sarı tırtıklıdır.
- **YZ (NPC):** her gün kendi hatlarını çizer: düşman sınırı tam yoğunlukta (bölge başına ~4 birlik), saldırgan taraf tarafsız hedef ülke sınırına orta yoğunlukta (istila hazırlığı), düşman safına katılabilecek tarafsız sınıra düşük yoğunlukta; birlik azsa orantılı kısar, fazlası yedekte kalır. Hatsız kalan yeni sınır (ör. savaşa katılan ülkenin toprağı) için yeni hat çizer; **mevcut hatları kendiliğinden uzatmaz**. "Hızlı kur" da aynı YZ'yi oyuncunun tarafı için çalıştırır.
- **Yok (sonraki aşamalar):** saldırı planı, muharebe kuralları, boşluk (gap) uyarıları, YZ saldırıları. (v0.22 ile manuel ilerlemede cephenin kayması artık hattı günceller; yeni savaş ilanında kendiliğinden uzama hâlâ yoktur — tasarım gereği.)

**Test:** `godot --headless --path . --script tests/defense_lines.gd` (sınır grupları, eşit dağılım, kendi topraktan yürüme, savaş ilanında uzamama, bırakma, ordu-bağlı hat, kayıt, YZ hatları **+ v0.22 hat takibi**). v0.22'de tüm testler Godot 4.7.2 headless ile koşuldu ve geçti.

**Kod:** mantık `src/sim/defense.gd` (sınır grupları · zincir sıralama · dağıtım · kurma/bırakma · 6 saatte bir bakım · YZ planı · kayıt), `world.gd` yalnız ince `cmd_line_*` arayüzü ve `def_lines` verisi taşır; çizim `overlay.gd` (`_draw_serrated`, `_draw_line_chip`, `_draw_line_draft`), - etkileşim `ui.gd` (`_line_*`). Test: `tests/defense_lines.gd` ve `tests/line_draw.gd` (v0.22).

## v0.20 — Savaş planı sistemi tamamen kaldırıldı · yeni "General / Ordular" alt paneli (1. aşama)
**Karar:** savaş planları HOI4 gibi çalışmıyordu; savaş sistemi temelden, aşama aşama ve eksiksiz yeniden kurulacak. Bu sürüm **1. aşamadır**: eski plan sistemi silindi, ekranın altına yeni general/ordular bölümü (çizim 3) kuruldu. Aşağıdaki v0.8–v0.19 bölümlerindeki savaş planı anlatımları yalnızca tarihçedir; o sistem artık yok.

### Silinenler
- **`world.gd` (6009 → ~3430 satır):** savunma/taarruz hatları, hedef çizgisi/ok, toplanma hattı, emir kotası/önceliği/sabitleme, "Planı Uygula · Tarz · YZ Kontrolü", ordu grupları ve mareşal, AI Cephe/Doldur, boşluk (gap) takibi, planlama bonusu, emirli kuşatmadan çıkış (breakout), karşı taarruz mantığı ve **yapay zekânın tüm savaş davranışı** (plan çizme, birlik düzeyinde taarruz/yürüyüş, deniz taşıması).
- **`ui.gd`:** "Savaş Planları" paneli, sol panelin Emirler/Komuta sekmeleri, hat/ok çizim modları, ordu grubu arayüzü, "Plana dön".
- **`overlay.gd` / `map_view.gd`:** ordu savunma hatları, taarruz okları, kanat/plan rozetleri, plan noktaları.
- **Veri alanları:** birlikte `hold, manual, role, pin, order, plan`; ordu sözlüğünde `orders, gaps, reserve, group, exec, stance, ai`.
- `assets/icons/plan_*.png`, `tools/gen_plan_icons.py` ve plan/kampanya testleri (`campaign_*`, `repro_*`, `diag_*`).
- `data/*/balance.json` içindeki `plan_*` denge anahtarları (planlama bonusu) artık okunmuyor; silinmedi, yeni sistemde yeniden kullanılabilir.

### Kalanlar (temel mekanik)
- **Birlik hareketi** (manuel emir: birlik seç → hedefe dokun; düşman bölgesi = saldırı), **muharebe çözümü** (`_resolve_battles`: org/moral, arazi, hava, nehir, tahkimat, siper, hava desteği, komutan, ikmal, genişlik), geri çekilme, **ikmal ve kuşatma** kuralları, zafer/kapitülasyon.
- Ekonomi, üretim, araştırma, olaylar, diplomasi, deniz nakliyesi, hava savaşı.
- **Ordular ve generaller:** ad, renk, komutan atama, birleştirme, orduya kat, başlangıç konuşlanması, "Hızlı kur" (yalnızca ordu kurar), "Tarihî ordular".
- **Dikkat:** yapay zekâ artık **hiç savaşmaz** (taarruz da hareket de yok); yeni savaş sistemiyle yeniden kurulacak. Eski kayıtlar yüklenir, plan verileri yok sayılır. Muharebe/hareket çekirdeğini de silmek istersen söyle.

### Yeni: General / Ordular bölümü (ekranın altı, ortada)
Çizim 3'teki asset: üstte **6 hücreli plan şeridi**, altında **ordu kartı**. Her ordunun bir kartı vardır; soldan sağa kartlar, sonda yeşil **+** (seçili birliklerden yeni ordu). Ordu seçiliyken kartların üstünde şerit çıkar.

| No | Parça | Davranış |
|---|---|---|
| 1 | Şerit 1. hücre: **savunma hattı** düğmesi (kalkan) | v0.20'de yalnızca düğmeydi (`OTO/MAN` etiketi, uzun basışla mod değişimi); **v0.21'de çalışır hâle geldi ve etiket/uzun basış kalktı** — bkz. yukarıdaki v0.21 bölümü. |
| 2 | Kartta **kare** düğme: saldırıyı durdur | Saldırı emri **yokken ortası dolu**, emir varken boş. Basınca emri kaldırır, saldıran birliklerin saldırısını keser. |
| 3 | **YZ görüşü** simgesi | 🟢 yeşil tik = saldırı uygun · 🟡 sarı ünlem = riskli/belirsiz · 🔴 kırmızı çarpı = kayıp çok, ilerleme imkânı yok · soluk tire = saldırı planı yok. Değerlendiren sistem henüz yok (ileride saldırı planı çözümleyicisi `cmd_army_set_verdict` ile yazacak). |
| 4 | **Uzun sağ ok** | Basınca **saldırı emri** verilir (2. düğmenin tersi): ok dolu turuncu olur ve üstünde parlak şerit akar. Emir yalnızca durum olarak saklanır (kayda yazılır), savaş mekaniği sonraki aşamada. |
| 5 | **General görseli** | Şimdilik sade siluet (komutan atanmamışsa daha koyu). Altta levha: ordu adı + birlik sayısı. Gövdeye dokun = orduyu seç (seçiliyken tekrar dokun = yerine git). |
| — | Şeritte 2–6. hücreler, kartın kalan alanları | Boş/rezerve; ileride görsel + mekanik olarak doldurulacak. |

- **Ordu rengi** kartın çerçevesidir; seçili kart parlak ve kalındır. Kartlar sığmazsa satır **sürükleyerek / fare tekeriyle** kayar, kenarda ok ipucu çıkar. Dokunmatikte kaydırma yeterince sürükleyince başlar, kısa dokunuş basıştır.
- **Veri (`world.gd`):** ordu sözlüğünde `atk_on` (saldırı emri), `verdict` (0 yok · 1 uygun · 2 riskli · 3 kötü); API: `army_attack_on`, `army_verdict`, `cmd_army_attack`, `cmd_army_stop_attack`, `cmd_army_set_verdict`. Kayıt dosyasına yazılır.
- **Kod (`src/ui/army_bar/`):** `bar_theme.gd` (renk/ölçü/kodla çizilen simgeler — resim dosyası yok, her ekranda keskin), `army_card.gd` (kart çizimi + isabet testi), `plan_strip.gd` (şerit), `army_row.gd` (kart satırı: çizim, dokunma, kaydırma), `army_bar.gd` (birleştirici; dünyaya bağlı değil, `set_data(liste, seçili_id, azami_genişlik)` ile beslenir). `ui.gd` yalnızca veriyi verir ve sinyalleri dinler.
- **Ölçüler** `bar_theme.gd` başındaki sabitlerde: `CARD_W/HEAD_H/BODY_H` (kart), `SLOT_W/SLOT_H/SLOT_N` (şerit), renkler. Alt orta bölüm sol alttaki il bilgisi ve sağ alttaki araç paneliyle çakışmasın diye genişliği `ui.gd › _bar_max_width()` (ekran − 2×344 px) ile sınırlanır.
- **Önizleme sahnesi (oyunsuz):** Godot'ta `src/ui/army_bar/preview.tscn` aç → **F6**. Tüm durumlar (emir var/yok, 3 YZ görüşü, seçili kart, çok ordu + kaydırma, uzun basış) denenir; "YZ görüşü sıradaki" düğmesi ya da yuvarlak simgeye dokunmak durumu değiştirir.

### Testler
`tests/army_bar_state.gd` (durum + kayıt/yükleme), `tests/army_bar_ui.gd` (yerleşim, dokunma isabeti, sinyaller, kaydırma), `tests/defense_lines.gd` (savunma hatları + v0.22 hat takibi), `tests/line_draw.gd` (v0.22: Oto hat düğmesi + paralak çizim), `tests/iberia_smoke.gd`, `tests/save_load_west.gd` — `godot --headless --path . --script tests/<dosya>.gd`.
**Bu ortamda Godot çalıştırılamadı:** kod yazıldıktan sonra yalnızca statik denetimden geçti (girinti/parantez/blok yapısı, silinen her tanıma kalan başvuru taraması, yetim fonksiyon taraması). İlk açılışta konsolda hata çıkarsa çıktıyı gönder, birlikte düzeltelim.

## v0.19 — Hedef çizgisi (offensive line), çift/çoklu hat, sabit manuel savunma, birlik ekle/çıkar, Fransa karşı taarruzu
**Kullanıcı geri bildirimi (ekran görüntüleri + HOI4 referansı):** (1) Ok bir *yatay hedef çizgisi* olmalı, oyun yılan gibi tek yol çiziyordu; (2) ilk çizgiye bağlı 2. aşama çizgi; (3) Fransa hiç karşı taarruz yapmıyor; (4) Oto savunma tüm sınırı seçiyor — elle istediğim sınır illerine, tarafsız/düşman fark etmeden savunma hattı çekebileyim, müttefikler savaşa katılınca hat bozulup tüm ordular tek hatta dönmesin; (5) HOI4 gibi çift/çoklu hat; (6) AI Cephe / AI Doldur işe yaramıyor → yerine Birlik ekle/çıkar ve hat başına birlik sayısı.

- **OK = HEDEF ÇİZGİSİ (`cmd_order_arrow`, `_build_target_line`, `_arrow_objectives`):** dokunulan düşman illeri düşman toprağından geçen en kısa zincirle birleştirilir → kesintisiz çizgi. Koridor = çizgi + cephe ile çizgi arasındaki iller (her çizgi ilinden en yakın kendi iline kara zinciri, 12 saatte bir yenilenir; HOI4 front interpolation) + 1 il halka. Saldırı hedefi seçerken çizgiye yakın iller, birden çok kendi ilimizle komşu iller ve zayıf iller tercih edilir (anti-stack korunur). Kara bağlantısı olmayan hedef reddedilir (çıkarma yok).
- **Aşamalar:** ordunun açık oku varken çizilen yeni çizgi **sonraki aşama** olur (`lines`, `stage`); ilk çizgi tamamen alınınca ordu aynı birliklerle ikinci çizgiye geçer. Haritada geçerli aşama kalın, sonrakiler kesikli ve numaralı; cepheden çizgiye ilerleyiş okları çizilir.
- **Savunma hattı SABİT (`o["fixed"]`):** "Savunma Hattı" ile elle çizilen hat, seçilen illeri aynen korur; savaş açılınca, tarafsızın müttefikleri katılınca ya da cephe değişince yeniden türetilmez (yalnızca düşmanın aldığı iller düşer). Tarafsız/düşman sınırı karışık olabilir.
- **Çift/çoklu hat:** insan oyuncunun orduları artık birden çok hatla çalışır; yeni hat yalnızca *üst üste binen* illeri eski hattan alır (eski kural: yeni hat eskiyi komple siliyordu). Yapay zekâ orduları (rakip YZ + "YZ Kontrolü" açık) eski tek-hat kuralıyla çalışmaya devam eder.
- **Hat seçici + Birlik +/−:** plan panelinde her hat için düğme (S1, T1, OK1…; yanındaki sayı hattaki birlik sayısı). Hattı seç → **Birlik +** / **Birlik −** o hattın kotasını değiştirir; seçili hattın ayrıntısı (il, birlik, kota, boşluk) üstte yazar. "AI Cephe" ve "AI Doldur" plan panelinden kaldırıldı (AI Cephe → Komuta sekmesi).
- **Fransa karşı taarruzu (`counter_ok`, `_ai_update_counter`):** savunan YZ, düşmanın gücüne oranı ≥ 1.8 olunca (≤ 1.15'e inene dek) karşı taarruza geçer: ok çizer, düşman toprağına saldırabilir. İnsan oyuncu hiçbir zaman kısıtlanmaz. Alman ordusunu eritirsen Fransa ilerler; eşik dengede (`1.8`) değiştirilebilir.
- **Testler:** `tests/repro_line.gd` (yatay çizgi + 2. aşama, sızma/çıkarma sayar). Bu ortamda Godot çalıştırılamadı: v0.19 kodu statik gözden geçirildi, `campaign_macro.gd` / `campaign_germany.gd` ve yeni testin çalıştırılması gerekiyor.

## v0.18 — Makro taarruz düzeltmeleri: "ok çalışmıyor / yedekler cephe arkasında kalıyor / gerileme" üçlüsünün kökü
**Kullanıcı geri bildirimi:** "Savunma ya da saldırı hattı çekince cephe arkasında yedek kuvvet olarak ordular kalıyor." + Almanya ile makro oynayınca (tek savunma + tek saldırı planı) Benelux'ta ilerlemek yerine gerileme ve yenilgi. Godot 4.4.1 headless ile hilesiz makro kampanya testi (`tests/campaign_macro.gd`: tüm ordulara tek savunma hattı + tek ordu-grubu oku, 10 Mayıs Uygula, sonra yalnızca günlük üretim makrosu) **5/5 zafer** veriyor (Paris ~33–75. gün, Fransa kapitülasyonu; Alman toprağına sızma 0).

**Bulunan kök nedenler ve düzeltmeler (`world.gd`):**
- **Ok açlığı:** ok emri, ordunun kendi hat emrinin TÜM tehditli illerini "koruması gereken" birlik sayıyordu; 9 ordu aynı sınırı paylaşırken diğer ordular o illeri zaten korusa bile ok 0–2 birlik alıyordu → taarruz hiç başlamıyordu. Artık asgari ihtiyaç **başka ordunun korumadığı** iller üzerinden sayılır (`_occupancy` farkında `hold_min`); plan bekleme fazında da ok, hat ihtiyacının üstündeki birlikleri toplar (HOI4 Fall Gelb Nisan hazırlığı). %25 taban kota bile çıplak cepheyi boş bırakamaz.
- **Atılış tabanı tıkalı:** ok birlikleri atılış (jump) illerine ulaşamıyordu — MAX_PER_PROV=4 yığını sınırı, önlerindeki kendi cephe birlikleriyle doluydu; birlikler ikinci hatta yığılıp donuyordu. Atılış tabanında `ARROW_STACK` (=2×MAX_PER_PROV=8, muharebe genişliği kadar) yığına izin verildi (`_arrow_slots`, `_tick_arrow` posted).
- **Muharebe içindeki iller atılış tabanı sayılmıyordu:** savaş sürerken koridorun "kara bağlantısı yok" sayılıp ok emri 72 saatte düşüyor, savaşan birlikler arka sahaya çekiliyordu ("gerileme"). Artık düşman girip savaştığımız kendi illerimiz de tabandır.
- **Kırılma yoğunlaşması (HOI4):** aynı hedefe muharebe genişliği (width=8) dolana kadar yığılma cezası yok; omurga (spine) önceliği güçlendirildi (−3.0). Genişlik dolunca yayılım devam eder.
- **Hat dağıtımı:` base = hat uzunluğu` yüzünden son işlenen orduların TÜM birlikleri yedeğe düşüyor, cephe arkasında birikiyordu. Savunma hattında asgari kapsam "başkasının korumadığı il" sayısıdır; taarruz hattında (kind=attack) tüm birlikler hatta çıkar.
- **Sızma kapatıldı:** `_send`'in "güvenli yol yoksa düşman toprağından yürü" yedeği, hat/yedek hareketlerinde birlikleri düşman hattından sızdırıp yol üzerindeki illeri yürüyüşle düşürüyordu (Fransa YZ bu yolla aylarca Almanya içine ilerledi). Düşman toprağına giriş yalnızca saldırıyla olur; güvenli yol yoksa birlik yerinde bekler.
- **HOI4 breakout:** kuşatılan, emir altındaki birlik çevrede oturup ölmeyi beklemez; günde bir kez bağlantılı kendi toprağına doğru savaşarak kırılır (`_try_breakout`, `_breakout_dest`).
- **Savunan taraf stratejik taarruzu tam kapandı:** attack-kind hedef kısıtı (`_pick_target`: orijinal düşman toprağı yasak, kendi kaybettiğini geri alır) + YZ savunanicısı artık ok da çizemez (Fransa, Wehrmacht Belçika'dayken Hollanda üzerinden Berlin'e yürüyordu).
- **HOI4 plan bonusu sadakati:** plana atanmış TÜM birlikler (savunma hattı dahil) beklemede bonus biriktirir; bonus yalnızca muharebe (`plan_fight_decay`) ve yürüyüş (`plan_walk_decay`) harcar — bekleyen taarruzun bonusu erimez.
- **Tümenler kuşatma dışında imha olmaz:** %10 hp altındaki kritik hasarlı birlik org'u bitmeden de muharebeyi bırakıp çekilir (HOI4 attack breaks off).
- **Savunucu genişliği denge anahtarı:** `def_width_mult` (batıda 1.6 → 8 atılıgana karşı en çok 13 savunucu; eski ×2 yığını taarruzu imkânsızlaştırıyordu). İberya değişmedi (2.0).
- **Ok varsayılan kotası** %60'a çekildi (README v0.16 değeri; HOI4'te taarruz hattı ordunun büyük kısmını kullanır).

**Arayüz (`ui.gd`) — HOI4 mareşal planı:** ordu grubuna bağlı orduya çizilen savunma/taarruz hattı, ok, toplanma ve "Uygula"/"Tarz" komutları **gruptaki tüm ordulara** dağıtılır. Makro oyuncu TEK savunma + TEK saldırı planını tek çizimle tüm cepheye kurar (mesajlarda grup kapsamı gösterilir).

**Testler:** `tests/campaign_macro.gd` (yeni — makro kampanya), `tests/diag_assign.gd` (yeni — dağıtım teşhisi), `campaign_germany` (makro üretim eklendi), `repro_arrow` (breakout yolu artık "sızma" sayılmaz), `repro_diag` (eksik `quit` giderildi). Hepsinin güncel sonuçları yukarıda.

## v0.17 — HOI4 "offensive line" mantığıyla OK (arrow) yeniden yazıldı, savaş planı bilgi kutusu kapatılabilir
**Kullanıcı geri bildirimi:** (1) "Savaş planları bilgi kısmı ekranı kapatıyor." (2) "Ok hiç çalışmıyor: cepheden ok çizince tüm birlikler tek sıra oraya yürüyor, ana hattan kopup pocket yiyor; saldırı sonu oku çizince aynısı, üstüne hepsi o noktaya çıkarma atıyor."

**Web araştırmasından (HOI4 wiki + bitmode "Battle Plans" Episode IV–VI + dev diary) çıkan kurallar:**
- *Front line* sınır illerine bölünür; cephedeki birlikler **tehdide göre ağırlıklandırılmış** dağıtılır, her ilde en az 1 birlik hedeflenir, fazlası ağırlığa göre yayılır; cephe değişince hat kendini yeniler ve birlikler "front shuffling" ile boşluğa kayar (bizde `_place_front` + 2 saatlik `_maintain_one`).
- *Offensive line* bir **yol değildir**: cepheden hedef çizgisine uzanan bir **alan/koridor**dur. Birlikler cephede kalır, **yalnızca komşu düşman illerine saldırarak** ilerler; hedef il seçiminde **anti-stack** vardır (aynı ile yığılma cezalı → saldırı cephe genişliğine yayılır). Alınan katmanın ardından koridor kendiliğinden ilerler, plan hedefe varınca durur (yeni "Uygula" gerekir).
- *Spearhead* tek il genişliğinde dar saldırıdır; destek piyadesi ayrı hat ister. Düşman topraktan **sızma yok**: ilerleme = savaş kazanıp ele geçirme.
- *Planlama bonusu* yalnızca başlangıç hattında bekleyen birliklerde birikir (zaten uygulanmış).

**Yapılanlar:**
- **Ok = saldırı koridoru (`world.gd`: `cmd_order_arrow`, `_tick_arrow` baştan):** hedefe **kara ile** bağlı en yakın kendi ili bulunur (`_land_chain`, BFS) ve cepheden hedefe koridor kurulur; deniz aşırı hedefe ok çizilemez (hata mesajı: Nakliye kullan) — **çıkarma yok**. Koridor 1 il genişletilir (`wide`), birlikler **atılış tabanı** illerine (hedefe komşu kendi illeri, `_arrow_slots`) cephe boyunca eşit yayılır, hazır olanlar komşu katman illerine **yayılarak** saldırır (`_pick_arrow_target`, anti-stack). Düşman topraktan yürüyüş/sızma tamamen kaldırıldı; güvenli kara yolu yoksa birlik yerinde bekler (`_send_safe`). Koridor kara bağlantısını yitirirse 72 saat sonra emir kendiliğinden kalkar.
- **Hat önce tutulur (`_assign_units`):** düşman yakınındaki (tehditli) her cephe ili en az 1 birlik korur; ok yalnızca bunun üstündeki birlikleri (en az havuzun %25'ini) alır. Ok kotası varsayılan %60 → %40.
- **Parçalı saldırı yasağı korundu:** hazır konumdaki birlikler yarıyı geçince ya da 48 saat dolunca atılış; geri kalanlar yürümeye devam eder, saldırı bitince yeniden toplanır.
- **Arayüz:** "SAVAŞ PLANLARI" uzun yardım metni artık **varsayılan kapalı**; başlıktaki **"? Bilgi"** düğmesiyle açılıp kapanır. Plan çizerken yalnızca kısa yönerge görünür.
- **v0.17.1 (ekran görüntülerinden):** ok birlikleri sınırda tek ilde 25–30'luk yığın yapıyordu → bir ilde en fazla `MAX_PER_PROV` birlik kalır, fazlası boş atılış yuvalarına/gerideki illere dağılır. Saldırı hedefi seçerken **birden çok kendi ilimizle komşu** il tercih edilir (ince girinti/salient açmamak için; Maastricht/Arlon "kuşatıldı" uyarılarının nedeni böyle girintilerdi).
- **Test:** `tests/repro_arrow.gd` (Panzergruppe oku, 14 gün; sızma/çıkarma/pocket sayar). Bu ortamda Godot çalıştırılamadığı için v0.17 kodu **statik gözden geçirildi, çalıştırılmadı**; ilk açılışta konsol hatası çıkarsa gönder.

## v0.16 — Savaş öncesi taarruz planı (HOI4), parçalı saldırının sonu, muharebe genişliği, yedek toplanma
**Kullanıcı geri bildirimi:** (1) "Oto savunma hattı çizmeme rağmen savaş başlamadığı sürece sınır arkasındaki birlikler yerinde kalıyor, hatta gelmiyor." (2) "Almanya ile benelux'te ilerlemek yerine geriledi ve kaybettim." İkisinin de kökü bulundu ve giderildi.

- **Savaş ÖNCESİ taarruz oku (HOI4 Fall Gelb akışı):** Ok artık **barış döneminde tarafsız ülkeye de çizilebilir** (Benelüks hedefli). Ok birlikleri hedefin sınır arkasındaki en yakın kendi ilinde toplanır (`_border_staging` — Sedan Fransa sınırında olduğundan Panzerler Nisan boyunca Trier hattına yürür), planlama bonusu biriktirir; savaş ilanı gelince **aynı plan kendiliğinden uygulanır** (tarafsız toprağa girilmez, bloke kalkmadan ok ateşlemez). Bu, testin kazanması ile oyuncunun kaybetmesi arasındaki görünmez farktı: kazanan akış planları Nisan'da kuruyordu.
- **Parçalı saldırı yasağı (grup atılışı):** Ok "attack" durumuna geçse bile hazir birliklerin en az yarısı hedef sınırında oluncaya (ya da 36 saat gecince) kadar atılış yapılmaz; uzaktaki birlikler yalnızca etape yürür, hedefe tek başına girmez. Tek birlik 1v8 intihar saldırıları tarihe karıştı. Atılan birliklerde %30 org tabanı vardır (org 0.04 ile birlik ateşe gönderilmez).
- **Toplanma kilidi giderildi:** Hedefe zaten komşu birlikler etapeye geri çağrılmıyor; toplanma sayacı komşu konumu da sayıyor. `_send` güvenli yol absurt detur veriyorsa (21 illik müttefik toprak turu) doğrudan yürüyüş kullanır.
- **Muharebe genişliği iki tarafı da sınırlar (HOI4 combat width):** Savunucu da en fazla width×2 tümenle savaşır; 12-24 tümenlik yığın artık yenilmez kale değil — savunmada yayılım kazanır (saldırgan zaten width ile sınırlıydı).
- **Ok bitince cephe yutma:** Ok hedefini alınca birlikler emirsiz kalmaz; ordunun başka hat emri yoksa kazanılan ileri hatta otomatik savunma hattı kurulur (karsi taarruz karşısında hat boş kalmaz).
- **Sınır hattına yürüyüş + yedek toplanma:** (1) Şikâyetin ilk yarısı: hat kurulduğunda birlikler yürüyerek geliyordu, ama slot bulamayanlar "atanmış" görünüp yerinde donuyordu — artık yedek havuzuna döner ve **cephe gerisinde toplanır** (HOI4 reserve staging; test: Alp Ordusu Nice'tan Reims-Sedan hattına çıktı). (2) `_place_front` slot kalmayan birlikleri `unplaced` olarak bildirir.
- **Tek hat emri kuralı (HOI4):** Orduya yeni hat çizilince eski hat emri kaldırılır (ok ve toplanma korunur) ve oyuncu mesajla bilgilendirilir ("eski hat kaldırıldı").
- **Ok varsayılan kotası:** 2-4 tümen yerine ordunun ~%60'ı (en az 4) — 4 tümenlik parça taarruz 18 savunmacıya yenilip geri çekilme sarmalına giriyordu. "Uygula" sürerken ok, kotasını hat emirlerinden de çeker (HOI4: taarruz önceliklidir).
- **Doğrulama (Godot 4.4.1 headless, hilesiz — iki taraf da aynı kurallar):** `tests/campaign_germany.gd` 3/3 zafer (Paris 52-55. gün, Fransa kapitülasyonu); `tests/campaign_france.gd` hat 20+ gün kayıpsız, Paris 99.7. gün, komut hatası 0; `repro_casual_ger` plan akışı: Almanya artık çökmüyor (60 günde -2 birlik, önceki: -30); `iberia_smoke`, `save_load_west`, `repro_walk` geçti. Yeni teşhis testleri: `repro_casual_ger.gd`, `repro_walk.gd`, `repro_diag.gd`, `repro_gpz.gd`, `repro_overlap.gd`.

## v0.15 — Barış dönemi sınır hattı (tarafsız ülke sınırına savunma hattı), Fransa kampanya testi, kapitulasyon düzeltmesi
**Sorun:** Savaş açmadan bir ülkenin sınırına hat çizilemiyordu; Fransa ile oynarken Belçika-Hollanda sınırı boş kalıyordu (Almanya sınırı kontrol bazlı olduğu için çizilebiliyordu, tarafsız Benelüks sınırı değil).
- **Tarafsız sınır hattı (HOI4 border front):** "Oto Savunma" ve "Savunma Hattı" artık **barış döneminde de** tarafsız/dış ülke sınırında çalışır. Dokunduğunuz ülkenin sınırının tamamı seçilir (Belçika hattı Dunkerque'ten Verdun'a tek komponent; Alman hattına karışmaz). Hattı emirleri `neu/owner` taşır; birlikler sınır boyunca konuşlanıp **siper kazanır** (testte 26 tümenin 25'i 9 Mayıs'a kadar sınırda).
- **Hat yerinde savunur (held):** Tarafsız ülke savaşa girince (toprak müttefik olur) düşman değene kadar hat yerinde kalır; düşman değince gerçek cephe gibi davranır, duraklar düşerse normal cephe takibine döner.
- **Dyle hareketi:** Belçika/Hollanda müttefik olunca onların toprağına hat çizilebilir (test doğruladı: 1. Ordu Hollanda içine yeni hat kurdu). Tarafsızlık güvencesi: taarruz hedefi seçimi bloke/tarafsız illeri asla seçemez; işgal edilemez.
- **Harita çizimi:** savunma hattı çizgileri artık tarafsız sınırlara da çiziliyor (`_front_segs_for any_foreign`); manuel çizim ön-snapi de tarafsız sınırı kabul eder.
- **Kapitulasyon düzeltmesi (VP):** teslimiyet havuzu ve işgal oranı artık yalnızca **kendi (başlangıç) şehirlerini** sayar — savasa giren Benelüks'ün düşmesi Fransa'yı tek başına teslim ettiremezdi (eskiden Paris Fransız elindeyken Brüksel/Amsterdam işgaliyle kapitülasyon tetiklenebiliyordu). Çökme eşiği de kendi illeri üzerinden sayılır (müttefik katılımı tepe değerini şişirmesin). Almanya kampanyası yeniden doğrulandı (9 koşuda 7 zafer, Paris ~54-61. gün düşüyor).
- **Yeni test:** `tests/campaign_france.gd` — Fransa ile oynar: barışta Belçika sınırına hat çizimi → konuşlanma → 10 Mayıs ilanı → held hat savunması → Dyle hareketi → uzun savunma savaşı. Tüm komutlar hatasız.
- **Not:** v0.14 paketinde `world.gd` satır 768'de `_fr_cache[side] = [hour, out]` yazımı görüntüleyicide bozuk görünse de dosya sağlamdır; bu sürümde Godot 4.4.1 headless ile tam proje yüklemesi 0 script hatası verir.

## v0.14 — YZ/ikmal düzeltmeleri, HOI4 teslimiyet limiti (VP kapitulasyonu), gerçek Godot testi
**Bu sürüm Godot 4.4 headless ile uçtan uca test edildi:** Almanya ile Benelüks → Sedan → Paris → Fransa kapitulasyonu otomatik kampanya testiyle doğrulandı (`tests/campaign_germany.gd`, kazanma oranı ~%70; İber gerileme testi ve kayıt/yükleme testi de var).
- **KRİTİK PARSER HATASI:** `world.gd load_data()` içinde `scn` parametresiyle aynı adlı yerel değişken çakışması (v0.13 açılışını blokluyordu) giderildi.
- **Garip Savaş ihlali:** savaş ilanından önce Fransa YZ'si birlik düzeyinde Ren havzasını istila edebiliyordu (21 il!). Artık `ai_hold_fire` sürerken YZ komşu taarruzu yapamaz; ayrıca **savunan taraf** (meta `aggressor`'ın karşısı) birlik düzeyinde düşman toprağına taarruz etmez, kendi toprağına giren düşmanı temizler. Stratejik taarruz eşiği savunanda 2.6'ya çekildi. İber'de (aggressor tanımsız) davranış değişmez.
- **Ok (battle plan arrow) yürüyüşü:** hedefe komşu kendi ili yoksa (savaş başında normal durum) uygulanan planın birlikleri artık oku takip ederek hedefe **yürür**; yol üzerinde muharebe otomatik başlar. Güvenli kara yolu kesilse bile birlikler düşman hattından sızarak etape/hedefe ulaşır (Sedan kilitlenmesi giderildi).
- **Ok ataması hazırlık ağırlıklı:** org'u düşük/ikmalsiz/kuşatılmış birlikler ok kotalarını işgal edip taze ihtiyatı bloklamayıp en son tercihe alır.
- **Org-0 kilidi:** sürekli baskı altındaki birlikler dinlenemediği için hiç toparlanamıyordu; artık savaş/yürüyüş halinde de kismi org yenilenir (%30 hız).
- **İkmal dayanıklılığı (HOI4):** geri çekilen tek tüme kalıntısı ikmal hattını kesemez (güç eşiği); zapt edilen toprakta **96 saatlik yerel ikmal tamponu** (min %35) — kirilim (breakthrough) sonrası takip mümkün; kusatma sayımı veriye taşındı (`pocket_grace`, Batı'da 48 sa).
- **HOI4 teslimiyet limiti:** işgal edilen **zafer noktası (şehir rank) oranı** meta `capitulation` eşiğini geçince taraf kapitule eder (Batı: Müttefik %42, Almanya %50; baskente +8 VP ağırlığı; savasa giren Benelüks Müttefik havuzuna sayılır). İber'de kural kapalı (eski çökme kuralları aynen).
- **Baskent koruması YZ:** düşman baskente ≤3 hamle yaklaşınca en yakın ordu taarruzdan çekilip yarık cepheyi kapatır (Fransa Paris'i savunur).
- **Tarihi denge:** Almanya 92 → 136 tümen (3./4. dalga `ger_inf2`, HOI4 Batı'da ~141); Maginot eyalet savi 4, Siegfried 3, Liège-Namur 1 (eyalet `fort` alanı ilk kez kullanılıyor); Belçika/Hollanda tümenleri 1940 zafiyetine çekildi (HOI4'te günler içinde çökerler). Batı cephe genişliği 8 (İber 6).
- **Testler:** `tests/campaign_germany.gd` (Almanya kampanyası), `tests/iberia_smoke.gd`, `tests/save_load_west.gd` — `godot --headless --path . --script tests/<dosya>.gd`.

## v0.13 — BATI CEPHESİ 1940 (yeni senaryo), diplomasi, zırh tümenleri, Maginot
**Senaryo:** Almanya ↔ Fransa (+ İngiliz seferi kuvveti BEF, Belçika, Hollanda, Lüksemburg). İki taraf da oynanabilir. Harita: kullanıcının gönderdiği MapChart Batı Avrupa haritalarından (ince = il, kaba = eyalet) üretildi — 312 il, 41 eyalet, Fransa + Benelüks + batı Almanya, İsviçre/İtalya/İspanya kenarları geçilemez. Almanya'nın başkenti Berlin harita dışında kaldığı için doğu kenarındaki ("Berlin") il merkez/ikmal kaynağı olarak kullanılır.
**Diplomasi (üst bar → Diplomasi):** Belçika, Hollanda ve Lüksemburg başlangıçta **tarafsız** (haritada sarı/turuncu/pembe, girilemez). Almanya **Savaş ilan et** (15 SG) → ülke Müttefik tarafa geçer, sınırları açılır, ordusu (Belçika 18, Hollanda 12 tümen) belirir ve YZ kontrolünde bir ordu olarak kurulur. Fransa savaş ilan edemez. Yapay zekâ Almanya'sı **10 Mayıs 1940'ta** otomatik ilan eder; o tarihe (veya ilk ilana) kadar iki YZ de yalnızca savunur ("Garip Savaş"). Fransa/İngiliz birlikleri ilan öncesi Benelüks'e giremez.
**Zırh tümenleri:** yeni birlik sınıfları (`cls` in templates): `arm` (Panzer, DLM, DCR, İngiliz Matilda tugayı), `mot` (motorlu), `fort` (kale garnizonu), `inf`. Zırh ova/tepelikte güçlü (`terrain_att_arm`), orman/dağ/şehir/bataklıkta zayıf; açık arazide galip gelince **ezme** (savunanın org kaybı artar); zırh + piyade birlikte saldırınca **birleşik silahlar** +%10; zırh teknolojisi zırh sınıfına ek +%5/seviye; zırh tümenleri eğitilirken piyade değil **ZIRH teçhizatı** (üretim hattı) harcar (`eqt`, `man`, `days` şablon alanları). Sayaçlarda zırh küçük tank, kale küçük kare simgesiyle görünür; muharebe panelinde zırh payı, birleşik silah ve bunker satırları var.
**Bunker / Maginot:** il verisinde `bunk` (0–5). Savunma çarpanına `bunker_per_level` (0,18/seviye) eklenir; zırh saldırısı `arm_vs_bunker` kadar zayıflar, kale garnizonları bunker bölgesinde ek savunma kazanır. Maginot (Metz, Bitche, Sarreguemines, Verdun-Fermont) 4–5, Siegfried 2–3, Liège/Namur/Anvers 3–4, Ardennes/Sedan sadece 1. Haritada ▣N rozetleri (yakınlaşınca). Bölge bilgisinde "Bunker N" yazar.
**İngiltere desteği (Milli → Kararlar):** İngiliz piyade tümeni (Cherbourg), zırhlı tugay (Le Havre), RAF desteği, **Belçika savaştaysa Anvers çıkarması**; BEF birlikleri her yerde (Fransa + Benelüks) kullanılır. Alman tarafı: Fallschirmjäger hava indirme (Belçika/Hollanda savaştayken), Panzer ve Luftwaffe programları. Ayrı Milli Hedef ağaçları (Maginot garnizonu, DCR/DLM, Sichelschnitt, Panzer programı…).
**Zafer:** Paris düşünce Fransa hükümeti 1 kez taşınır; ikinci başkent kaybı veya bölge sayısı zirvenin %50'sinin altına inerse Fransa çöker. Almanya zirvenin %35'inin altına inerse çöker. Süre sonu 1 Ocak 1941: puan farkı %12'den azsa beraberlik.
**Teknik:** veri klasörleri `data/<senaryo>/` ve `assets/maps/<senaryo>/` oldu; `world.load_data(scn)`; senaryo metinleri/ayarları `data/<senaryo>/meta.json` (başlık, taraf adları/bayrakları, tarafsız ülkeler, kararlar, çöküş eşiği, `deploy:false`, `ai_tank_w` …). Harita üretim hattı: `tools/wf_common.py, wf_cities.py, wf_rivers.py, build_west_a.py, build_west_b.py`, senaryo verisi `tools/build_west_data.py`, doğrulama `tools/validate_west.py`, sınırlar `python3 tools/build_borders.py west neutral .`.
**Test notu:** Godot bu ortamda çalıştırılamadığı için v0.13 ilk kez senin makinende denenecek; hata olursa konsol çıktısını gönder, sırayla düzeltiriz. Denge sayıları (zırh güçleri, bunker, Almanya/Fransa üretimi) ilk tahmindir.

## v0.12 — Planı Uygula (execute), saldırı tarzları, YZ kontrolü, toplanma hattı, gerçek planlama bonusu
**Plan Kontrolü satırı (alt panel, ordu seçiliyken):**
- **▶ Planı Uygula / II Durdur (HOI4 execute battle plan):** taarruz hattı ve ok emirleri artık **uygulana kadar ilerlemez**; bekleyen birlikler cephede **planlama bonusu** biriktirir. Uygulama sırasında bonus savaşta harcanır; Durdur'da yeniden birikir. Savunma hatları Uygula gerektirmez.
- **Tarz (HOI4 stances):** *Dikkatli* (org şartı %62, 18 saat dinlenme — az kayıplı, yavaş), *Dengeli* (%50, 12 sa — normal), *Agresif* (%38, 6 sa — hızlı, ısrarlı). Uygulama sürerken değiştirilebilir.
- **YZ Kontrolü (HOI4 AI activation):** orduyu yapay zekâya ver — planını kendisi uygular (tarzına göre), boşlukları yedek/ordusuz birliklerle doldurur, emri yoksa en yakın cephe sektörüne savunma hattı kurar. Tekrar basınca kontrol sana döner (plan duraklar).
- **Toplanma (HOI4 fallback line):** cephe gerisinde ikinci savunma hattı — kendi bölgelerine dokun, birlikler orada siper kazanır, taarruza katılmaz (kota: bölge başına 1). Cephe kaydursa da hattı korur, düşman ele geçirdiği durakları düşürür.

**Planlama bonusu (HOI4 kuralları):** bonus yalnızca plan **uygulanmıyorken** birikir (saatte +%0,5); üst sınır +%30 + komutan saldırı becerisi ×%2 (+%5 mareşal varsa). Savaşırken saatte −%0,4 erir, yürürken −%0,3. Uygulama bekleyen ordu panelde **"Plan +%XX"** olarak görünür; kartlarda **▶** (uygulanıyor) rozeti, haritada duraklatılmış taarruz emri **sari II** işareti taşır. Uygulanan planların okları haritada akar; duraklatılanlar soluk ve statiktir.

**Her iki yapay zekâ da aynı mekaniklerle oynar:** rakip YZ ana taarruz ordusunu **Agresif**, ikincil orduları **Dengeli** tarzla uygular, oklarını otomatik uygular; savunmadaki ordularını bekletip bonus biriktirir. Senin YZ'e verdiğin ordular da aynı döngüdedir. Sağ tık / uzun bas saldırı oku **anında uygulanır** (planı beklemez).

Eski kayıtlar yüklenir: düşman orduları otomatik uygulama moduna geçirilir, senin orduların "Beklemede" başlar — Planı Uygula ile taarruzu başlat. Yeni ikonlar: `python3 tools/gen_plan_icons.py` (plan_exec, plan_fallback).

## v0.11 — üretim hatları, hava savaşı ve görevler, ekipman, stratejik YZ
**Üretim (üst bar → Üretim):** askeri fabrikalar 6 hatta atanır: Piyade Teçhizatı, Topçu, Zırhlı, Avcı, Yakın Destek, Bombardıman. Her hattın **verimi** zamanla artar (≈4 ayda tam), hatta fabrika eklemek verimi düşürür, hat boşalırsa verim yavaş düşer. Çıktı = fabrika × oran × verim × çelik × teknoloji × (1 − bombardıman hasarı). Başlangıçta tüm fabrikalar piyade hattında (eski davranış). Yeni fabrika boşta kalır; hatta sen atarsın.
**Ekipman savaşa girer:** topçu stoğu saldırıya (+%15) ve savunmaya (+%8), zırhlı stoğu açık arazide saldırıya (+%12) bonus verir; stok savaşan birlik sayısıyla her gün tükenir (topçu/zırh/piyade). Piyade teçhizatı kıtlığı her iki yönde de çarpanı düşürür.
**Hava savaşı (üst bar → Hava):** uçaklar stoktan **kanat**a (12 uçak) dönüşür; kanat bir **üs**e (hava alanı olan kendi eyaletin; alan başına 24 uçak) bağlıdır ve menzildeki bir **bölge**de **görev** yapar:
- *Hava Üstünlüğü* (avcı): bölgede üstünlük payı oluşturur, rakip avcılarla çarpışır, kayıp verir/verdirir. Üstünlük karadaki savaşa ±%20 yansır.
- *Yakın Hava Desteği* (destek/bombardıman): bölgedeki muharebelerde saldırı ve savunmaya +%35'e kadar bonus.
- *Bombardıman* (bombardıman): düşman bölgesinde **Fabrikalar** (üretim ve inşaat çıktısını düşürür) ya da **Altyapı** (hareket ve ikmal) hasarı; hasar günde %3–4 onarılır. Rakip avcılar ve uçaksavar uçak kaybettirir; kötü havada etki düşer.
Kanatlar stoktan otomatik takviye olur; deneyim kazanır. Üs ele geçirilirse kanat başka üse çekilir ya da dağılır. Harita: kanat simgeleri (görev rengiyle), üstünlük halkası, yeni **Hava** harita modu. İnşa panelinde yeni **Hava alanı** (en çok 3 seviye). Eski "Hava Kanadı Kur" kararı kaldırıldı.
**Olaylar:** Alman/İtalyan/Sovyet yardımı artık uçak, topçu ve zırh da getirir.
**Stratejik YZ:** (1) her ordu için **yerel güç oranı** ve en zayıf hedef/kuşatma potansiyeli ölçülür; (2) tek bir **ana taarruz ordusu** (kampanya: 6 gün saldırı, 5 gün dinlenme) seçilir, diğerleri savunur, çok üstün ordular ikincil taarruz yapar; (3) ana orduya diğer ordulardan **yedek kaydırılır** (kuvvet yığma) ve zayıf/kuşatılabilir hedefe saldırı oku çekilir; (4) tehdit altındaki eyaletlere **tahkimat**; (5) YZ üretimi ihtiyaca göre dağıtır (nadiren, verim kaybetmemek için); (6) YZ hava kanatları kurar, avcı+destek ana taarruz bölgesine, bombardıman en değerli düşman fabrikasına gider.
Yeni ikonlar: `tools/gen_plan_icons.py`.

## v0.10 — manuel emir, savaş temposu, zafer koşulları
- **Manuel emir:** sağ alttaki **Manuel emir** (ordusuz birlikler için de) ve ordu seçiliyken plan panelindeki **Manuel** butonu. Açıkken üstte kırmızı şerit çıkar; tekli/çoklu birlik seç → hedef bölgeye dokun: düşman bölgesi = saldırı, dost bölge = yürüyüş. Birlikler planın dışına çıkar, sayaçta turuncu **M** rozeti görünür. **Plana Dön** seçili birlikleri bağlı oldukları plana geri verir.
- **Savaş neden hızlı bitiyordu?** (1) Hız 4 = 80 saat/sn idi: 986 günlük savaş ~5 dakikada (hız 5'te ~100 sn) bitiyordu; sürenin dolmasında bölge sayısı çok olan taraf (Milliyetçiler 130/107) kazanıyordu. (2) YZ tüm cepheyi birden taarruza sokabiliyordu. (3) Başkent düşünce savaş anında bitiyordu.
  - Yeni hızlar: 3 · 8 · 20 · 48 · 120 saat/sn (tüm savaş: hız 3'te ~20 dk, hız 5'te ~3 dk). Hız ve gün sayacı üstteki durum satırında.
  - YZ: aynı anda en fazla ordularının ~%34'ü taarruz eder, oran eşiği 1.25 → 1.6.
  - Taarruz: `ATTACK_ORG` 0.35 → 0.5; son muharebeden sonra `ATTACK_REST` = 12 saat dinlenme.
  - Başkent düşerse hükümet en güvenli büyük şehre taşınır (siyasi güç -%40, moral düşer); en fazla 2 kez (Madrid → Valensiya → Barselona), sonra başkent düşerse savaş biter.
  - Süre sonu (1 Nisan 1939): puan = bölge + 3×şehir rütbesi + başkent; fark %12'den azsa **beraberlik**.
  - Başlangıç takviyesi 2.0 → 1.7 birlik/cephe ili (`START_UNITS_PER_FRONT`).

## v0.9 — hazırlık ekranı, ordu birleştirme, muharebe balonu
- **Duraklı başlangıç:** taraf seçince oyun duraklatılır, üstte "Hazırlık — Başlasın mı?" kutusu çıkar (Başlat ▶ · Hızlı kur (AI) · Tarihî ordular). Oyuncu tarafında hazır ordu/komutan/emir yoktur; cepheleri birlik birlik kendin kurarsın. Hız düğmelerinden biri de oyunu başlatır. Rakip taraf kendi ordularıyla başlar.
- **Cepheye yakın konuşlanma:** karadan ulaşılabilen ve cepheden >2 il uzaktaki birlikler cepheye yaklaştırılır. Cephe uzunluğuna göre takviye: cephe ili başına hedef 2 birlik (`START_UNITS_PER_FRONT` in world.gd) — en boş/tehditli cephe illerinden başlayarak. Ada/Afrika gibi karadan ulaşılamayan birlikler yerinde kalır.
- **Çoklu ordu seçimi:** farklı ordulardan birlik seçince sol panelde seçili tüm ordular listelenir (renk, seçili/toplam, **Ana** = hedef ordu, **Seç**), altta **Birleştir** düğmesi: tüm birlikler ana orduya geçer, diğer ordular kaldırılır (ana ordunun adı/komutanı/emirleri korunur; ana ordunun emri yoksa diğerinin emirleri devralınır).
- **Muharebe balonu (HOI4):** yuvarlak balon — saldıran payı dilim olarak dolar, ortada çapraz kılıçlar, altında yüzde, yanlarda birlik sayıları. **Balona dokununca** sağda ayrıntı paneli açılır: gidişat, ateş gücü ve etkin hasar, cephe genişliği, faktörler (arazi, nehir, tahkimat, siper, hava durumu, hava desteği, komutan/mareşal, planlama bonusu, ikmal, organizasyon, genişlik) — yeşil sizin lehinize, kırmızı aleyhinize — ve her iki tarafın birlik listesi (Org/Can/Moral/İkmal).

## v0.8.1 düzeltmeleri (ilk oyun testi geri bildirimi)
- **Uyarılar oyunu durdurmaz:** sağ üstte küçük bildirim, 7 sn sonra kendiliğinden kapanır, aynı tür 15 sn'de bir gösterilir. Kuşatma uyarısı oyun içinde en fazla 2 günde bir ve toplu çıkar. "Şehir kaybında duraklat" seçeneği varsayılan kapalı.
- **Sahte kuşatmalar azaldı:** kara yolu kesintisi 12 saat sürmeden birlik "kuşatılmış" sayılmaz; günlük log tek satıra indi.
- **Boşluklar:** yalnızca gerçekten tehdit altındaki (düşman birliği yakınındaki) boş iller "!" sayılır; hat bakımı 6 → 2 saatte bir, böylece zaferden sonra arkada kalan boşluklar yedek/kanat birlikleriyle hızla kapanır.
- **Hat soyulmaz:** taarruz hattında, o ilde kalan başka birliği olmayan (tek tutucu) birliklerin eşzamanlı saldırısı hat uzunluğunun %20'si + yedek/kanat birlikleri kadarla sınırlıdır. Yığılı illerden (2+ birlik) serbest saldırılır.
- **Kanat koruması yalnızca fazla birlikten** ayrılır (hat açık bırakılmaz).
- **Ordu ülke çapında yürümez:** yerleştirmede orduya yakın illere öncelik verilir.
- **Görsel sadelik:** taarruz okları ≤6 geniş dilim, seçili olmayan ordularınki soluk/ince; tam yanıp sönen "!" yalnızca seçili ordu için.

## v0.8'de yeni — savaş planı baştan (HOI4 kuralları), arayüz, harita modları
**world.gd — savaş planı yeniden yazıldı** (`cmd_*` isimleri korundu, gövdeler yeni):
- **Tüm cephe kapsaması:** `cmd_order_front` artık sektör değil, ordunun bağlı olduğu **tüm sınır bileşenini** (`frontier_component`) kapsar; ordu hattaki tüm illere eşit dağıtılır. Aynı ordunun üst üste binen hat emri yenisiyle değişir (savunma ⇄ taarruz).
- **Yığılma:** `_place_front` bir ilde en fazla `MAX_PER_PROV` (4) birim koyar; `occupied` sözlüğü diğer orduların (ve yoldaki) birliklerini de sayar.
- **Boşluk tespiti:** atanamayan ve kimsenin birliği olmayan iller `o["gaps"]`'a yazılır → haritada kırmızı yanıp sönen **!**.
- **Taarruz:** yeni `_tick_attack_orders` **her oyun saati** çalışır. `org ≥ ATTACK_ORG (0.35)`, moral ≥ 25, ikmal ≥ 0.3 olan hat birlikleri karşılarındaki **en zayıf** düşman iline aynı anda saldırır (aynı hedefe odaklanma eğilimi). İl alınınca (`attack_target = -1`) bir sonraki tick'te komşu düşman ili otomatik seçilir → ilerleyen birlik durup kuşatılmaz. Planlama bonusu eskisi gibi birikir.
- **Kuşatma:** yeni `_check_pockets` (6 saatte bir + günlük). Her birliğin kendi **başkentine veya limanına kesintisiz kara yolu** (BFS) yoksa `pocketed` olur, ikmali kesilir (yerel eyalet stoğu varsa %50). Başlangıçta yalnızca Granada cebi kuşatılmış sayılır (tarihî).
- **Kanat koruması:** taarruz hattında birliklerin ~%20'si (en savunmacı olanlar) `flank` rolüyle hattın yanlarına/gerisine yerleşir; haritada turkuaz kalkan, sayaçta **K** rozeti.
- **Ordu grupları + Mareşal:** `army_groups` (kayda dahil). `cmd_ai_cover` önce orduları gruplara (1–3), cepheyi **gruplara orantılı**, sonra gruptaki ordulara böler (boşluk yoksa kalmaz; eksikse kaç birlik eksik olduğunu söyler). Mareşal gruptaki tüm birliklere komutan puanının yarısı kadar saldırı/savunma bonusu verir.
- **AI doldur** (`cmd_fill_gaps`): ordusuz ve yedek birlikleri en yakın boşluğa çeker.
- **Sağ tık / uzun bas:** seçili ordu + düşman bölgesi → `cmd_quick_attack` (saldırı oku, seçili birlikler sabitlenir). Seçim yokken uzun bas → ilin birlikleri ve ordusu seçilir.

**ui.gd:** HOI4 üst bar (solda bayrak/tarih/hız, ortada SG·İG·Teçhizat·Fabrikalar·Hava, sağda Hedefler·İnşa·Araştırma·Diplomasi·Menü; dar ekranda ikon-yalnız), **sekmeli sol panel** (Birlikler / Emirler / Komuta), alt ortada **büyük ikonlu Savaş Planları**, "Bitir/İptal" büyük butonlar, ordu kartları, ordu grubu/mareşal seçimi. Diplomasi ekranı şimdilik savaş durumu özeti (ayrı diplomasi sistemi yok).
**overlay.gd:** büyük kavisli taarruz okları (chevron akışı), kalın ordu renkli savunma hattı, kırmızı kesikli yanıp sönen ulusal cephe, kuşatma halkası, kanat kalkanları; çizim ~30 FPS ile sınırlı (mobil).
**map_view.gd:** modlar `Siyasi · Arazi · İkmal · Hava Durumu` (+ Kaynak · Nehir · Dağ · Altyapı). İkmal modunda kuşatılmış bölgeler mor.
**main.gd:** simülasyon kare başına 9 ms bütçeyle koşar (yüksek hızda donma yerine yavaşlama).
Yeni ikonlar: `python3 tools/gen_plan_icons.py`. Kayıt eski v0.7 kayıtlarıyla uyumludur (gruplar boş başlar).

> Not: bu sürüm Godot'ta çalıştırılarak denenmedi; kod statik olarak (kapsam/çağrı kontrolü) doğrulandı. İlk açılışta çıkan hata mesajını gönderirsen hemen düzeltirim.

## v0.7'de yeni — savaş planı sistemi baştan (HOI4 mantığı)
**Sorunlar:** şehirde yığılı birlik hatta gitmiyordu; saldırı hattında sadece o noktadaki birlikler ilerliyordu; her ordu tüm cepheyi tek başına kapatmaya çalışıyordu.
**Yeni sistem:**
- Bir ordu birden çok **emir** taşır: **Savunma hattı**, **Taarruz hattı**, **Ok** (yoğun saldırı). Emirler sol panelde listelenir.
- **Hat emirlerinde ordunun TÜM birlikleri hattın tüm bölgelerine eşit yayılır** (bölge başına 1–4, tehdide göre ağırlıklı). 13 birimlik şehir yığını artık hatta dağılır; yedek diye şehirde birlik kalmaz.
- **Taarruz hattı:** hattaki *bütün* birlikler karşılarındaki en zayıf düşman bölgesine aynı anda ilerler (org ≥ %45, ikmal, moral yeterliyse). Cephe uzayınca/kayınca hat otomatik güncellenir, birlikler yeni sınır bölgelerine kayar.
- **Ok (mızrak ucu):** seçilen sayıda en uygun birlik (güçlü ve yakın) önce hazırlık noktasında toplanır, **planlama bonusu** birikir (en çok +%30), sonra birlikte saldırır. Hattın asgari ihtiyacı korunur; **Ö (öncelikli)** hattan da birlik çekebilir.
- **Birlik ekle/çıkar:** emir satırında **− / +** (yapay zekâ en uygun birliği seçer), **Oto** (karar yapay zekâda), **Ekle** (seçili birlikleri bu emre sabitler), **Çıkar** (sabitlemeyi kaldırır), **Sil**. Başka ordudan birlik katmak için birlikleri seç → **Orduya kat**.
- **Oto savunma / Oto taarruz:** tek dokunuşla *ordunun gücüne yetecek* cephe sektörünü seçer (boşluk bırakmamak için).
- **AI tüm cephe:** yapay zekâ cephenin tamamını (denizden denize) birlik sayısına göre **sektörlere böler**, her orduya bir sektör verir, ordusuz birlikleri en yakın orduya katar. Birlik yetiyorsa **boşluk kalmaz**; yetmiyorsa kaç birlik eksik olduğunu söyler. **AI doldur:** seçili ordunun eksiğini ordusuz/yedek birliklerle kapatır.
- Boşluklar haritada yanıp sönen kırmızı **!**; taarruz hatları kırmızı titreşimli çizgi ve bölge başına ok; savunma hatları ordu renginde.
- Birlikler kendi toprağından yürür; düşman bölgesinden geçmez.
- **Yapay zekâ rakip** aynı sistemi kullanır: cepheyi sektörlere bölüp kapatır, gücü yeterliyse (birlik/bölge ≥ 1,25) tüm hatta periyodik taarruz eder, fazlası varsa zayıf noktaya ok çizer.
- Araştırma notu (HOI4): birlikler emre atanır, cepheye eşit yayılır; taarruz hattı atanmış birlikleri ilerletir; planlama bonusu bekleyen birliklerde birikir — bunlar buraya uyarlandı.

## v0.6'da yeni — deniz, olaylar, rehber
- **Deniz nakliyesi:** Seçili birlikler → sol panelde **Nakliye (deniz)** → yeşil limana dokun. 24 liman bağlantısı (Ceuta/Tetuán/Larache/Melilla ↔ Cádiz/Algeciras/Málaga/Almería/Murcia, Palma/Mahón/Ibiza ↔ Valensiya/Barselona/Alicante/Tarragona, Kantabri kıyısı). Her bağlantıda günde 3 birlik; düşman limana **çıkarma** org kaybettirir (%25). Yoldaki birlikler haritada gemi olarak görünür, savaşamaz.
- **Deniz kontrolü:** 4 bölge (Boğaz, Alborán, Balear, Kantabri). Başlangıçta Boğaz/Alborán/Balear Cumhuriyetçilerde (donanma sadık), Kantabri tartışmalı. Düşman denizinde nakliye yapılamaz, tartışmalı denizde yolculuk ×1,8 uzun. Olaylar kontrolü değiştirir (Kantabri Ablukası, **Cape Spartel** → Boğaz Milliyetçilere açılır).
- **Başkent taşıma:** "Madrid Tehlikede" olayı (Valensiya'ya taşı / Madrid'de kal), Ekim 1937'de Barselona. Başkent ikmal merkezidir, taşınınca ikmal ağı yeniden kurulur.
- **12 yeni tarihsel olay:** Badajoz, Alcázar'ın kurtuluşu, Moskova Altını, Birleşme Kararnamesi, Guernica, Barselona Mayıs Olayları, Ebro hazırlığı, Casado Darbesi… (toplam 25).
- **Harita üstü inşaat rozetleri:** İnşa paneli açıkken her eyalet merkezinde slot/kuyruk rozeti; eyalet merkezine dokununca panelde seçilir.
- **Yardım paneli:** Menü → Yardım / açılış ekranında "Nasıl oynanır?".
- Yapay zekâ: Afrika Ordusu'nu Boğaz açılınca gemiyle anakaraya geçirir.
- Not: v0.5 dosyalarındaki 8 boşluk girintisi Godot'un varsayılanı olan **sekmeye** çevrildi.

## v0.5'te yeni — HOI4 tarzı savaş sistemi ve arayüz
- **Cephe hattı artık gerçek sınırı izliyor:** Cephede (Cumhuriyetçi–Milliyetçi temas hattı) kesikli kırmızı hat, il sınırlarının piksel piksel çıkarılmış gerçek çizgisini takip eder (`data/borders.json`, 618 sınır poliline'ı). Düz çizgi yok — HOI4'teki gibi sınır boyunca kıvrılır.
- **Ordu hatları ordu renginde:** "Hat çiz / Oto hat" ile verilen savunma emri, ordunun sorumlu olduğu sınır dilimini **ordunun rengiyle** sınırın üzerinde çizer. Seçili ordunun hattı daha kalın. Boşluklar kırmızı **!** ile nabız gibi yanıp söner.
- **Animasyonlu saldırı okları:** Ok çizgi üzerinden gelen saldırı ve hareket emirleri artık il merkezlerinden **kivrilen**, ok uçlu ve üzerinde ileri akan beyaz kirişleri olan HOI4 tarzı oklardır.
- **Yüzdelik muharebe HUD'ı:** Her savaşta bölgenin üstünde tünç çerçeveli widget: **kılıç işareti + saldıran/savunan renkli çubuk + %** (çubuk = saldırının lehine olan pay, % senin perspektifinden). Nabız gibi parlar.
- **Muharebe detay paneli:** Savaş olan bir bölgeye dokununca sol altta açılır: iki tarafın birlik sayısı, ortalama org/ikmal, bekleyen saldırganlar ve **tüm çarpanlar** (arazi, savunma arazisi, hava durumu, tahkimat, nehir geçişi, siper, hava desteği, komutan bonusu, ateş gücü A↔D).
- **Siper (Entrenchment):** Yerinde duran ve savaşa girmeyen birlikler 6 gün içinde tam siper kazanır (**%50 savunma bonusu** — `balance.json → entrench_def`). Hareket/saldırı siperi sıfırlar; savaş içinde her saat %20 erir. Sayaçlarda sağ kenarda 0–3 altın pim, listede `Sip0–3`.
- **HOI4 arayüz teması:** Koyu kömür paneller, **tunç/altın çerçeveler**, fildişi yazılar; hover/basılı durumlu butonlar; LineEdit/ItemList/PopupMenu/CheckBox hepsi temalandı.
- **İkonlu üst bar:** Bayrak (tarafa göre değişir), tarih, hız düğmeleri, harita modu ve simgeli kaynaklar: **SG (yıldız), İG (asker), Hava (uçak), Teçhizat (tüfek), SF/AF (dişli/fabrika)**. Milli/İnşa/Menü butonlarında ikon var. Durum yazısında odak ve araştırma ilerlemesi de görünür.
- **Muharebe çubuğu eski haliyle yok** — yerine yukarıdaki HUD + detay paneli geldi.

## v0.4'ten gelenler — HOI4 ulus yönetimi
- **Siyasi Güç (SG):** Her gün kazanılır (+2 temel + fabrika başına). Kararlar için harcanır.
- **İnsan Gücü:** Birlik eğitmek ve kayıpları yenilemek için gerekir. Seferberlik kararıyla artar.
- **Milli Hedefler:** Her taraf için 8 odaklı ağaç (ön koşul zincirli). Üst bardaki **Milli** düğmesi.
- **Araştırma:** 5 dal (Piyade, Topçu, Zırhlı, Sanayi, Doktrin). Doktrin tüm orduların organizasyonunu büyütür.
- **Kararlar:** Kısmi/Genel Seferberlik, Propaganda, Subay Kursu, Hava Kanadı Kur, Teçhizat Satın Alımı, Lojistik Düzenlemesi.
- **Hava Desteği:** Kanat başına açık havada saldırı +%5, savunma +%3; kötü havada etkisi düşer (maks 6).
- **Zafer koşulları:** Düşman başkentini al → zafer; ordusu yok olup 12 bölgenin altına düşen taraf kaybeder; 1 Nisan 1939'da bölge çoğunluğu kazanır. Sonuç ekranı + son kaydı yükle.
- **Yapay zekâ** odak, araştırma, seferberlik, hava kanadı, hat ve ok planlarını yönetir; siperli savunuculara karşı güç hesabı yapar.
- **Kayıt v3:** Siper değerleri de kaydedilir; eski v0.3/v0.4 kayıtları varsayılanlarla yüklenir.

## Çalıştırma
1. Godot 4.7'de **Import** → bu klasördeki `project.godot`.
2. İlk açılışta Godot PNG'leri içe aktarır (province_id.png büyüktür, birkaç saniye sürebilir).
3. **F5** ile çalıştır. Mobil export: Godot → Project → Export → Android/iOS.

> `province_id.png` için import ayarı: Lossless, **mipmap kapalı**. Varsayılan ayarlar uygundur.

## Kontroller
| Eylem | PC | Telefon |
|---|---|---|
| Kaydır | sol tuşla sürükle | tek parmak sürükle |
| Yakınlaş | tekerlek / + − | iki parmak / + − |
| Seç | tıkla | dokun |
| Emir (git/saldır) | sağ tık | uzun bas ve bırak, veya **Emir modu** açıkken dokun |
| Kutu seçim | **sağ tık + sürükle** | **uzun bas, sonra sürükle** |
| Muharebe detayı | savaş bölgesine tıkla | savaş bölgesine dokun |
| Duraklat / hız | Boşluk, 1–5 | II ve 1–5 düğmeleri |

## Ordular (HOI4 düzeni)
- Birlikleri seç (dokun / kutu / Çoklu seç) → alttaki yeşil **+** kartı = seçimden **yeni ordu** kurar.
- **Alttaki kartlar** = ordu profilleri. Tek dokunuş orduyu seçer, ikinci dokunuş kamerayı götürür.
- **Sol panel:** ad, renk, **komutan**, birlik listesi (org/moral/ikmal/siper), plan özeti, "Hepsi / Çıkar / Sil / Yeniden dağıt".
- Sayaçlarda ordunun **renk noktası** ve rolü: **H** hat, **T** taarruz, **>** yolda; sağ kenarda **siper pimleri**; sol üstte kuşatma **!**.

## Savaş Planları (alt orta panel — ordu seçiliyken)
- **Hat çiz:** cephe bölgelerine tek tek dokun, Bitir — hat gerçek sınırı izler, birlikler kendi toprağından yerleşir.
- **Oto hat:** bir sınır bölgesine dokun → cephenin tamamı (denizden denize) seçilir.
- **Ok çiz:** kendi bölgenden başla, düşman bölgelerine sırayla dokun, Bitir. Yedekler önce toplanır (gather), sonra birlikte saldırır; hedef alınınca ok ilerler. − / + ile ok gücü ayarlanır.
- Cephe kayınca hat **kendini günceller**; boşluk varsa toplanan oklar birliklerini hatta geri verir (hat önceliklidir).
- Yapay zekâ da aynı sistemi kullanır.

## Milli Yönetim (üst bar → **Milli**)
Milli Hedefler / Araştırma / Kararlar sekmeleri v0.4'teki gibi; üst barda SG/İG/Hava/Teçhizat/SF/AF ikonlu gösterilir, odak ve araştırma yüzdesi durum yazısında akar.

## Duraklama
Önemli olaylar (kuşatıldın, şehir/başkent kaybı) ve tarihsel olaylar pencere açıp oyunu duraklatır. **Tamam** önceki hızda sürdürür, **Göster** kamerayı götürür.

## Kaydet / yükle
Menü → Kaydet / Yükle. Her 7 oyun gününde ve uygulama arka plana alınınca otomatik kayıt (`user://save.json` İber, `user://save_west.json` Batı).

## Proje yapısı
```
data/<senaryo>/  JSON: meta, provinces, states, scenario, events, balance, templates, focus_tree, research, borders, sea_links
assets/maps/<senaryo>/ province_id.png (ID dokusu), rivers.png
assets/icons UI ikonlari (tools/gen_icons.py uretir)
shaders/     map.gdshader (palet + sınır + LOD)
src/sim/     world.gd  (Node'suz simülasyon + ulus sistemleri + siper + muharebe istatistikleri)
src/view/    map_view.gd, overlay.gd (cephe hatti, oklar, muharebe HUD)
src/ui/      ui.gd (HOI4 tema + arayüz + muharebe paneli + zafer ekranı)
tools/       Python: harita/sinir/ikon uretim betikleri
```
Tüm denge sayıları `data/balance.json` içindedir (siper: `entrench_def`, `entrench_days`).
Sınır çizgilerini yeniden üretmek: `python3 tools/build_borders.py` · ikonlar: `python3 tools/gen_icons.py`.

## Haritayı yeniden üretmek (isteğe bağlı)
`tools/` içindeki betikler MapChart PNG'lerini okur: `build_map_part1.py` → `build_map_part3.py` → `build_data.py`.
