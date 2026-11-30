# Geliştirme günlüğü

## 2026-11-16 — 1. aşama: ilk prototip
- Godot 4.3 projesi, yatay ekran, GL Compatibility.
- Açık deniz: 6000x6000 harita, animasyonlu su shader'ı, 17 ada (bazıları limanlı), 45 kayalık, 32 hazine sandığı, keşif sisi, mini harita.
- Gemi: dokunarak hareket, köpük izi, rüzgara göre şişen yelkenler; hız = rüzgar × su × gövde.
- Gemi sistemleri birbirine bağlı: hasar su aldırır, su ve hasar hızı düşürür; yapay zekâ tayfa boş istasyonları yavaşça çalıştırır.
- Puzzle'lar: Yelken (tetris, 7'li torba, hayalet parça, sıra ödülü), Tamir (deliğe tam oturan döndürülebilir yamalar, bölümler), Pompa (yatay takas, kombo zincirleri, su seviyesi görseli).
- Android APK derlemesi (GitHub Actions) ve önizleme/deneme modları.

## 2026-11-17 — Görsel ve animasyon yükseltmesi (kullanıcı isteği)
- Kenney CC0 varlıkları eklendi (`varliklar/`, 3.7 MB): Pirate Pack gemileri ve karoları, Puzzle Pack 2 taşları ve parıltıları, Smoke patlama kareleri, Kenney Future fontu, arayüz/darbe/RPG sesleri ve bir jingle.
- Deniz: adalar Kenney 9 dilim karolarıyla (kumsal + çimen, sığ su halkası, palmiye, yosunlu kaya, ot), limanlarda kale kulesi ve iskele; kayalıklar Kenney kaya karoları; su rengi Kenney paletine uyduruldu.
- Gemi: Kenney mavi gemi sprite'ı; gövde hasarına göre 3 görünüm (sağlam/hasarlı/ağır hasarlı), su aldıkça mavimsi ton, gölge ve sallanma.
- Puzzle'lar: Yelken'de Kenney parlak bloklar ve akıcı düşüş; Pompa'da 5 farklı şekilli taş (yıldız, elmas, kalp, üçgen, beşgen), takas ve düşüş animasyonu, dalgalı su yüzeyi; Tamir'de çekiç sesi ve kıvılcım.
- Ortak efektler: parıltı parçacıkları, "ÇAT! BAM! BUUM!" çizgi roman patlama yazıları, ses yöneticisi (tık, eşleşme, kombo, çekiç, altın, çarpma, hata, başarı).

## 2026-11-18 — 2. aşama başladı: savaş tahtası, Top puzzle'ı, korsanlar
**Analiz.** (1) Oyuncu deneyimi: denizde risk yoktu; puzzle'ların tek hedefi göstergeleri doldurmaktı, bu yüzden 10 dakika sonra amaç kalmıyordu. Puzzle Pirates'ta puzzle'ların asıl anlamı savaşta ortaya çıkar (Yelken hareket jetonu, Top gülle üretir; Tamir/Pompa gemiyi ayakta tutar). (2) Seafight tarafı: açık denizde dolaşan, görünce saldıran NPC'ler ve farklı mühimmat türleri hem gerilim hem ganimet döngüsü sağlar. Eksikler: düşman, ödül döngüsü, Top istasyonu, savaşın puzzle'larla bağı.

**Yeni (2. aşamadan 3 özellik)**
- **Top puzzle'ı** (`betikler/puzzle/top.gd`): 7x8 tahtada parmakla sürüklenen zincir; sıra Barut > Gülle > Fitil döngüsü. Her tam üçlü 1 yük; 6+ ve 9+ zincire bonus. Mühimmat seçimi: Demir (1 yük), Zincir (2 yük), Ateşli (2 yük). Zincir bulunamazsa tahta kendini karıştırır.
- **Savaş tahtası** (`betikler/savas.gd`): 16x16 ızgara, 20 sn'lik turlar, tur başına 4 adım. Sol/İleri/Sağ hareketleri Yelken jetonu harcar; adım kutusunun kenarına dokununca o bordadan seçili gülle atılır (3 kare menzil). Kaya (4 hasar), rüzgar şeritleri (iter), girdap (döndürüp fırlatır), gemi çarpışması. Demir 9 hasar; Zincir 5 + rakibin sonraki turu 3 hamle; Ateşli 6 + 2 tur yanma. Oyuncunun canı gemi gövdesi: savaşta Tamir ve Pompa kritik. Plan önizlemesi (sarı yol + kırmızı atış çizgileri), uçan gülle, Kenney duman patlamaları, "BAM! YIRT! BUUM! ÇAT! VIIN!" yazıları.
- **NPC korsan gemileri** (`betikler/korsanlar.gd`): 6 korsan (siyah/kırmızı Kenney gemileri, güç 1-3), denizde dolaşır, 520 px'de "!" ile kovalar, 150 px'de savaş başlatır. Yapay zekâ 4 adımlık tüm hareket dizilerini (256) dener ve bordasına hedef gelen planı seçer. Yenilen korsan batar, 60 sn sonra daha güçlü doğar. Ganimet 100-200 altın. Limandayken saldırmazlar.

**İyileştirmeler (3)**
- Yelken: silinen her sıra 2 hareket jetonu (dörtlü fırtına 8) verir; panelde jeton göstergesi.
- Pompa: 5 sn hamle yapılmazsa olası bir takas yeşil yanıp sönerek ipucu verir.
- Arayüz: "Top (yakında)" tuşu artık gerçek istasyon; göstergelerde hareket/gülle sayıları, mini haritada görünen korsanlar kırmızı nokta; savaşta deniz arayüzü gizlenir. Yapay tayfa savaş için yavaşça (4'e kadar) jeton biriktirir.

**Test:** `--deneme` artık Top puzzle'ını ve bot oyuncuyla tam bir korsan savaşını oynatır (atış/isabet istatistiği yazar). `--onizleme` yeni 4 görüntü üretir: `5_top`, `6_korsan`, `7_savas`, `8_savas_atis`.

**Sırada (2. aşamanın kalanı):** harpunla avlanan deniz canavarları, kanca + rampa blok düellosu (kombolar rakibe engel blok gönderir), savaştan kaçış, ses efektleri için Kenney top/patlama sesleri.

## 2026-11-17 (gece) — 2. aşama devam: rampa düellosu, deniz canavarları, kaçış
**Analiz 1 — oyuncu deneyimi.** Savaş tek bir yoldan bitiyordu: top atışıyla can eritmek. Botla 10 turda bile bitmeyen uzun savaşlar sıkıcılaşıyordu; kaçmak mümkün değildi, yakın mesafenin özel bir anlamı yoktu. Denizde de tek tehdit korsanlardı; Top'taki üç gülle türü aynı amaca hizmet ediyordu. Savaş sonunda ne olduğunu (isabet, ganimet) görmek zordu ve vuruşlar "hissedilmiyordu" (hasar sayısı, sarsıntı, top sesi yoktu).
**Analiz 2 — örnek oyunlar.** Puzzle Pirates'ta gemiler yan yana gelince kanca atılır ve tayfalar kılıç düellosuna girer: düşen ikili blokları "kırıcı" taşlarla patlatıp rakibe engel blok yağdırırsın; deniz savaşı böylece iki aşamalı olur. Seafight'ta ise korsanlardan ayrı olarak avlanan deniz canavarları vardır ve özel mühimmat ister; ganimet döngüsünü çeşitlendirir. İki oyunda da kaçış (haritanın kenarına kaçmak) önemli bir taktik seçenektir.

**Yeni (2. aşamadan 3 özellik)**
- **Rampa düellosu** (`betikler/puzzle/duello.gd`, `puzzle_taban`'dan türedi, `katki("duello", ±1)`): rakibe bitişikken (çapraz dahil) savaş tahtasındaki **Kanca** tuşu parlar. Sağ panelde 6x12 blok düellosu açılır: ikili taşlar düşer, YILDIZ taş değdiği aynı renk grubu kırar, zincirleme kırılmalar kombo olur. Kırdıkların rakibe gri **engel taşı** gönderir (gelen engelle karşılıklı iptal edilir), engeller yanında grup kırılınca dağılır. Yığını tepeye ulaşan kaybeder; 75 sn sonunda tahtası boş olan kazanır. Kazanırsan korsan **teslim olur** (ganimet x1.5), kaybedersen tayfan püskürtülür (gövde -10) ve 2 tur kanca atılamaz. Güçlü korsanlar (güç 2+) de bitişik gelince %35 ihtimalle kanca atar. Kontroller: Sol/Döndür/Sağ/Düşür tuşları ya da tahtaya dokunma (kenarlar kaydırır, orta döndürür); hayalet parça düşeceği yeri gösterir. Rakip yapay zekâsı tüm yerleşimleri dener, güce göre hızlanır.
- **Deniz canavarları ve harpun** (`betikler/canavarlar.gd`): 2 özgün, kodla çizilmiş canavar türü (Derin Yılanı, Dev Ahtapot), denizde 4 tane; yaklaşan gemiyi kovalar ve saldırır, mini haritada mor nokta. Savaş tahtasında canavar gülle atmaz, dibine girip **ısırır** (ahtapot ayrıca kollarıyla sarıp bir sonraki tur bir hamleni çalar). Top puzzle'ına 4. mühimmat **Harpun** (2 yük) eklendi: gemilere zayıf (4), canavara 4 kat (16) işler; diğer gülleler canavara azaltılmış işler. Avlanan canavar 120-270 altın verir, 90 sn sonra daha güçlü çıkar.
- **Savaştan kaçış:** tahtanın kenarından dışarı sürersen savaş "kaçış" ile biter; rakip 30 sn peşine düşmez, gemi rakipten uzaklaşmış olarak denize döner.

**İyileştirmeler (3)**
- Savaş hissi: uçan hasar sayıları, oyuncu vurulunca ekran sarsıntısı, Kenney top atışı / kanca / ısırma / kılıç sesleri (Impact Sounds + RPG Audio, CC0).
- Savaş sonu özet kartı: sonuç (Zafer / Teslim oldular / Av tamam / Kaçtın / Yenilgi), tur, atış/isabet yüzdesi, aldığın isabet, kalan gövde, ganimet.
- Top puzzle'ı: 5 sn hamle yapılmazsa uzun bir zincir yeşil yanıp sönerek ipucu verir; mühimmat listesi 4 türe göre yeniden düzenlendi.

**Test:** `--deneme` artık kaçışı (sonuç=kacis), kanca + bot düellosunu (zafer → teslim) ve harpunla canavar avını (4 turda zafer) da oynatır. `--onizleme` 4 yeni görüntü: `9_duello`, `10_savas_ozet`, `11_canavar`, `12_canavar_savas`.

**Sırada:** 2. aşamanın kapanışı (düello için tayfa animasyonu, canavarlara özel ganimet/eşya, korsan filoları), ardından 3. aşama: Nakama ile online deniz.

## 2026-11-29 — "Sancak ve Şelale" konseptinden: Bordalama Baskını (kullanıcı isteği)
Kullanıcının paylaştığı konsept belgesinden (Puzzle Pirates denizciliği + Candy Crush tarzı bordalama dövüşü + RPG ilerleyişi) Sea of Puzzle'a uyan parçalar alındı. Mevcut Rampa Düellosu silinmedi; kanca tutunca artık dövüş türü seçiliyor.

**Alınanlar**
- **Bordalama Baskını** (`betikler/puzzle/baskin.gd`, `puzzle_taban`'dan türedi, aynı `katki("duello", ±1)` bağlantısı): 8x8 eşleştirme. Taşları kaydır ya da sırayla dokun. Özel taşlar: 4'lü → çizgili (satır/sütun), L/T → bomba (3x3), 2x2 → martı (en tehlikeli hedefe uçar), 5'li → küre (rengin hepsi; küre + özel taş o rengi özel taşa çevirir). Zincirleme düşüşler kademe çarpanıyla vurur. Düşman canı + zırhı var (zırh önce erir), her 3 hamlede bir zincir (kilit), zırh plakası, 5 hamle geri sayımlı bomba koyar ya da morale saldırır. 25 hamle; moral ya da hamle biterse kaybedersin. Tayfa göstergesi özel taşlarla dolar → **Salvo** (bir satırı temizler, zırhı delip 12 vurur). 6 sn hamle yapılmazsa ipucu.
- **Hasar ve Moral Köprüsü:** denizdeki gövde hasarı (her 15 eksikte 1, en çok 6) tahtaya sadece özel taşların kırabildiği **enkaz** olarak gelir; sintinedeki su başlangıç moralini düşürür; patlayan düşman bombası güverteyi enkaza çevirir.
- **Kanca seçimi:** savaşta Kanca'ya basınca "Kılıç Düellosu / Bordalama Baskını / Vazgeç" penceresi açılır; kanca atan korsan ikisinden birini rastgele başlatır.
- **Ganimet paylaşımı ve görev raporu:** zaferde %25 bakım payı ayrılır ve gövde onarımına gider (her 5 altın 1 gövde), net altın oyuncunun. Özet kartında brüt/bakım/net ganimet, isabet oranı ve gövdeden **denizcilik derecesi** (A-D), dövüş türü ve **dövüş derecesi** (baskında moral + kalan hamle; düelloda gönderilen/yenen engel farkı).

**Şimdilik alınmayanlar (sonraki aşamalara):** liman dükkânları (Tersane/Demirci/Eczacı/Meyhane) ve tayfa kiralama → 4. aşama Ekonomi; rom ikmali ve kılıç/gürz sınıfı → tayfa sistemiyle birlikte; çoklu oyuncu ganimet paylaşımı → 3. aşama Online.

**Performans:** ipucu ve çıkmaz kontrolü tüm tahtayı taramadan hücre bazlı yerel puanla yapılıyor (112 takas denemesi telefonda takılmaz).

**Test:** `--deneme` baskını botla oynatır (16 hamlede zafer, derece B) ve ganimet paylaşımını yazdırır. `--onizleme` 3 yeni görüntü: `13_kanca_secim`, `14_baskin`, `15_gorev_raporu`.

## 2026-11-29 — Sprite Atölye bağlantısı (kullanıcı isteği)
- Oyun artık kullanıcının kendi görsel üreticisi **Sprite Atölye**'ye bağlı. Sipariş listesi `varliklar/siparis.json`; atölyenin `siparis.yml` iş akışı `dosya=varliklar/siparis.json` ile çalışır, çıktılar `varliklar/uretilen/` altına gelir.
- `varlik.gd`: `V.uretilen(yol)` eklendi; `V.doku(yol)` aynı yolda üretilmiş görsel varsa onu tercih eder, yoksa Kenney görseline düşer (oyun görsel eksik diye bozulmaz).
- Deniz canavarları: `varliklar/uretilen/canavarlar/yilan.png` / `ahtapot.png` varsa (tepeden, sağa bakan) denizde ve savaş tahtasında bu görseller çizilir (yöne döner, hafif nefes/sallanma, su altı gölgesi, can azaldıkça solar); yoksa eski kod çizimi. Sahte görselle önizlemede denendi.
- İlk sipariş: iki canavar (canavar_yilan, canavar_ahtapot).

## 2026-11-29 — Kolay oynanış: joystick, karada yürüyüş, kasabalar, NPC konuşmaları (kullanıcı isteği)
**İstek:** daha kolay oynanış; joystick'le gemi ve karada korsan; Candy Crush ve tetris olmak üzere iki tür oyun, şimdilik zorlaştırmadan; konuşma dinamikleri; büyük deniz haritası, karalar, evler, NPC'ler; kullanıcının Sprite Atölye reposu ve Speko sesleri. Yapıştırılan mimari belgesinden de katmanlı yapı, parçalı/renklendirilebilir karakter, iki katmanlı harita ve Y-sıralama, JSON veri ve kayıt alındı.

**Yeni**
- **Sanal joystick** (`betikler/joystick.gd`, Kenney Onscreen Controls): sol altta; denizde gemiyi doğrudan yönlendirir (itme gücü = hız), karada korsanı yürütür. Dokunarak gitme de duruyor.
- **Büyük harita:** dünya 6000x6000 → 10000x7500; 32 ada, 3 kasaba adası, 80 kayalık, 60 sandık, 9 korsan, 6 canavar. Her ada kendi düğümünde çizilir (ekran dışındakiler otomatik elenir).
- **Kasabalar** (`betikler/kasaba.gd`, `veri/kasabalar.json`): Başlangıç Limanı, Mercan Kasabası, Fırtına Kalesi. Kenney Medieval RTS binaları (Meyhane, Kaptan Köşkü, Tersane, Pazar, Falcı Evi, Kale, evler), ağaçlar, yollar, meydan, dolaşan köylüler. İki katman: zemin bir kez çizilir; binalar, ağaçlar, NPC'ler ve korsan Y'ye göre sıralanır (önünden/arkasından doğru geçilir). Uzaktaki kasaba hiç işlenmez.
- **Karaya çıkma:** kasaba iskelesine yanaşınca "Karaya Çık" tuşu; korsan joystick'le yürür, engellerde kayar; kıyıdaki halkada "Gemiye Bin". Karaya çıkınca kasabanın sisi açılır.
- **Parçalı karakter** (`betikler/karakter.gd`): gölge → bacak → gövde/yelek → kemer → kollar → baş → saç/sakal → şapka → alet katmanları, palete göre renklendirilir (korsan + 8 NPC aynı şablondan). 4 yönlü yürüme animasyonu. Sprite Atölye sayfası gelirse 8 yönlü sayfayı kullanır.
- **Konuşma dinamikleri** (`betikler/diyalog.gd`, `veri/diyaloglar.json`): 7 NPC (Meyhaneci Hatice, Tersaneci Rıza Usta, Kaptan Tuzsakal, Falcı Nine, Tüccar Selim, Minik Efe, Kale Komutanı Demirtaş). Dallanan seçenekler, daktilo metin, portre, duygu ikonları (Kenney Emotes), **dostluk** (0-100: küs/mesafeli/tanıdık/dost/can dostu) selamı ve fiyatları değiştirir; kaba söz küstürür, özür barıştırır. NPC'ler yanından geçerken ortam sözleri söyler, köylüler laf atar. 11 replik **Speko ile Türkçe seslendirildi** (`varliklar/ses/konusma/`).
- **Görev:** Kaptan Tuzsakal "Kara Martı'yı batır" görevi (başında "!" işareti) → korsan batınca dönüp 100 altın ödül.
- **İki tür mini oyun:** Candy Crush tarzı **Taş Eşleştirme** (Hatice ile meyhanede, dostane: enkaz/bomba yok, kazanınca 40 altın) ve tetris **Kereste İstifi** (Rıza Usta: 4 sıra tamamla → gemi bedava onarılır + 4 hareket jetonu).
- **Korsan karşılaşması konuşmayla:** korsan ya da canavar yaklaşınca tehdit konuşması açılır (seslendirilmiş): "Kılıçlar çekilsin (eşleştirme baskını)", "Toplara (savaş tahtası)" ya da "Kaç". Baskın denizde doğrudan açılır; zaferde ganimet (%25 bakım payı onarıma).
- **Kayıt:** altın, dostluklar, görevler ve gemi durumu `user://kayit.json`'a yazılır (20 sn'de bir, konuşma ve savaş sonunda), açılışta yüklenir.

**Kolaylaştırma (şimdilik zorlaştırma yok):** Yelken/tetris daha yavaş düşer (0.85 sn), Baskın 30 hamle, düşman her 4 hamlede bir, düşman canı ve zırhı azaldı.

**Sprite Atölye:** `varliklar/siparis.json`'a 14 yeni sipariş eklendi (korsan + 7 NPC "komando" hattıyla 8 yön × animasyon, 6 bina). Bu oturumdan atölye reposunda iş akışı tetiklenemedi (oturumun GitHub izni sadece bu repoda); sipariş çalıştırılınca gelen dosyaları oyun otomatik kullanır (`varliklar/uretilen/karakterler/<id>_sprite_sheet.png/.json`, `varliklar/uretilen/kasaba/<ad>.png`).

**Test:** `--deneme` karaya çıkma, yürüme, konuşma etkileri (altın/dostluk), taş eşleştirme, kereste istifi, kaptan görevi → karşılaşma → baskın → ödül akışını oynatır. `--onizleme` 5 yeni görüntü: `16_kasaba`, `17_diyalog`, `18_tas_esleme`, `19_kereste_istifi`, `20_karsilasma`.

## 2026-11-29 (gece) — YENİ YÖN, Aşama A: eş zamanlı Match-3 savaş (kullanıcı kararı)
**Yön:** Commandos 2 + Puzzle Pirates + Candy Crush → korsan temalı deniz fethi ve taktik RPG. Tasarım sütunları, formüller, veri şemaları ve A–F yol haritası `TASARIM.md`'de. **Tüm savaşlar artık yalnızca eş zamanlı Match-3 ile.**

**Yeni modüller**
- `betikler/savas/match3_motoru.gd` (Match3Engine): 8x8, 5 renk, takas, eşleşme grupları, 4'lü → Çizgili Taş, L/T → Barut Fıçısı, 5'li → Lanetli Pusula (pusula+pusula tüm tahta), zincirleme özel taşlar, kademe, yerçekimi/doldurma, 112 takaslık hamle taraması, karıştırma, sabotaj kilidi.
- `betikler/durum/rpg.gd` (State/RPG): güç çarpanları A/D/C/H (saldırı·savunma·sadakat, yaralı ×0,6), hasar/kalkan/iyileşme/enerji formülleri, baygın → ölüm sayacı (kolay 22 sn; cerrah durdurur; alan hasarı öldürür), savaş sonu tedavi, rehin şansı ve kaydı, moral, APM.
- `betikler/savas/savas_yoneticisi.gd` (BattleController): solda oyuncu, sağda düşman kaptanı aynı anda oynar. Kırmızı hasar + zırh kırma, Mavi kalkan + 4'lüde rakibi yavaşlatma, Yeşil can + baygın kaldırma + zehir silme, Sarı enerji + kritik, Mor kilit + 6'lıda mürekkep sisi. Büyük vuruşlar ön safa alan hasarı; Kılıç Ustası kaptan hasarının %35'ini çeker; Dümenci %15 kaçınma ve "Gözcü" uyarısı; sınıf pasifleri (Top salvosu, Dümen kırma, Pansuman, Sabotaj, Kılıç hamlesi). Düşman morali (baygın −15, ölü −20) 15'in altına inerse teslim. Zafer kartında ganimet, rehin alınanlar (kaptan dahil), ölenler. "Rehini Göster" kozu (moral −15/−30, APM ×0,85), "Kaç".
- `betikler/savas/murettebat_ai.gd` (CrewAI): düşman gerçekten tüm takasları dener, 5'li > L/T > 4'lü > özel taş yakalama; duruma göre renk ister; kolay modda %25 ikinci en iyi hamle ve ~14 hamle/dk.
- `betikler/ses_yoneticisi.gd` (AudioManager): dosya varsa dosya, yoksa 14 prosedürel ses (taş kırılma perdesi kademeyle yükselir, kılıç şakırtısı, top gürlemesi, tahta parçalanması, kalkan darbesi, iksir, enerji, sabotaj, bayılma/rehin uyarısı, zafer/yenilgi, pusula); uyarlanabilir müzik: deniz melodisi ↔ savaş davul+yaylı, 1,2 sn crossfade.
- `betikler/harita/cizim.gd` (Map/Renderer): her renge ayrı şekil + ikon (kılıç, kalkan, artı, şimşek, kurukafa — renk körü dostu), çizgili/fıçı/pusula/kilit çizimi; izometrik yardımcılar (aşama C/E için).
- Veri şemaları: `veri/gemiler.json`, `murettebat.json` (sınıflar, oyuncu kadrosu: Bora/Deniz/Lokman/Gölge/Tunç, düşman şablonları), `limanlar.json`, `rehin.json`.

**Savaş akışı:** korsan karşılaşması → "Bordala! (mürettebatla)" / "Kaptanını düelloya çağır! (birebir)" / "Kaç". Canavarlar kadrosuz, ısırıkları zehirler. Eski 16x16 tahta ve Kılıç Düellosu savaştan çıktı (dosyalar arşiv); baskın tahtası meyhanede dostane oyun olarak kaldı.

**İyileştirilen mevcut özellikler**
1. `karakter.gd`: sprite sayfasında istenen animasyon (attack/hit/death/cheer; tek seferlikler son karede kalır), palet adıyla çizim ve çalışma anında renk tonu kayması (aynı paletten farklı korsanlar); 6 yeni sınıf paleti.
2. Ses: hibrit yönetici + müzik; Top istasyonunun gülleleri artık savaşa mürettebat enerjisi olarak taşınıyor.
3. Kayıt ve dinlenme: kadro, rehineler ve moral kayda yazılıyor; kaptan denizde, yaralılar limanda iyileşiyor.

**Sprite Atölye:** chibi hattıyla 8 mürettebat sayfası geldi (Kaptan, Topçu, Dümenci, Cerrah, Casus, Kılıç Ustası, Düşman Kaptanı, iskelet düşman tayfa; KayKit CC0) → telefon belleği için 64 px kareye küçültülüp `varliklar/uretilen/karakterler/m3_*` olarak kondu. Lanetli Pusula ikonu, yeni Derin Yılanı (tek başlı, sağa çevrildi) ve Dev Ahtapot (denizyıldızı ayıklandı) oyunda. Taş seti farklı tarzlarda geldiği için kullanılmadı; tek tarzlı tarifle yeniden sipariş edildi ama ikinci sonuç da tutarsız (çoğu aday tek taş yerine 4-9'lu sayfa) → Kenney taş + kod ikonu duruyor. Taş seti için atölyede tek nesne/ortak referans görseli gerekiyor.

**Test:** `--deneme` 26 Match-3 birim denemesi (eşleşme, 4'lü/L/5'li, düşme/doldurma, pusula, karıştırma, kilit, AI en iyi hamle ve 5'li önceliği, A/D formülü, kademe, baygın→ölüm, cerrah, alan hasarı, rehin, APM, veri) + bot vs AI bordalama, düello, koz, kaçış, canavar ve görevli karşılaşma savaşları. `--onizleme`: 7_match3_savas, 8_ozel_taslar, 9_kombo, 10_zafer_rehin, 12_canavar_savas, 13_kaptan_duellosu.

**Sıradaki (Aşama B):** kadro seçimi ekranı ve ekipman (düello ayrışması), sınıf yeteneklerinin elle tetiklenmesi, AI'nin rakip tahtayı okuması.

## 2026-11-29 (gece, 2. tur) — Kullanıcı geri bildirimi G1–G7 tamamlandı
**G1 Harita kararması — yapıldı.** Neden: keşif yarıçapı (650 px) ekranın yarı köşegeninden (~734 px) küçüktü ve keşfedilmemiş deniz %92 koyu sisle örtülüydü; gemi ilerlerken ekranın önü siyah görünüp gemi yaklaşınca "yükleniyordu". Düzeltme: keşif 1000 px + gemi yönünde 480 px ileri bakış (gemi varmadan 2 hücre önü açılır), sis artık siyah değil açık deniz pusu ve tek dokuyla çiziliyor (telefon dostu), temizleme rengi deniz mavisi, kasabalar 1250 px önden işleniyor, harita dokuları arka planda `ResourceLoader.load_threaded_request` ile önden yükleniyor. Önizlemede hareket halinde 3 karede siyah oranı: 0, 0, 0.
**G2 Düşman hızı — yapıldı.** Taban APM kolay 13→26, normal 22→36, zor 32→48 (tavan 70); AI kademesi çözülürken de düşünür, ilk hamle 0,6 sn; kolay modda oynama ±%20, ikinci en iyi hamle %15. Deneme: kolay ≈28 hamle/dk, ortalama bekleme 2,1 sn.
**G3 Dükkân ve yükseltmeler — yapıldı.** `dukkan.gd` + `dukkan_ekrani.gd`, `veri/esya.json` (18 eşya: silah, zırh, şapka, ceket, tılsım), `veri/gemi_yukseltme.json` (4 gemi sınıfı, 5 yükseltme, 7 gemi eşyası), 6 tür tayfa kiralama. Sekmeler: Silah & Zırh, Kıyafet, Gemi, Gemi Eşyası, Tayfa; kime alınacağı seçilir (kaptan/mürettebat); sağda kıyafetli karakter ya da katmanlı gemi önizlemesi ve savaşa etkisi (A, D, can, kalkan, renk bonusları). Her şey statı gerçekten değiştirir ve Match-3'e yansır (formül TASARIM.md 7); kayda yazılır, çıkan eşya sandığa gider. Kıyafetler composite karakterde görünür (yeni: tüylü amiral şapkası, tabanca).
**G4 Kara = düello, gemi = mürettebat — yapıldı.** `oyun.savas_modu_yer()` tüm savaş girişlerinde modu belirler; denizdeki korsan konuşmasından düello seçeneği kalktı; karada Kara Ferhat ile talim düellosu (mürettebatsız, rehin/koz yok, bitince konuşmaya dönülür).
**G5 5 yeni NPC — yapıldı.** Silahçı Kara Ferhat, Gemi Donatıcısı Yusuf Reis, Söylentici Kulak Nuri (Başlangıç Limanı); Terzi Nazlı, Liman Kâtibi Sevda Hanım (Mercan Kasabası). Her birinin selam, sohbet, dükkân/görev bağlantısı ve vedası var; Nuri dünya simülasyonundan son haberi ve en ünlü korsanı söyler, Sevda "korsan kaptanını rehin getir" görevi verir ve rehine fidyesi öder. 8 replik Speko ile seslendirildi (Emre: Ferhat, Aykut: Yusuf/Nuri, Aylin: Nazlı, Azra: Sevda).
**G6 Gemi görsel gelişimi ve iç kısım — yapıldı.** `gemi_gorunum.gd`: sınıfa göre boy/şekil (sandal → slup → brigantin → kalyon, gövde seviyesiyle büyür), top sayısı kadar top, direk/yelken, bayrak/sancak, zırh kaplama, fener, sandık, gözcü sepeti, mahmuz, revir katmanları; haritada, savaş ekranının altında (iki gemi yandan), dükkânda ve ün tablosunda. "Gemi İçi": yandan kesit, borda saydamlaşır; mürettebat görev yerinde, yaralılar revirde yatar, rehineler ambar kafesinde.
**G7 Yaşayan korsan dünyası — yapıldı.** `dunya_sim.gd` + `veri/korsanlar.json`: 10 AI kaptan kendi altını, gemisi, eşyası, kadrosu, rehineleri, ünü ve kişiliğiyle; günlük gelir/maaş/moral/isyan, limanda alışveriş (dükkânla aynı kurallar), AI-AI savaşları güç formülüyle, batanların yerine yeni korsanlar. Oyuncu bir korsanla karşılaşınca onun o anki gerçek kadrosu/eşyası/gemisiyle savaşılır. HUD "Korsanlar" tuşu ün tablosu + haberler; önemli olaylar bildirim olur; dünya kayda yazılır. 100 günlük denge denemesi: aktif 10 korsan, en güçlü/medyan 3,7, tek korsanın galibiyet payı %27, 10 yeni korsan doğdu, 136 alışveriş; en büyük Gece Köpeği (Sv4).

**Sprite Atölye (etiket `ggece`, 17 sipariş, hepsi tamamlandı):** 8 dükkân eşya ikonu iyi geldi → 128 px'e küçültülüp `varliklar/uretilen/esya/` altına kondu (dükkân kartlarında görünüyor). 4 gemi sınıfı tepeden değil yandan/eğik açıyla geldi → tepeden gövde katmanına uymadığı için kullanılmadı (katmanlı kod çizimi duruyor; tarif 'strict orthographic top-down' ve referans görselle yenilenmeli). 5 NPC kıyafet hattı sayfası ince, gerçekçi gövdeyle geldi; kasabadaki tombul çizgi film karakterlerle uyumsuz ve 2048x4096 (telefon belleği) → kullanılmadı, NPC'ler composite kod çiziminde.
**Test:** `--deneme` G1-G7 denemeleri dahil "TEST TAMAM"; `--onizleme` 30 görüntü.
**Sıradaki:** Aşama B (kadro seçimi ekranı, sınıf yeteneklerinin elle tetiklenmesi), sonra C (liman ele geçirme; AI korsanlar da).

## 2026-11-29 (gece, 3. tur — devam zinciri 1/6) — G1-G7 bitti; Aşama B'den 3 yeni + 3 iyileştirme
**Durum:** G1: bitti · G2: bitti · G3: bitti · G4: bitti · G5: bitti · G6: (a)(b)(c) bitti · G7: bitti. Zincir durduruldu (kalan G maddesi yok).

**Yeni (Aşama B)**
1. **Yeteneği elle tetikleme:** mürettebatın enerjisi dolunca kartı parlar ("DOKUN!"); dokununca yetenek %20 güçlü çalışır; 5 sn dokunulmazsa kendiliğinden çalışır (eski davranış). Düşman yetenekleri kendiliğinden.
2. **Kadro seçimi:** Gemi İçi'nde kişiye dokun → "Yedeğe ayır / Savaşa al". Yedekler savaşa girmez (başlarında YEDEK rozeti); başlıkta "Savaş kadrosu n/kapasite". `oyun.savas_kadrosu()` ile aynı kural.
3. **AI rakip tahtayı okur:** düşman, oyuncunun tahtasında özel taş (4'lü, L/T, 5'li) kurulabildiğini görürse mor (kilit/sabotaj, +2,5) ve mavi (kalkan, +1,5) taşları tercih eder.

**İyileştirme**
1. Savaşta ölen mürettebat (sprite sayfası olmayanlar) yanlış yerde çiziliyordu (döndürme `Karakter.ciz` içinde sıfırlanıyordu) → `Karakter.yatik_ciz` ile yatan figür.
2. Mini harita: sis haritadaki gibi açık pus; AI korsan işareti seviyesiyle büyüyor; oyuncu gemisi altın halkalı.
3. Fidye artık limanın `fidye_carpani` ile (Başlangıç 0,8, Mercan 1,0, Fırtına 1,4). Gemi İçi başlığı okunur zeminli, durum Türkçe.

**Test:** `--deneme` yeni B denemeleriyle "TEST TAMAM"; önizlemede 25 (yedek rozeti + kadro tuşu) ve 27 (DOKUN! kartı) yenilendi; G1 siyah oranı 0.
**Sıradaki:** Aşama C — liman ele geçirme, vergi, liman tamiri/mürettebat alımı; AI korsanların da liman ele geçirmesi.

## 2026-11-29 (akşam, kullanıcı isteği) — Tombul büyük kafalı karakterler, izometrik güverte, 5 yeni NPC, daha çok konuşma ve ses
**İstek:** "tombul olsun kafası büyük olanlardan; geminin içi dediğim böyle olsun (Puzzle Pirates güverte görüntüsü); 5 yeni NPC daha, diyalogları ve konuşma seslerini artır."
- **Karakterler:** kod çizimi (`karakter.gd`) Puzzle Pirates oranlarına geçti: büyük baş (×1,5), tombul fıçı gövde ve göbek, kısa kalın bacak, iri sevimli gözler, yanak. 17 kasaba NPC'si Sprite Atölye **chibi hattından** (KayKit CC0, büyük başlı) sipariş edildi ve geldi → 64 px kareye küçültülüp `varliklar/uretilen/karakterler/<id>_sprite_sheet.*` (idle, walk, interact; 8 yön); kasabada oyuncu boyunda çiziliyor. (Kıyafet hattının ince gövdeli sayfaları kullanılmadı.)
- **Gemi içi = izometrik güverte:** yan kesit kaldırıldı; gemi çapraz üstten görünür (kıç sol altta, pruva sağ üstte), ahşap tahtalar, kırmızı küpeşte, gülle yığınlı toplar, dümen, direkler + halatlar + bayrak, hazine sandığı, ambar kapağı/merdiven. "Alt Kata İn" ile alt kat: kaptan kamarası, revir yatakları, ambar ve rehine kafesi, barut fıçıları. Tayfa görev yerinde gezinir, adları başında; yedek/savaş seçimi aynı.
- **5 yeni NPC:** Haritacı Piri Dede ve Tayfa Başı Hızır (Fırtına Kalesi), Şifacı Leyla ve Kumarbaz Zeki (Mercan), Balıkçı Kemal (Başlangıç). Yeni etkiler: hazine ipucu (haritada hazinenin çevresi açılır), tüm tayfayı iyileştirme, ziyafet (moral +15); Kemal'in canavar avı görevi (harpun verir, canavar avlanınca 120 altın); Zeki ile 30 altınına iddialı taş eşleştirme.
- **Ek konuşmalar:** Hatice (meyhane dedikodusu), Rıza (gemi büyütme → Yusuf), Kaptan Tuzsakal (korsanlar), Selim (gemi eşyası dükkânı), Falcı Nine (hazine falı → Piri), Komutan (kale), Efe (hayali).
- **Sesler:** 21 yeni Speko replik (toplam 40, hepsi seslendirilmiş).
- **Test:** `--deneme` yeni NPC/etki/görev denemeleriyle "TEST TAMAM"; önizleme 25 (güverte), 25b (alt kat), 28 ve 31-32 (chibi NPC'ler).

## 2026-11-30 (gece) — Aşama C: limanlar ve deniz fethi + 3 iyileştirme
**Durum:** G1-G7 bitti (önceki gece). Bu gece yol haritasında sıradaki aşama **C** ilerletildi.

**Yeni (Aşama C) — `betikler/liman.gd`**
1. **Liman ele geçirme (kuşatma):** 10 liman (3 kasaba + 7 küçük ada limanı). Liman ekranında "Limanı Kuşat!" → garnizona karşı eş zamanlı Match-3 **bordalama** (G4: kuşatma hep gemiden; karadan istenirse önce gemiye binilir). Zaferde liman senin, ün +20. Savaş başlığında "Garnizon N".
2. **Vergi ve liman yönetimi:** her oyun günü kendi limanının vergisi **liman kasasına** birikir (en çok 10 gün), uğrayınca "Vergiyi Topla". Garnizonu güçlendir (150 × güç, en çok 5), Gemiyi Onar (senin limanında bedava, korsan limanında 2 kat), **limana göre tayfa alımı** (başka limanda yalnız o limanın yetiştirdiği sınıflar). HUD'da "Liman" tuşu yalnız limanın yanında çıkar; Liman Kâtibi Sevda'da "Liman defterini aç" ve limanın sahibini/vergisini söyleyen yeni sohbet.
3. **AI korsanlar da liman alır:** günde en çok bir kuşatma (saldırgan ya da Sv ≥ 4, hakimiyet yarıçapında, gücü yeten); sonuç AI-AI savaşı formülüyle. Korsan limanı vergisinin üçte birini alır; uzaktayken %4 halk ayaklanması; bir korsan en çok 1 liman; batan korsanın limanı tarafsız kalır. Kolay modda Başlangıç Limanı AI'ye düşmez. Haritada iskele ucunda **liman kulesi + sahibin sancağı** (oyuncu altın, korsan kendi bayrağı + kurukafa, tarafsız beyaz, kale kırmızı), sahipli limanda hakimiyet halkası, mini haritada sahip rengi. Haberlerde "X, Y Limanı'nı ele geçirdi!", "halk ayaklandı" vb. Kayda yazılır.

**İyileştirme**
1. **Tekil tayfa adları:** düşman/AI korsan kadrosunda aynı ad tekrar ediyordu (savaşta üç "Mızrak Ali") → 30 adlık liste + `Rpg.adlari_tekillestir` (eski kayıtlar da yüklenirken düzelir).
2. **Kalabalık kadro paneli:** 7'den fazla kişide son satır gemi şeridine taşıyordu → sıkışık düzen (ad + sınıf tek blok, ince can/enerji çubukları); 8 kişilik düşman kadrosu artık sığıyor.
3. **Korsanlar/ün tablosu:** her korsanın (ve senin) tuttuğu liman sayısı küçük sancakla görünüyor; liman haberleri de akışta.

**Sprite Atölye (etiket `limanc2`):** liman kulesi (deniz feneri biçimli, iskelede) ve 4 liman ekranı ikonu (vergi sandığı, garnizon kalkanı, tamir tokmağı, kuşatma topu) geldi → `varliklar/uretilen/liman/`. İlk deneme (`limanc`) motor yeniden başladığı için düştü, ikinci tur başarılı.

**Test:** `--deneme` yeni 17 Aşama C denemesiyle "TEST TAMAM" (vergi, kasa sınırı, garnizon, onarım ücreti, limana göre tayfa, liman ekranı eylemleri, karadan kuşatma → bordalama, ele geçirme, kaçış, AI kuşatması + vergi + batınca tarafsız, oyuncu limanını kaybetme, liman kaydı, tekil adlar, Sevda bağlantısı). 100 günlük dünya: 14 AI kuşatması, 9 el değiştirme, en güçlü/medyan 5,0 (< 6), oyuncu yurdunu kaybetmedi. `--onizleme` yeni 33 (liman ekranı), 34/34b (harita sancakları, korsan limanı), 35 (kuşatma savaşı), 36 (kendi limanın); G1 siyah oranı 0.
**Sıradaki:** Aşama C'nin kalanı (ticaret rotaları / kale savunması, liman başına bina yükseltmeleri), sonra D (rehin ambarı arayüzü, sadakat/isyan).

## 2026-11-30 (gece 2) — Kullanıcı geri bildirimi G8–G14
**Durum:** G8: bitti · G9: bitti · G10: bitti · G11: bitti · G12: bitti · G13: bitti · G14: bitti · (G1–G7 önceden bitti).

- **G8 Puzzle ortası kararması — yapıldı.** Neden: büyük mor eşleşmede rakip tahtanın ortasına 6x4 hücrelik koyu "mürekkep sisi" dikdörtgeni çiziliyordu; ayrıca büyük kombolarda üst üste binen koyu gölgeli patlama yıldızları (6 adede kadar, %85 koyu gölge) tahtanın ortasını karartıyordu. Sis tamamen kaldırıldı → **mürekkepli taş**: rakibin 3-5 taşı gri "?" + mor lekeyle rengini gizler, taş yerinde ve takaslanabilir, yanında 2 eşleşme ya da 7 sn ile temizlenir; AI de rengini bilmez. Patlama yazıları en çok 3, gölge %30, daha kısa. Önizleme 37: sabotaj anında tahta tamamen görünür.
- **G9 Kaçılamayan takip — yapıldı.** Görüş menzili (kişiliğe göre), menzilin 1,5 katında / 16 sn sonra / liman-kıyı güvenli bölgesinde takip biter, 30 sn yeniden kovalamaz, "Kaçtın!" bildirimi. Kovalama hızı gemi sınıfına ve yelkene göre (sandal 169 > kalyon 138), oyuncu yelken yükseltmesiyle kaçabilir. Karşılaşmada ve savaşta "Kaç %NN": hız farkından şans; tutmazsa savaş başlar / savaş sürer (6 sn bekleme).
- **G10 Şans oyunu — yapıldı.** Zeki'nin iddialı taş oyunu yerine gerçek şans oyunu: **Gemi, Kaptan, Tayfa** zarı (`sans_oyunu.gd`), NPC ikinci atar ve akıllı oynar, eşit kargo masanın, bahis limitleri, 1:1 ödeme. Masalar: çaylak 5-30, orta 10-60 (Zeki), usta 50-200 (Emekli Kaptan Demirhan). 1000 el: orta %47-48, usta %46-48, kolay modda %50-52 (tavan %55).
- **G11 Ekonomi — yapıldı.** `veri/ekonomi.json` + TASARIM.md 12.3 tablosu; savaş ganimeti, AI gelir/maaş/ganimet, yağma oranı, başlangıç kesesi 150, **tayfa maaşı 2 altın/kişi/gün** (oyuncu da AI ile aynı) bu tablodan okunuyor. NPC zenginlik sınıfları (köylü/esnaf/tüccar/kaptan/vali); 58 NPC altın değeri denetlendi, ihlal yok. Zeki'nin eski "30 ver 70 al" iddiası kalktı.
- **G12 Kıyafet tutarlılığı — yapıldı.** Neden: karada kaptan sabit "korsan" paletiyle (kıyafetsiz), savaşta Sprite Atölye m3_kaptan sayfasıyla (kıyafetsiz), gemi içi ve dükkânda kıyafetli kod çizimiyle çiziliyordu. `karakter_gorunum.gd` tek kaynak; deneme: kıyafet giy → kara → gemi içi → dükkân → savaş, 4 sahnede aynı imza. Önizleme 40a/40b/40c.
- **G13 Korsanlar limana iner — yapıldı.** AI korsan kasaba limanına demirler (45 sn), kaptan + 2 tayfa karaya iner, iki binaya girip çıkar, dönüşte alışveriş yapar ve yola çıkar; kasabada en çok 2 korsan. "Konuş: <korsan>" → haberler, düello daveti (karada teke tek); saldırgan korsan ünlü oyuncuya meydan okur. 100 günde 121 liman ziyareti.
- **G14 5 NPC daha + konuşmalar — yapıldı.** Yeni: Rehin Tüccarı Saffet, Tamirci Elif (Fırtına Kalesi), Emekli Kaptan Demirhan, Liman Muhafızı Bekir (Başlangıç), Kaçakçı Cemil (Mercan) — kendine özgü kıyafet paleti. Tüm 22 NPC 13-21 replik, dallanan seçenekler, ünle değişen selam, söylenti/haber, dostluk ≥ 60 özel konuşması ve %10 dükkân indirimi, 22 küçük görev; NPC'ler kendi aralarında haber konuşur (19 çift). 10 yeni Speko sesi (toplam 50).

**Sprite Atölye (etiket `g14`, 7 sipariş):** 5 yeni NPC chibi sayfası (Saffet, Demirhan, Cemil, Bekir, Elif) iyi geldi → 64 px kareye küçültülüp `varliklar/uretilen/karakterler/` altına kondu (kasabada ve konuşma portresinde görünüyorlar). Mürekkep ikonu adayları tutarsız (fırça/parça sayfası) → kullanılmadı, kod çizimi "?" + mor leke duruyor. Zar masası adayı iyi ama ekran düz yeşil çuha ile çiziliyor, şimdilik kullanılmadı.
**Test:** `--deneme` G8-G14 denemeleriyle "TEST TAMAM"; `--dunya` 100 gün: tekel 5,5 (< 6), 121 liman ziyareti; `--onizleme` yeni 37-43.
**Sıradaki:** Aşama C kalanı (ticaret rotaları, liman bina yükseltmeleri), sonra D (rehin ambarı arayüzü, sadakat/isyan).

## 2026-11-30 (sabah, devam zinciri 1/6) — G maddeleri bitti; Aşama C: ticaret rotaları
**Durum:** G1–G14 hepsi bitti (önceki çalıştırma). Zincir burada durduruldu (kalan G maddesi yok); yol haritasından Aşama C ilerletildi.
- **Ticaret rotaları (yeni):** `betikler/ticaret.gd` + `veri/ekonomi.json → ticaret`. 5 mal, her liman bir malı ucuz üretir, birini pahalı ister, fiyatlar günle dalgalanır. Liman ekranında "Ticaret" sekmesi (Al 1/Al 5/Sat 1/Tümünü Sat, ambar doluluğu, her mal için en iyi satış limanı). Kargo = ambar × 4, kayda yazılır.
- **Test:** `--deneme` yeni ticaret denemesi: Başlangıç'tan 24 Rom (168 altın) → Mercan'da 408 altın, kâr 240 (bir-iki savaş kadar), ambar sınırı ve kayıt doğru; "TEST TAMAM". Önizleme 44_ticaret.
**Sıradaki:** liman bina yükseltmeleri (Aşama C kalanı), sonra D (rehin ambarı arayüzü, sadakat/isyan).

## 2026-11-30 (akşam–gece) — Kullanıcı geri bildirimi G15–G21
**Durum:** G15: bitti · G16: bitti · G17: bitti · G18: bitti · G19: bitti · G20: bitti · G21: bitti (a, b, c, d) · G1–G14 önceden bitti.
İş dört kola bölündü (dünya+gemiler, kasaba+satıcılar, gemi içi, yetenekler+savaş dengesi), sonra birleştirilip bağlandı.

- **G15 Büyük açık dünya — yapıldı.** 24000x18000 (5,8 kat), 5 bölge (Tropik Sığlar, Açık Okyanus, Sisli Fırtına, Korsan Denizi, Donanma Suları; tehlike/zenginlik/gemi ağırlığı/su tonu), tohumlu 128 ada (63 ıssız, 25 köy, 21 gizli koy, 10 şehir, 9 kale), 44 liman, 436 kayalık, 280 hazine. 2000 px parçalar: en çok ~21 aktif, gidiş yönü önden yüklenir, uzak parçalar boşalır; uzamsal dizinle sorgu 6 kat hızlı. Sis yalnız açılan hücreleri günceller; sisli bölgede keşif 620 px. Mini harita + ekran kenarında pusula (en yakın 3 yerleşim). Tohum + sis kayda yazılır (~300 bayt). Köy/şehir adaları kasaba üreticisiyle karaya çıkılabilir kasaba (27 yeni + 3 eski), gemi yaklaşınca kurulur/uzaklaşınca silinir. G1 siyah oranı tüm bölgelerde ≈ 0.
- **G16 Ada NPC'leri — yapıldı.** Başlangıç 18, Mercan 16, Fırtına 17 kişi (adlı + halk); üretilen köy ~10, şehir ~18, kale ~14. Günlük rutin (iş, meydan/pazar, meyhane, ev, nöbet). 5 ada teması (bina, renk, satıcı türleri, fiyat). Halk için Sprite Atölye köylü chibi sayfaları geldi ve bağlandı.
- **G17 Kalabalık deniz — yapıldı.** ~53-55 gemi (korsan 20-22, tüccar 12, donanma 7, balıkçı 9, kaçakçı 5), bölgeye göre; yakın 5-6 tam, uzak ~47 soyut (düğümsüz). Tüccar yağmalanabilir (kötü ün), donanma kötü ünlüyü kovalar, AI-AI donanma↔korsan↔tüccar. Korsan Denizi'nde korsan yoğunluğu artırıldı (bölge ağırlığı 8, adlı korsanlar korsan denizine de dağılır).
- **G18 Her satıcı kendi malı — yapıldı.** 11 satıcı türü, satıcı başına adetli stok (3 günde yenilenir), tema×bölge fiyatı, bazı eşyalar yalnız bazı adalarda; genel dükkân menüsü kalktı. Karaya inen AI korsanlar da o kasabanın satıcılarından alıyor (deneme: 2 alım, 329 altın).
- **G19 Gemi içinde hareket — yapıldı.** AStarGrid2D (42x14), dokun-yürü, merdivenle kat değiştirme, tayfayla konuşma + görev yeri, rutin (uyku/yemek/görev/nöbet), savaş alarmı (6 kişi 3,0 sn'de görev yerinde), Y-sıralama.
- **G20 Yetenekler — yapıldı.** 6 sınıf aktif + pasif, 4 kaptan gücü, 3 dal × 3 kademe ağaç, savaşta ikon + bekleme halkası, AI koşullu kullanım (%71-74). HUD'a "Yetenek" tuşu. Sprite Atölye yetenek ikonları (6) geldi → `varliklar/uretilen/yetenek/`.
- **G21 Denge — yapıldı** (TASARIM.md 14 DENGE ANALİZİ). (a) 500 AI-AI savaşı: stratejiler %46-53, ortalama 86 sn. (c) güç oranı 0,71 → %33, 1,54 → %78, 3,38 → %98. (d) ön saf en çok 6, kapasite sandal 4 / slup 8 / brigantin 16 / kalyon 30, 30 kişi 6 kişiden yalnız %27 güçlü. (b) 20 saatlik ekonomi: eski maaş (2/kişi/gün) gelirin %66'sını yiyordu → **0,8 maaş + 0,2 yiyecek**; şimdi gider %20-42, 1. saat slup, 2-5. saat brigantin, ~10. saat kalyon, 20. saatte eldeki altın gelirin %3'ü (enflasyon yok). AI korsan maaşı da aynı tablo; 100 günlük dünya tekel 2,1 (< 6).
- **Bağlama/düzeltmeler (ana oturum):** kasaba üretici ↔ dünya adası boyutu (köy 11-12x8-9, şehir 15-16x10-11), AI güç puanında kalabalık kadronun canı azalan getiriyle, gemi içi "Ön saf n/6 · Tayfa n/kapasite", bildirim yazısı üst tuşların altına, pusula etiketleri sol tuşlardan uzak.

**Test:** `--deneme` "TEST TAMAM" (G15-G21 denemeleri dahil, başarısız yok); `--ekonomi`, `--dunya` hedef aralıkta; önizleme 50-53, 55-59, 60-63, 65-68 yeni.
**Bilinen küçük sorunlar / sıradaki:** geç oyunda (20. saat güç ×13) dengi rakip azalıyor → Korsan Denizi/donanma amiral gemileri büyütülmeli ve geç oyun para yutucuları (liman bina yükseltmeleri) eklenmeli (Aşama C kalanı); 4 yeni satıcı NPC replikleri seslendirilmedi; gemi içinde kaptanın konumu kayda yazılmıyor; kalabalık yemekte ad etiketleri üst üste binebiliyor.

## 2026-12-01 (gece) — G22: takılma / kasma analizi ve çözümü
**Durum:** G22: bitti (ana takılmalar giderildi; kasaba/deniz karo atlası sıradaki iyileştirme) · G15–G21, G8–G14, G1–G7 önceden bitti.
- **Ölçüm aracı:** `betikler/performans.gd` → `-- --performans` (deniz seyri, kalabalık deniz, gün bitişi, limana yaklaşma, karaya çıkış, kasaba, gemi içi, liman ekranı, Match-3, geçişler; ortalama / %1 düşük / en kötü / spike / çizim çağrısı / düğüm / bellek). Headless'ın kare başına 6,9 ms uykusu ölçümde kapatıldı. `--sahne=savas` yalnız savaş. Teşhiste her `_process/_draw` geçici sarılıp spike karelerinde en pahalı bölümler yazdırıldı.
- **Bulunan nedenler:** (1) sprite sayfaları ilk çizimde ana iş parçacığında yükleniyordu (8-16 ms/sayfa → karaya çıkış 39 ms, gemi içi 57 ms, savaş açılışı 115 ms); (2) prosedürel müzik/efekt ilk kullanımda üretiliyordu (deniz müziği 90 ms, savaş 37 ms); (3) yazı tipi glifleri her boyut/kontur için ilk kullanımda (46 çift ≈ 80 ms); (4) uzak gemiler ve dünya günü tek karede; (5) opak ekranların arkasında dünya çizilmeye devam ediyordu (~600 çağrı), Match-3 taşları taş başına 3-6 çağrı.
- **Çözümler:** arka planda sayfa yükleme (`Karakter.sayfalari_on_yukle`), `WorkerThreadPool` ile ses sentezi (müzik beklemeden sonra başlar), `isitici.gd` glif ısıtma (kare başına 1,5 ms, ~1 sn), `dunya_sim._gun_parcali_isle` (sonuç birebir aynı), uzak gemiler kare başına en çok 8, `tam_ekran_opak` ile arkadaki dünyayı gizleme, savaş taşı atlası (piksel farkı 0,004 → görüntü aynı), ada/kayalık karo atlası (96 karo tek doku, kenar uzatmalı; fark 0,027 → görüntü aynı), 120 Hz telefonda 60 FPS sınırı.
- **Sonuç:** geçişlerde en kötü kare 39/57/23/115/57 ms → 2,4/4,8/6,4/8,4/6,5 ms; çizim çağrısı Match-3 1502 → 456, liman ekranı 1578 → 390, gemi içi 1072 → 420, kasaba 685 → 426, deniz 313 → 184. Tablo TASARIM.md 15.
- **Test:** `--deneme` "TEST TAMAM" (yeni `deneme_g22.gd`: parçalı gün = tek seferlik gün, 49/49 uzak gemi ilerliyor, sayfa/ses önbelleği, örtü gizle/aç); `--onizleme` 66 görüntü, G1 siyah oranı 0; eski görüntülerle yan yana bakıldı, farklar yalnız canlı durum (NPC konumu, taş dizilimi).
- **Sıradaki:** kasaba binaları/NPC etiketlerini ve savaş kadro yazılarını toplu çizme, gerçek telefonda ölçüm; ardından Aşama C kalanı (liman bina yükseltmeleri, geç oyun para yutucuları), Aşama D.
- **Sprite Atölye:** açık sipariş PR'ı yoktu; `siparis.json`'da 21 üretilmemiş kalem (5 taş + 2 özel taş tek tarzda yeniden, 6 kasaba binası, 4 gemi sınıfı, korsan/düşman sayfası, mürekkep ikonu, zar masası) için `siparis.yml` gönderildi (01:23 UTC, etiketsiz → tüm liste yeniden üretiliyor). Sonuç **PR olarak** gelecek: sonraki gece incelenmeli — yalnız eksik kalemler alınmalı; mevcut chibi NPC/m3 sayfalarının üzerine kıyafet hattı (ince gövde) sayfaları YAZILMAMALI. Taşlar gelirse savaş taş atlası (`Cizim.atlas_kur`) onları otomatik kullanır.
