# Sea of Puzzle — Tasarım Belgesi (TASARIM.md)

> Kaynak: kullanıcı kararı, 29 Kasım 2026. Oyun artık **Commandos 2: Men of Courage + Puzzle Pirates + Candy Crush Saga**
> mekaniklerini birleştiren, korsan temalı bir deniz fethi ve taktik RPG oyunu. Görseller ve isimler tamamen özgündür;
> adı geçen oyunlardan yalnızca mekanik ilhamı alınır. Motor: **Godot 4.3 + GDScript** (belgedeki HTML5/JS mimarisi Godot'ya uyarlandı).

## KESİN KURAL — tek savaş mekaniği
Oyundaki **TÜM savaşlar** yalnızca aşağıdaki **eş zamanlı Candy Crush tarzı Match-3 dövüşüyle** yapılır.
Eski savaş mekanikleri (16x16 turlu savaş tahtası `savas.gd`, Kılıç Düellosu `duello.gd`, Bordalama Baskını `baskin.gd`)
savaş akışından çıkarıldı. Dosyaları silinmedi: `baskin.gd` meyhanedeki dostane taş oyunu olarak, gemi istasyonu
puzzle'ları (Yelken/Tamir/Pompa/Top) denizdeki gemi işleri olarak yaşamaya devam eder; savaşa doğrudan girmezler
(Top istasyonunun ürettiği gülleler savaşa **başlangıç enerjisi** olarak taşınır).

---

## 1. Tasarım sütunları (kullanıcının tam metni)

1. **Görsel dil ve sahne:** 2.5D izometrik kamera. Karakterler Commandos 2'deki gibi her biri farklı siluet, duruş, ekipman ve
   uzmanlığa sahip, sol üstten tutarlı ışık ve gölgeli, 3D'den 2D'ye render edilmiş gibi hacimli taktik birimler. İki katmanlı
   izometrik harita: Zemin katmanı (deniz, kum, ahşap güverte) + Nesne/Etkileşim katmanı (toplar, direkler, sandıklar, portallar,
   NPC'ler); Y-sorting ile derinlik. Parçalı (composite) karakter: Gölge → Gövde → Kıyafet/Zırh → Şapka/Saç → Silah katmanları;
   çalışma zamanında renk tonu değişimiyle (modulate/shader) yüzlerce benzersiz korsan ve düşman. (Önceki kullanıcı kararı da
   geçerli: tek ortak gerçekçi gövde, karakter başına sadece kıyafet ve eldeki eşya değişir; görseller Sprite Atölye'den.)
2. **Oynanış döngüsü ve deniz fethi:** Strateji haritasında oyuncu gemisiyle adalar, limanlar, ticaret rotaları ve düşman kaleleri
   arasında seyreder. Ele geçirilen liman: vergi geliri, gemi tamiri, mürettebat alımı, harita hakimiyeti. İki savaş modu (ikisi de
   Match-3 ile): a) Mürettebatlı gemi savaşı / bordalama: kaptan + seçilen kadro düşman gemisi ve tayfasına karşı; mürettebatın güç ve
   sınıfları savaşa doğrudan etki eder. b) Birebir kaptan düellosu: mürettebat yok; yalnızca iki kaptanın canı, ekipman bonusu ve taş
   eşleştirme hızı.
3. **Eş zamanlı Match-3 dövüş:** Sıra yok. Solda oyuncunun, sağda düşman kaptanın kendi 8x8 tahtası; iki taraf AYNI ANDA gerçek
   zamanlı oynar. Hız, kombo zinciri, tahta kontrolü belirleyici. Taşlar: Kırmızı (Kılıç/Top) fiziksel hasar + zırh kırma; Mavi
   (Kalkan/Dümen) savunma bariyeri + düşman taşlarının düşme hızını yavaşlatma; Yeşil (Cerrah/İksir) kaptan ve yaralı mürettebat HP
   yenileme, zehir/kanama silme; Sarı (Barut/Enerji) mürettebat özel yetenek barı + kritik çarpanı; Mor (Korsan Hilesi/Sabotaj) rakip
   tahtada taş zincirleme/kilitleme, mürekkep/sis ile görüş daraltma veya karıştırma. Özel taşlar: 4'lü → satır/sütun temizleyen
   Çizgili Taş; L/T → 3x3 patlayan Barut Fıçısı; 5'li → seçilen renkteki tüm taşları patlatan Lanetli Pusula.
4. **Mürettebat gücü, yaralanma, ölüm, rehin:** Her mürettebatın Saldırı, Savunma, Hız, Sadakat puanı var. Toplam mürettebat gücü
   patlatılan taşların temel hasarını ve kalkan değerini matematiksel olarak çarpar. Mürettebat kendi enerji barı doldukça pasif
   saldırı/destek yapar. Yüksek kombolar kaptanla birlikte ön saftaki mürettebata da hasar verir. HP'si sıfırlanan önce "Baygın/Ağır
   Yaralı" olur; savaş bitmeden tedavi edilmezse veya alan hasarı alırsa kalıcı ÖLÜR. Rehin: bayılan veya morali kırılıp teslim olan
   düşman mürettebatı (hatta kaptanı) rehin alınabilir, ambarda tutulur; 4 kullanım: (1) limanda fidyeye satma, (2) esir düşen kendi
   mürettebatımızla takas, (3) ikna/sadakat süreciyle tayfaya katma, (4) savaşta güvertede koz olarak gösterip düşman moralini ve
   hamle hızını düşürme.
5. **Karakterler ve yapay zekâ:** Sınıflar — Topçu/Bombacı (Kırmızı+Sarı kombolarda alan hasarı bonusu), Dümenci/Gözcü (Mavide
   kaçınma; düşmanın özel taş oluşturmasını önceden uyarır), Gemi Cerrahı (Yeşil iyileştirmeyi artırır, baygının ölmesini engeller),
   Sızma Uzmanı/Casus (Morla rakibe kilitli taş gönderir, rehin alma şansını artırır), Ağır Kılıç Ustası (ön safta kaptana gelen hasarı
   üstüne çeker). Düşman AI rastgele vurmaz: kendi tahtasında geçerli eşleşmeleri gerçekten tarar, 4'lü/5'li ve özel taşları
   önceliklendirir, kendi mürettebat gücüne göre hamle hızı (APM) vardır. Moral/sadakat: ganimet paylaşılmazsa veya çok mürettebat
   ölürse moral düşer, isyan riski doğar.
6. **Ses:** hibrit ses yöneticisi — dosya yoksa prosedürel efekt üretir (Godot AudioStreamGenerator), dosya varsa onu çalar. Kombo
   zinciri arttıkça perdesi yükselen taş kırılma ve kılıç şakırtısı; Kırmızıda top gürlemesi ve tahta parçalanması, Mavide ahşap
   kalkan darbesi, Yeşilde iksir tınısı; bayılma ve rehin alınmada belirgin uyarı sesi. Uyarlanabilir müzik: açık denizde sakin
   korsan melodisi, savaşta yüksek tempolu davul ve yaylıya crossfade.

**Kolay mod** (kullanıcı kararı): düşman AI'nin APM'i düşük; oyun gereksiz zorlaştırılmaz.

---

## 2. Klasör yapısı (Godot uyarlaması)

```
oyun.tscn                       sadece kök düğüm; sahneler kodla kurulur
betikler/
  oyun.gd                       ana oyun: deniz, kara, karşılaşma → Match-3 savaş girişi, kayıt, deneme/önizleme
  durum/rpg.gd                  State/RPG: veri yükleme, kadro, güç çarpanları, hasar/kalkan/iyileşme formülleri,
                                baygın→ölüm, rehin alma, moral; kayıt için sözlük biçimi
  savas/match3_motoru.gd        Match3Engine: 8x8 tahta, takas, eşleşme, özel taşlar, kademe, yerçekimi/doldurma,
                                olası hamleler, karıştırma (saf mantık, çizimsiz → birim denemeli)
  savas/savas_yoneticisi.gd     BattleController: iki tahtayı aynı anda işler/çizer, taş etkileri, mürettebat panelleri,
                                durum etkileri (kalkan, yavaşlama, sis, kilit, zehir), bitiş ve rehin ekranı
  savas/murettebat_ai.gd        CrewAI: düşman hamle seçimi (tarama + puanlama), APM zamanlayıcı, mürettebat pasif yetenekleri
  ses_yoneticisi.gd             AudioManager: dosya varsa dosya, yoksa prosedürel sentez (önbellekli); kombo perdesi;
                                uyarlanabilir müzik (deniz ↔ savaş crossfade)
  harita/cizim.gd               Map/Renderer: parlak taş çizimi (Sprite Atölye görseli > Kenney > kod), izometrik
                                dönüşümler (iki katmanlı harita için ortak yardımcılar)
  varlik.gd, ses.gd             varlık yükleyici, temel ses (ses_yoneticisi bundan türer)
  deniz.gd, gemi.gd, korsanlar.gd, canavarlar.gd, kasaba.gd, karakter.gd, diyalog.gd, arayuz.gd, joystick.gd ...
  puzzle/                       gemi istasyonları + meyhane taş oyunu (savaş dışı)
  savas.gd                      ESKİ 16x16 savaş tahtası (arşiv, savaş akışında kullanılmaz)
veri/
  gemiler.json                  Gemi şeması + örnekler
  murettebat.json               Mürettebat NPC şeması: sınıflar, oyuncu başlangıç kadrosu, düşman kadro şablonları
  limanlar.json                 Liman şeması (vergi, tamir, alım, hakimiyet) + örnekler
  rehin.json                    Rehin şeması + fidye/takas/ikna/koz kuralları
  kasabalar.json, diyaloglar.json
varliklar/                      Kenney CC0 + Sprite Atölye çıktıları (varliklar/uretilen/)
```

## 3. Veri şemaları (örnekler `veri/` altında)

### Gemi (`veri/gemiler.json`)
```json
{"id": "sloop", "ad": "Martı Kanadı", "sinif": "slup", "govde_max": 100, "top_sayisi": 6, "ambar": 4,
 "kadro_kapasitesi": 5, "hiz": 1.0, "zirh": 0, "fiyat": 0, "gorunus": "gemiler/gemi_05.png"}
```
- `ambar`: rehin kapasitesi. `kadro_kapasitesi`: savaşa alınabilecek en çok mürettebat.

### Mürettebat NPC (`veri/murettebat.json`)
```json
{"id": "topcu_bora", "ad": "Bora", "sinif": "topcu", "saldiri": 14, "savunma": 6, "hiz": 8, "sadakat": 70,
 "can_max": 60, "can": 60, "durum": "saglam", "gorunus": "m3_topcu", "palet": "topcu", "ton": 0.0}
```
- `sinif`: `topcu | dumenci | cerrah | casus | kilic_ustasi | tayfa | kaptan`
- `durum`: `saglam | yarali | baygin | olu | esir` (esir = düşmanın elinde, takasla geri alınır)
- `gorunus`: Sprite Atölye sayfa kimliği (`varliklar/uretilen/karakterler/<gorunus>_sprite_sheet.png`); yoksa `palet` ile kod çizimi.
- `ton`: çalışma zamanı renk tonu kayması (0-1), aynı paletten farklı korsanlar.

### Liman (`veri/limanlar.json`)
```json
{"id": "mercan", "ad": "Mercan Kasabası", "sahip": "tarafsiz", "vergi": 25, "tamir_fiyat": 1, "alim": ["topcu", "cerrah"],
 "garnizon": {"guc": 2, "kadro": "kale_muhafizi"}, "hakimiyet_yaricap": 900, "fidye_carpani": 1.0}
```
- `sahip`: `oyuncu | tarafsiz | korsan | kale`. Ele geçirilince `oyuncu` olur, vergi her gün (oyun içi) kasaya.

### Rehin (`veri/rehin.json`)
```json
{"id": "r_kizil_1", "ad": "Kızıl Dalga tayfası Sami", "sinif": "tayfa", "kaynak": "Kızıl Dalga", "kaptan_mi": false,
 "deger": 45, "ikna": 0, "sadakat": 20, "yakalanma": "2026-11-29", "uyeden": {"...mürettebat kaydı..."}}
```
- 4 kullanım: `fidye` (limanda `deger × fidye_carpani` altın), `takas` (esir kendi adamımızla bire bir; kaptan ikiye bir),
  `ikna` (her liman ziyaretinde ikna +20..35; 100 olunca tayfaya katılır, sadakat 30'dan başlar),
  `koz` (savaşta güvertede gösterilir: düşman morali −15 ve APM ×0,85; rehin kaptansa iki katı).

---

## 4. Eş zamanlı Match-3 dövüş — kurallar

- **Tahtalar:** oyuncu solda, düşman kaptanı sağda; her biri 8x8, 5 renk. Taşlar takas edilir (sürükle ya da iki dokunuş).
  Geçersiz takas geri seker. Sıra yok: iki taraf aynı anda oynar, kendi kademesi çözülürken kendi tahtası kilitlidir.
- **Kademe (kombo):** bir takasın ardından düşen taşlarla oluşan her yeni eşleşme kademe `k` artırır.
  Kademe çarpanı `K = 1 + 0,25 × (k − 1)`. Kademe ≥ 3 ya da özel taş patlaması "büyük vuruş"tur.
- **Taş etkileri (bir kademede patlayan n taş için):**
  | Renk | Etki |
  |---|---|
  | Kırmızı (Kılıç/Top) | hasar `n × 4 × A × K × Kr`; önce rakibin kalkanından düşer; kalkanı ayrıca `n × 2` eritir (zırh kırma) |
  | Mavi (Kalkan/Dümen) | kalkan `+ n × 3 × D` (en çok 60); `n ≥ 4` ise rakibin düşme hızı 4 sn %60 yavaşlar |
  | Yeşil (Cerrah/İksir) | kaptan `+ n × 2,5 × C`, yaralı/baygın mürettebat `+ n × 1,5 × C`; zehir/kanama silinir |
  | Sarı (Barut/Enerji) | mürettebat enerjisi `+ n × 6 × H`; kritik yükü `+ n × 0,05` (sonraki kırmızıda `Kr = 1 + yük`, en çok 2) |
  | Mor (Hile/Sabotaj) | sabotaj yükü `+ n`; her 3 yükte rakip tahtada 1 taş kilitlenir; tek kademede `n ≥ 5` → rakibin 3-5 taşı **mürekkeplenir** (G8) |
- **Özel taşlar:** 4'lü sıra → **Çizgili Taş** (yatay 4 → satırı, dikey 4 → sütunu temizler);
  L/T → **Barut Fıçısı** (3x3); 5'li → **Lanetli Pusula** (renksiz; takas edildiği taşın rengindeki tüm taşları patlatır;
  pusula + pusula = tüm tahta; zincirde kendiliğinden patlarsa tahtadaki en çok renk).
- **Kilitli taş (zincir):** takas edilemez; içinde bulunduğu eşleşme ya da patlama zinciri kırar (taş yerinde kalır).
- **Mürekkepli taş (G8, 30 Kasım):** eski "mürekkep sisi" (tahtanın ortasını karartan dikdörtgen) KALDIRILDI. Artık rakibin 3-5 taşının
  rengi gizlenir (gri taş + "?" + mor leke; tahta ve taşlar hep görünür). Taş takas edilebilir; yanında 2 eşleşme olunca ya da 7 sn sonra
  temizlenir, kendisi eşleşirse hemen. AI mürekkepli hücrenin rengini bilmez. Patlama yazıları da küçültüldü (en çok 3, %30 gölge).
- **Hamle kalmazsa** tahta karıştırılır ("Dalga tahtayı karıştırdı!").

### 4.1 Mürettebat gücü formülü (açık matematik)
Sağlam mürettebat için durum katsayısı `m = 1`, yaralı `m = 0,6`, baygın/ölü `m = 0`; sadakat katsayısı `s = sadakat / 100`.

```
A (saldırı çarpanı)  = 1 + Σ (saldiri_i × m_i × s_i) / 100            + ekipman_saldiri
D (savunma çarpanı)  = 1 + Σ (savunma_i × m_i × s_i) / 100            + ekipman_savunma
C (cerrahi çarpan)   = 1 + 0,5 × [cerrah ayakta]  + Σ (savunma_i × m_i × s_i) / 400
H (enerji çarpanı)   = 1 + Σ (hiz_i × m_i × s_i) / 200
APM (dakikada hamle) = taban_apm(zorluk) × (1 + Σ (hiz_i × m_i) / 150) × (koz rehin varsa 0,85)
```
- `taban_apm` (G2, 29 Kasım akşamı): **kolay 26, normal 36, zor 48** (eskisi 13/22/32 — düşman çok yavaştı); tavan 70. Kolay mod varsayılan. Oyuncunun APM'i elinin hızıdır.
- AI'nin düşünme sayacı kendi kademesi çözülürken de işler: tahta durulur durmaz hamle gelir. Açılıştaki ilk hamle 0,6 sn. Kolay modda bekleme ±%20 oynar ve %15 olasılıkla ikinci en iyi hamle seçilir (eskisi ±%30, %25).
- Düello modunda kadro yoktur: `A = 1 + ekipman_saldiri`, `D = 1 + ekipman_savunma` (kaptanın kılıç/zırh bonusu).
- **G4 — savaş modu yere göre:** KARADA her savaş teke tek kaptan düellosudur (mürettebat ve gemi bonusu yok); GEMİDEYKEN (denizde) her savaş mürettebatlı bordalamadır. `oyun.savas_modu_yer()` istenen modu ezer. Karadaki düellolar: Silahçı Kara Ferhat'ın talimi (`savas:talim`).
- Örnek: Bora (S14, sadakat 70) + Deniz (S9, sadakat 80) → `A = 1 + (14×0,7 + 9×0,8)/100 = 1,17`.

### 4.2 Hasar dağılımı, baygınlık, ölüm
- Gelen hasar önce **kalkana**, sonra **kaptana** gider.
- Ağır Kılıç Ustası ayaktaysa kaptana gelen hasarın **%35'ini** üstüne çeker.
- **Büyük vuruş** (kademe ≥ 3 ya da özel taş) ayrıca ön saftaki (ilk 2 + kılıç ustası) bir mürettebata `hasar × 0,4` **alan hasarı** verir.
- Mürettebatın canı 0 → **Baygın**; `ölüm sayacı` başlar (kolay 22 sn). Yeşil ile tedavi edilirse %30 canla kalkar (yaralı).
  Sayaç biterse ya da baygınken alan hasarı alırsa **kalıcı ölür**. **Gemi Cerrahı** ayaktaysa sayaç işlemez.
- Savaş sonunda tedavi edilmemiş baygınlar: cerrah ayaktaysa yaralı olarak kurtulur, değilse ölür.
- Kaptanın canı 0 → savaşı kaybeder (oyuncu ölmez; gemi limana çekilir). Düşman kaptanı 0 → baygın, rehin alınabilir.

### 4.3 Moral, teslim ve rehin
- Düşman morali 100'den başlar; her bayılan düşman −15, ölen −20, koz rehin −15; **morali 15'in altına inen tayfa teslim olur** (zafer).
- Zaferde rehin alma şansı (her baygın ya da teslim olan düşman için):
  `şans = 0,55 + 0,25 × [casus ayakta] + (teslim ise 0,35)` (en çok 1). Düşman kaptanı baygınsa `0,45 + casus`.
  Ambar kapasitesi (`gemi.ambar`) doluysa fazlası bırakılır.
- Oyuncu kadrosunun morali: zafer +5, ganimet paylaşımı (bakım payı dışı) +3, ölen her mürettebat −12. Moral < 25 → isyan riski (aşama D).

### 4.4 Mürettebat sınıfları ve enerji (pasif yetenekler)
Enerji barı sarı taşlarla ve zamanla (`hiz / 10` saniyede) dolar. 100'de oyuncunun kartı parlar: dokununca yetenek **×1,2** güçle çalışır, 5 sn dokunulmazsa kendiliğinden (düşmanınki hep kendiliğinden). Savaşa girecekler Gemi İçi'nden seçilir (yedekler girmez):
| Sınıf | Pasif | Ek etki |
|---|---|---|
| Topçu/Bombacı | Top salvosu: `14 × A` hasar | Kırmızı+Sarı aynı kademede → `+%25` alan hasarı |
| Dümenci/Gözcü | Dümen kırma: kalkan `+18 × D` | Mavi ile %15 kaçınma; rakip özel taş kurmak üzereyken "Gözcü: dikkat!" uyarısı |
| Gemi Cerrahı | Pansuman: kaptan `+16 × C`, bir baygını kaldırır | Yeşil `+%50`; baygın ölüm sayacı durur |
| Casus/Sızma | Sabotaj: rakip tahtada 3 taş kilitler | Mor yükü `+1`; rehin şansı `+%25` |
| Ağır Kılıç Ustası | Kılıç hamlesi: `10 × A` hasar | Kaptana gelen hasarın %35'ini üstüne alır |
| Tayfa | Bağırış: kendi kaptanına `+6` kalkan | — |

### 4.5 Düşman AI (CrewAI)
- Her düşünme anında **tüm 112 komşu takası** dener (tahtayı gerçekten tarar), mürekkepli (rengi gizli) hücreleri hesaba katmaz.
- Puan: `taş sayısı + 10 × [5'li] + 7 × [L/T] + 5 × [4'lü] + 4 × (yakalanan özel taş) + renk isteği`.
  Renk isteği duruma göre: canı < %50 → yeşil +3; kalkansızsa mavi +2; oyuncu kalkansızsa kırmızı +2; casus varsa mor +1;
  **oyuncunun tahtasında özel taş kurulabiliyorsa** (AI rakip tahtayı tarar) mor +2,5 ve mavi +1,5.
- Kolay modda AI ara sıra (%15) ikinci en iyi hamleyi seçer ve düşünme süresine ±%20 oynama eklenir (G2).
- Hamle arası bekleme `60 / APM` saniye; mavi yavaşlatması ve tahtada 3+ mürekkepli taş bu süreyi uzatır.

---

## 5. Ses
- `ses_yoneticisi.gd`: `cal(ad)` → `varliklar/ses/<ad>.ogg` varsa dosya; yoksa **prosedürel sentez**. Telefon performansı için
  AudioStreamGenerator'ı her karede beslemek yerine sentez bir kez `AudioStreamWAV` tamponuna yazılır ve önbelleğe alınır
  (aynı prosedürel ses, sıfır kare maliyeti).
- Sesler: `tas_kir` (kademe arttıkça perde yükselir), `kilic` şakırtısı, `top_gurleme`, `tahta_parca`, `kalkan_darbe`, `iksir`,
  `enerji`, `sabotaj`, `bayilma` (uyarı), `rehin` (uyarı çanı), `zafer`, `yenilgi`, `pusula`.
- Müzik: `muzik("deniz")` sakin korsan melodisi (pentatonik arpej + bas), `muzik("savas")` hızlı davul + yaylı ostinato;
  iki çalar arasında 1,2 sn crossfade.

## 6. Yol haritası
| Aşama | İçerik | Durum |
|---|---|---|
| **A** | TASARIM.md, veri şemaları, eş zamanlı 8x8 Match-3 dövüş (5 renk, 3 özel taş), güç çarpanları, can/baygın/ölüm, rehin, prosedürel ses; savaş girişi bu ekrana bağlı, eski savaşlar çıkarıldı | **tamam (29 Kasım gecesi)** |
| G1-G7 | Kullanıcı geri bildirimi (29 Kasım akşamı): harita kararması, düşman hızı, dükkân, kara=düello/gemi=mürettebat, 5 NPC, katmanlı gemi + iç sahne, yaşayan korsan dünyası | **tamam (29 Kasım gecesi 2)** |
| B | Bordalama ve düello modlarının ayrışması (ekipman, kadro seçimi), sınıf yeteneklerinin elle tetiklenmesi, AI'nin rakip tahtayı okuması | **büyük ölçüde tamam (29 Kasım gecesi 3)**; kalan: sınıf yetenek ağacı |
| C | İzometrik deniz/strateji haritası: adalar, limanlar, rotalar, kaleler; liman ele geçirme, vergi, tamir, mürettebat alımı | **çekirdek tamam (30 Kasım gecesi)**: 10 liman, kuşatma, vergi kasası, garnizon, onarım, limana göre tayfa alımı, AI kuşatmaları, harita sancakları; kalan: ticaret rotaları, izometrik strateji haritası görünümü |
| D | Rehin ambarı ve 4 kullanımın arayüzü, moral/sadakat ve isyan | |
| E | Composite karakter + renk tonu, Sprite Atölye görselleri, Y-sıralı iki katmanlı güverte sahneleri, uyarlanabilir müzik | |
| F | Online (Nakama) ve Google Play | |

---

## 7. Dükkân, eşya ve gemi yükseltmeleri (G3) — `betikler/dukkan.gd`, `veri/esya.json`, `veri/gemi_yukseltme.json`
- Eşya yuvaları: silah, zırh, şapka, ceket, tılsım (seviye 1-4). Bonus anahtarları: `saldiri`, `savunma`, `hiz`, `can`, `kalkan`,
  renkler `kirmizi/mavi/yesil/sari/mor` (oran).
- **Kaptan:** `ekipman_saldiri = Σ saldiri / 100`, `ekipman_savunma = Σ savunma / 100` (4.1'deki A ve D'ye eklenir),
  `can_max = can_taban + Σ can`, savaş başı kalkan `= Σ kalkan`.
- **Mürettebat:** eşya puanı statına eklenir: `stat_etkin = stat + Σ eşya` (4.1 formülünde sadakat ve durumla çarpılır), `can_max += Σ can`.
- **Gemi (yalnız gemideyken/bordalama):** `ekipman_saldiri += Σ gemi saldırı / 100 + 0,02 × top_sayi`, `ekipman_savunma += Σ gemi savunma / 100`,
  kalkan `+= Σ gemi kalkan`. Yükseltme bonusu = seviye_bonus × (seviye − taban).
- **Renk bonusu:** `etki × (1 + Σ oran)`; kaptan + gemi tam, mürettebat tılsımı yarım sayılır. Kırmızı hasarı, mavi kalkanı, yeşil iyileşmeyi,
  sarı enerji ve kritik yükünü, mor sabotaj yükünü çarpar.
- Gemi sınıfları: sandal (2 top yuvası, kadro 2, ambar 1) → slup (6, 5, 4) → brigantin (10, 6, 6; 1100 altın) → kalyon (16, 8, 10; 2800 altın).
  Kadro kapasitesi savaşa alınan mürettebatı, ambar rehin kapasitesini sınırlar; sınıfın `hiz` çarpanı ve yelken seviyesi seyir hızını belirler.
- Satın alınan eşyanın yerinden çıkan eski eşya sandığa gider; sandıktan kuşanmak bedavadır. Hepsi kayda yazılır.
- Mürettebat kiralama: tayfa 60, topçu/dümenci 120, cerrah/casus 140, kılıç ustası 160 altın (kadro kapasitesi kadar).

## 8. Katmanlı gemi ve gemi içi (G6) — `betikler/gemi_gorunum.gd`
- Tepeden katmanlar: gölge → gövde (sınıf boyu × (1 + 0,04 × (gövde_sv − 1))) → zırh kaplama → güverte → sandık/ambar kapağı/revir → toplar
  (top_sayi kadar, kalite rengi demir/tunç/altın) → mahmuz → direk + yelken (sınıfın direk sayısı; yelken seviyesi kumaşı iyileştirir) →
  gözcü sepeti → bayrak/sancak → fener. Aynı çizim oyuncu gemisinde, AI korsanlarda, dükkânda, ün tablosunda kullanılır; yandan görünüşü
  savaş ekranının altında iki gemiyi gösterir. Sprite Atölye `varliklar/uretilen/gemiler/<sinif>.png` gelirse gövde katmanının yerini alır.
- İç sahne (HUD "Gemi İçi"): yandan kesit, dış borda açılışta saydamlaşır. Katlar: üst güverte (dümen, direkler, pruva), top güvertesi,
  alt kat (kaptan kamarası, revir, ambar + kafes, barut). İstasyonlar: topçu → top, dümenci → dümen (ikincisi gözcü sepetinde),
  cerrah → revir, casus → ambar, kılıç ustası → pruva, tayfa → güverte; baygın/ağır yaralı → revir yatağı; rehineler → ambar kafesi.
  İki katman: zemin (gövde/kat/oda) + nesneler ve karakterler Y-sıralı. Basit boşta dolaşma; görünmeyen sahne hiç işlenmez.

## 9. Yaşayan korsan dünyası (G7) — `betikler/dunya_sim.gd`, `veri/korsanlar.json`
- 10 AI korsan kaptanı (kişilik: saldırgan/tüccar/temkinli). 1 oyun günü = 30 sn. Gün sonu: gelir `(20 + 5·Sv + 4·sınıf) × (tüccar 1,6) × (kolay 0,8)`
  − maaş `1,0·tayfa (0,8 maaş + 0,2 yiyecek) + 3·sınıf + 2·Sv^1,5`; maaş ödenemezse moral düşer, moral < 20'de isyan (tayfa gider). Onarım ve iyileşme.
- Limanda alışveriş: dükkânla aynı fiyat ve kurallar (kolay modda AI için %25 pahalı), kişiliğin harcama sırasıyla en çok 2 alım; rehinleri fidyeye satar.
- AI-AI savaşı (ekranda oynanmaz): `G = (kaptan_can + 0,6·Σ ayakta can) × A × D × (1 + 0,04·top·kalite) × (0,5 + gövde/200)`,
  `P(a) = Ga^1,5 / (Ga^1,5 + Gb^1,5)`; güç oranı > 2,2 ise zayıf %65 kaçar. Kazanan: kaybedenin altınının %40'ı + 20, ün
  `(10 + 5·Sv_kaybeden) × min(1, G_kaybeden/G_kazanan)` (zayıfı ezmek az ün), rehin (ambar kadar). Kaybeden: %15 ölü, %17 rehin, kalanı yaralı;
  gövde −30..65; batarsa 2-4 gün sonra yerine yeni küçük korsan doğar (4 gün kavgasız).
- Oyuncu bir korsanla karşılaşınca savaş o korsanın gerçek kaptan/kadro/eşya/gemisiyle kurulur; zaferde altınının %35'i yağmalanır, korsan batar.
- Bilgi: Kulak Nuri (söylenti + ün tablosu), HUD "Korsanlar" tuşu (sıra, seviye, gemi, tayfa, altın, galibiyet, son yendiği + haberler).
- Denge denemesi (`-- --dunya`, `--deneme` içinde): 100 günde aktif ≥ 7, en güçlü/medyan < 6, tek korsanın galibiyet payı < %50, altın patlamaz.

## 10. Harita kararması düzeltmesi (G1)
- Neden: keşif yarıçapı (650) ekranın yarı köşegeninden (~734) küçüktü ve sis %92 koyu dikdörtgenlerdi → ilerlerken ekranın önü siyah.
- Çözüm: keşif yarıçapı 1000 + gemi yönünde 480 px ileri bakış; sis siyah değil açık deniz pusu (%62, altından deniz görünür), hücre başına
  1 piksellik doku (tek çizim); varsayılan temizleme rengi deniz mavisi; kasabalar 1250 px önden işlenir; karo/gemi/kasaba dokuları
  açılışta `ResourceLoader.load_threaded_request` ile arka planda yüklenir. Önizlemede hareket halinde 3 karede siyah oranı %0.

## 11. Limanlar ve deniz fethi (Aşama C) — `betikler/liman.gd`, `veri/limanlar.json`
- **Limanlar:** 3 kasaba limanı (`veri/limanlar.json`) + haritadaki küçük liman adaları (kodda varsayılanla: vergi 12-21, garnizon 1-2,
  tamir 1, adaya göre 2 sınıf tayfa). Ad tekrar ederse "İskelesi"/"Barınağı" eklenir. Toplam 10 liman.
- **Sahiplik:** `oyuncu | tarafsiz | kale | korsan` (+ `korsan_id`). Haritada iskele ucunda garnizon kulesi + sahibin sancağı
  (oyuncu altın, korsan kendi bayrak rengi + kurukafa, tarafsız beyaz, kale kırmızı), sahipli limanda hakimiyet halkası (yarıçap × 0,55),
  kule altında garnizon gücü noktaları; mini haritada sahibin renginde nokta; ün tablosunda korsanın tuttuğu liman sayısı (sancak).
- **Vergi:** her oyun gününde (`dunya_sim.gun_bitti`) oyuncunun limanı `vergi` kadar **liman kasasına** biriktirir (en çok 10 günlük);
  limana uğrayıp "Vergiyi Topla" ile alınır. AI korsanın limanı vergisinin **üçte birini** doğrudan korsana verir (garnizon masrafı düşülmüş),
  ün +0,2/gün.
- **Liman ekranı** (HUD "Liman" tuşu yalnız limanın yanında görünür; ayrıca Liman Kâtibi Sevda'dan "Liman defterini aç"):
  Vergiyi Topla · Garnizonu Güçlendir (`150 × güç` altın, en çok 5) · Gemiyi Onar (`(100 − gövde) × tamir_fiyat`; senin limanında bedava,
  korsan limanında 2 kat) · Tayfa Al (başka limanda yalnız limanın `alim` sınıfları, senin limanında hepsi) · Limanı Kuşat.
  Sağda tüm limanlar, sahipleri ve günlük vergileri (hakimiyet tablosu).
- **Kendiliğinden onarım:** kendi limanında 6 gövde/sn, başka limanda 2 gövde/sn (önceden her limanda 4).
- **Kuşatma (oyuncu):** garnizona karşı eş zamanlı Match-3 **bordalama** (G4: kuşatma gemiden yapılır; karadan başlatılırsa önce gemiye binilir).
  Düşman gücü = garnizon gücü (+1 kale), `Rpg.dusman_kur` ile kadro `1 + güç` kişi. Zaferde liman oyuncunun olur, ün +20, garnizon
  `taban − 1` (en az 1) kalır; kaçışta/yenilgide sahip değişmez.
- **AI kuşatması:** günde en çok bir kuşatma; aday = aktif, beklemesiz, saldırgan ya da Sv ≥ 4 korsan, limanın hakimiyet yarıçapında,
  henüz liman tutmuyor (**bir korsan en çok 1 liman**), gücü garnizonun en az %80'i. Olasılık: kolay %35, normal %50 / gün.
  Sonuç AI-AI savaşıyla aynı biçim: `Gg = 300 × güç^1,2 × (kale 1,3) × (oyuncunun limanı 1,2)`, `P = Gk^1,5 / (Gk^1,5 + Gg^1,5)`.
  Kazanırsa limanı alır (ün +12, gövde −20), garnizon `taban + Sv/4`; kaybederse gövde −35, 25 sn bekleme, tayfanın %30'u yaralı,
  garnizon %40 olasılıkla 1 azalır. El değiştiren liman 4 gün korunur. **Kolay modda oyuncunun yurdu (Başlangıç Limanı, `"ana": true`) kuşatılmaz.**
- **Denge:** korsan uzaktayken limanında günde %4 halk ayaklanması (liman tarafsız olur); batan korsanın limanı tarafsız kalır.
  100 günlük denemede (kolay): 14 AI kuşatması, 9 el değiştirme, en güçlü/medyan 5,0 (< 6), liman tutan korsan sayısı 2, oyuncu yurdunu kaybetmez.
- **Kayıt:** `kayit.json → limanlar` (sahip, korsan, kasa, garnizon, değişim günü).


## 12. 30 Kasım sabahı geri bildirimi (G8-G14)

### 12.1 G9 — takip ve kaçış (`betikler/korsanlar.gd`)
- Korsan oyuncuyu **görüş menzilinde** (520 px × kişilik kovalama: saldırgan 1,25 · temkinli 1,0 · tüccar 0,8) fark eder ve kovalar.
- Takip biter: oyuncu menzilin **1,5 katından** uzaklaşınca (`uzak`), takip **16 sn × kişilik** sürünce (`sure`), oyuncu **liman/kıyı güvenli
  bölgesine** (liman adasının 240 px çevresi) girince (`guvenli`). Korsan 30 sn yeniden kovalamaz, kendi rotasına döner; ekranda "Kaçtın!".
- Hız: oyuncu `175 × hız çarpanı` (rüzgâr, su, gövde, gemi sınıfı, **yelken yükseltmesi +%7/sv**); korsan kovalama `150 × sınıf hızı ×
  yelken × (0,9 + 0,1 × kişilik)` → sandal 169, slup ~155, kalyon 138 px/sn. İyi rüzgâr + yelkenle kaçılabilir.
- **Kaçış şansı** (karşılaşma konuşmasında ve savaşta "Kaç %"): `P = clamp(0,5 + 1,2 × (v_oyuncu − v_korsan) / max(v), 0,15, 0,9)`.
  Konuşmada tutmazsa bordalama başlar; savaşta tutmazsa savaş sürer ve 6 sn yeniden denenemez.

### 12.2 G10 — şans oyunu "Gemi, Kaptan, Tayfa" (`betikler/sans_oyunu.gd`)
- 5 zar, 3 atış; 6 → 5 → 4 sırayla ayrılır, kalan iki zar kargo; büyük kargo kazanır, ödeme 1:1. NPC ikinci atar ve oyuncunun puanını
  bilerek oynar (geçince durur, gerideyse atar). Masalar (`veri/ekonomi.json sans_oyunu`): çaylak 5-30 (eşitlik berabere), orta 10-60
  (Kumarbaz Zeki; eşit kargo masanın), usta 50-200 (Emekli Kaptan Demirhan; eşitte de durur). Kolay modda masa bir kademe yumuşar.
- 1000 el (oyuncu akıllı stratejiyle: 2 atış kaldıysa 8+, 1 kaldıysa 7+ kargoda dur), beraberlik hariç oyuncu kazanma: çaylak ≈ %50-53,
  orta ≈ %47-48, usta ≈ %46-48; kolay modda orta ≈ %50-52 (tavan %55). Zar `randomize` ile gerçekten rastgele.

### 12.3 G11 — EKONOMİ TABLOSU (`veri/ekonomi.json`, tek kaynak)
| Kalem | Değer | Ne kadar oynanış |
|---|---|---|
| Başlangıç kesesi | 150 altın | ilk eşya (35-140) hemen |
| Deniz savaşı Sv1-2 | brüt 130-180, %25 bakım → net ≈ 100-140 (+ AI korsan kesesinin %35'i) | ≈ 2-3 dk |
| Deniz savaşı Sv3+ / garnizon 3 | brüt 210-260, net ≈ 160-200 | ≈ 3-4 dk |
| Küçük görev / iyilik | 40-120 | 1-3 savaş koşulu |
| Büyük görev (rehin kaptan, garnizon, liman tescili) | 150-250 | 5-8 savaş |
| Rehin fidyesi | tayfa 30-55, kaptan 150 (+15 × güç), × liman 0,8-1,4 | — |
| Liman vergisi | 10-45 / gün (oyun günü 30 sn), kasa ≤ 10 gün | 1 liman ≈ savaş başına +10-20 |
| Tayfa kiralama / maaş | 60-160 / **0,8 maaş + 0,2 yiyecek kişi başı gün** (oyuncu ve AI aynı; G21b) | 6 kişilik tayfa ≈ 6/gün, 18 kişilik kalyon ≈ 18/gün |
| Onarım | liman 0-2 / gövde puanı, Rıza Usta 30, Tamirci Elif 25 | — |
| Eşya Sv1 / Sv2 / Sv3 / Sv4 | 35-140 / 150-260 / 360-620 / 820-900 | 1 / 2 / 3-5 / 7-8 savaş |
| Gemi Slup / Brigantin / Kalyon | 300 / 1100 / 2800 | ≈ 10 dk / 30-40 dk / 1,5-2 saat |
| Şans oyunu | 5-200 bahis, 1:1 | beklenen hafif eksi |
- **NPC zenginlik sınıfları:** köylü 1-20 (Falcı, Efe, Nuri) · esnaf 5-150 (dükkâncılar, meyhaneci, Zeki, Cemil, Bekir, Elif...) ·
  tüccar 10-300 · kaptan/memur 20-400 (Tuzsakal, Sevda, Demirhan, Saffet) · vali/komutan 50-600 (Demirtaş). Her NPC'nin `altin±N`
  etkisi kendi aralığında (deneme denetler). Savaş ganimeti `taban 80 + 40 × güç + 5 × kombo + 3 × özel` (canavar 120 + 50 × güç).
  AI korsan: gelir `20 + 5 × Sv + 4 × sınıf (tüccar ×1,6)`, maaş `1,0 × kişi + 3 × sınıf + 2 × Sv^1,5`, AI-AI ganimet `%40 + 20`.
- Dost NPC (dostluk ≥ 60) dükkânında **%10 indirim**.

### 12.4 G12 — tek görünüm kaynağı (`betikler/karakter_gorunum.gd`)
- Kaptan her sahnede palet `kaptan_oyuncu` + kuşanılan eşyaların kıyafet katmanları (kod çizimi). Mürettebat/AI korsan: kıyafetsizse
  Sprite Atölye chibi sayfası, kıyafet kuşanınca kod çizimi — her sahnede aynı kural. Kara, gemi içi, dükkân, savaş portresi ve kadro
  paneli `KG.ciz` kullanır; deneme her sahnenin görünüm imzasını karşılaştırır.

### 12.5 G13 — limana yanaşan korsanlar (`dunya_sim.gd` + `kasaba.gd`)
- AI korsan bazen (%25, 4 günde bir en çok; hasarlıysa ya da kesesi doluysa) en yakın kasaba limanına yanaşır, **45 sn demirler**:
  kaptan + en çok 2 tayfa iskeleden iner, iki binaya (meyhane / silahhane / tersane / pazar...) girer çıkar, gemiye döner; alışverişi
  **dönüşte** yapar (dükkân kurallarıyla). Bir kasabada aynı anda en çok **2 korsan** (telefon).
- Oyuncu yakına gelince "Konuş: <korsan>": kısa replikler, haberler, **düello daveti** (karada teke tek, G4); saldırgan korsan ünlü
  oyuncuya kendisi meydan okur (davet alma). Düello zaferi: ganimetin yarısı + korsan kesesinin %15'i (≤ 120), ün; gemi batmaz,
  yenilen kaptan limandan ayrılır. Yenilgi: kesenin %10'u (≤ 60) korsana.

### 12.6 G14 — NPC konuşmaları (`veri/npc_konusma.json` + `betikler/diyalog.gd birlestir`)
- 22 NPC (17 eski + 5 yeni: Rehin Tüccarı Saffet, Emekli Kaptan Demirhan, Kaçakçı Cemil, Liman Muhafızı Bekir, Tamirci Elif); her biri
  13-21 replik, dallanan seçenekler, ünle değişen selam, `{haber}`/`{en_guclu}`/`{limandaki_korsan}` söylentileri, dostluk ≥ 60 özel
  düğümü, 22 küçük görev; NPC'ler kendi aralarında konuşur (`_npc_sohbetleri`, 19 çift, kasabada balon). Yeni koşullar: `un`, `seviye`,
  `zafer`, `liman_say`, `gun`; yeni etki `moral±N`.

### 12.7 Aşama C — ticaret rotaları (`betikler/ticaret.gd`, `veri/ekonomi.json ticaret`)
- 5 mal (Rom 12, Baharat 18, İpek 26, Barut 15, Kereste 9 taban). Her liman sırasına göre bir malı **üretir** (×0,65) ve bir malı **ister**
  (×1,45); fiyat günlere göre ±%12 dalgalanır; satış = alış × 0,9. Kargo = gemi ambarı × 4 birim (slup 16, brigantin 24+).
- Liman ekranında "Ticaret" sekmesi: Al 1 / Al 5 / Sat 1 / Tümünü Sat, ambar doluluğu ve her mal için **en iyi satış limanı** (rota ipucu).
- Bir dolu sefer ≈ 150-250 altın kâr (≈ 1-2 deniz savaşı); kargo kayda yazılır (`kayit.json → kargo`).

## 13. 30 Kasım öğleden sonra geri bildirimi (G15-G21)

### 13.1 G15 — büyük açık dünya (`deniz.gd`, `betikler/harita/bolgeler.gd`, `veri/bolgeler.json`)
- Dünya **24000 × 18000** (eski 10000 × 7500'ün 5,8 katı). Eski alan (3 kasaba, 7 küçük liman) yerinde: **Tropik Sığlar** başlangıç bölgesi; dünya doğuya/güneye açılır.
- 5 bölge: Tropik Sığlar (güvenli, turkuaz), Açık Okyanus, Sisli Fırtına Denizi (keşif yarıçapı 620 px, koyu pus, rüzgâr), Korsan Denizi / Kızıl Sular (çok korsan, zengin hazine), Donanma Suları (devriye, kale adaları). Her bölgenin tehlike, zenginlik, gemi türü ağırlığı ve su tonu var; ton düşük çözünürlüklü tek dokuyla çizilir.
- Tohumlu üretim: 128 ada (63 ıssız, 25 köy, 21 gizli koy, 10 şehir, 9 kale), 436 kayalık, 280 hazine, 44 liman. Aynı tohum → aynı dünya (imza denemesi). Tohum ve keşif sisi (deflate+base64, ~300 bayt) kayda yazılır.
- **Parça (chunk) sistemi:** 2000 px parçalar (12 × 9 = 108); yalnız görüş + 1 parça + gidiş yönündeki parça yüklenir (en çok ~21 aktif), uzaklaşan boşalır. Çarpışma/liman sorguları parça diziniyle (tam taramadan 6 kat hızlı). Sis yalnız açılan hücreleri günceller. G1 siyah oranı her bölgede ≈ 0.
- Mini harita büyük dünyayı (bölge renkleri, keşif sisi, yerleşimler) gösterir; ekran kenarında **pusula**: en yakın 3 bilinen yerleşime ok + mesafe.
- Köy ve şehir adaları `kasaba_uretici` ile **karaya çıkılabilen kasabadır** (27 adet + eski 3); kasaba düğümü gemi 4200 px'e yaklaşınca kurulur, 7000 px'te silinir (karaya çıkılan asla silinmez).

### 13.2 G16 — ada halkı ve çeşitlilik (`kasaba.gd`, `betikler/harita/kasaba_uretici.gd`, `veri/ada_temalari.json`)
- Kasaba başına 7-18 kişi: adlı NPC'ler + tohumla üretilen halk (köylü, balıkçı, muhafız, çocuk, gezgin, satıcı çırağı). Başlangıç 18, Mercan 16, Fırtına 17; üretilen köy ~10, şehir ~18, kale ~14, gizli koy ~7.
- Günlük rutin (saat dünya gün sayacından): sabah iş yeri, öğle meydan/pazar, ikindi iş yeri, akşam meyhane, gece ev (görünmez; muhafızların yarısı nöbette).
- 5 tema: Tropik Balıkçı Köyü, Tüccar Şehri, Kale Kasabası, Korsan Koyu, Sisli Ada Köyü — binalar, renk tonu, zemin, halk rolleri, satıcı türleri, fiyat çarpanları temadan. Halk Sprite Atölye chibi sayfalarıyla (köylü kadın, balıkçı, muhafız, tüccar), yoksa kod çizimi.

### 13.3 G17 — kalabalık deniz (`dunya_sim.gd`, `korsanlar.gd`, `veri/gemi_turleri.json`)
- Aynı anda ~53-55 gemi: korsan 20-22, tüccar 12, donanma 7, balıkçı 9, kaçakçı 5. Bölgeye göre dağılır (Korsan Denizi'nde yoğun).
- Yakın (ekran + pay) 5-6 gemi tam simülasyon (düğüm, takip, çizim); uzak ~47 gemi soyut (rotada ilerler, düğümsüz). Yakın↔uzak geçişleri kesintisiz.
- Tüccar yağmalanabilir (Match-3 bordalama, kötü ün +15), donanma kötü ün ≥ 30 ise kovalar, balıkçı zararsız. AI-AI: donanma korsana, korsan tüccara saldırır.

### 13.4 G18 — her satıcı kendi malını satar (`betikler/satici.gd`, `veri/satici_stok.json`)
- 11 satıcı türü: silahçı, zırhçı, terzi, kuyumcu, tersane ustası, top dökümcüsü, yelkenci, eczacı/şifacı, meyhaneci (tayfa + söylenti), rehin tüccarı, tüccar. Konuşulan kişinin dükkânı yalnız onun stoğunu gösterir (başlıkta adı); genel "her şeyi satan" menü kalktı.
- Stok adetli, 3 günde bir yenilenir; fiyat = taban × tema × bölge × kategori (ör. çelik pala tropik köyde 146, sisli kalede 151); bazı eşyalar yalnız bazı temalarda. Stoklar kayda yazılır (`saticilar`).
- Karaya inen AI korsanlar da kasabanın satıcılarından, oyuncuyla aynı fiyat ve stokla alır (`oyun.ai_kasaba_alisverisi` → `Satici.ai_alisveris`).

### 13.5 G19 — gemi içinde hareket (`betikler/gemi_ici_hareket.gd`, `GemiIc`)
- Her kat için AStarGrid2D (20 birimlik hücre, açılışta bir kez kurulur); engeller direk, top, dümen, sandık, yatak, kafes, kazan. Dokun/tıkla → kaptan yürür (hedef işareti), Y-sıralı çizim.
- Merdivenden kat değiştirme; tayfaya dokununca konuşma balonu: replik (sınıf/moral), "Görev yerine git" (top, dümen, direk, revir, ambar, nöbet), "Yedeğe ayır / Savaşa al".
- Rutin (1 oyun saati 15 sn): uyku (hamak), yemek (kazan), görev, dolaşma, nöbet. Savaş alarmında kadro görev yerine koşar (6 kişi 3,0 sn'de).

### 13.6 G20 — karakter güçleri (`veri/yetenekler.json`, `betikler/savas/yetenekler.gd`, `yetenek_agaci.gd`)
Bkz. 14.6. Savaş ekranında her kartta ikon + enerji halkası + bekleme sayacı, kaptan gücü büyük düğme; HUD "Yetenek" tuşu ağaç panelini açar.

## 14. DENGE ANALİZİ (G21)
Kaynaklar: savaş `betikler/deneme_g20.gd` (`-- --denge`), ekonomi `betikler/deneme_g21.gd` (`-- --ekonomi`). Her ikisinin kısa sürümü `--deneme` içinde hedef aralıkla denetlenir.

Kaynak: `betikler/deneme_g20.gd` (çizimsiz eş zamanlı Match-3 motoruyla AI-AI savaşı, 0,1 sn adım, normal zorluk, iki taraf da
aynı AI; taraf yanlılığı için güç/seviye/mürettebat turlarında taraflar her savaşta yer değiştirir). Uzun tur: `godot --headless --path . -- --denge`
(≈8 dk), hızlı ayar: `-- --denge --kisa`. `--deneme` her çalıştırmada 100 savaşlık kısa turu hedef aralıkla denetler.

### 14.1 Yapılan ayarlar ve gerekçe
| Değer | Eski | Yeni | Neden |
|---|---|---|---|
| Taş başı kırmızı hasar (TEMEL_HASAR) | 4,0 | 3,6 | Eşit güçte ortalama savaş 54 sn idi (hedef 60-120) |
| Kademe çarpanı | +%25/kademe, sınırsız | +%15/kademe, en çok ×1,6 | Medyan kademe 7: uzun zincir tek başına savaşı 6-12 sn'de bitiriyordu |
| Büyük temizleme (çizgili/fıçı/pusula) | her taş tam | 5'ten sonraki taşlar %40 | Tek patlamada 100+ hasar |
| Sarı kritik | en çok ×2 | en çok ×1,75 | Patlama tepe hasarını düşürmek |
| Mavi kalkan (TEMEL_KALKAN) | 3 | 4 | Savunma stratejisi %34-38 kazanıyordu |
| Fırtına (yorgunluk) | yok | 100. sn'den sonra her 40 sn'de hasar +%100 | Yeşil/mavi aynalarında 300 sn'yi aşan kilitlenme |
| Güç farkı çarpanı | yok | hasar × (güç oranı)^0,25, 0,6-1,6 | Güçlü taraf zayıfı daha hızlı yensin, zayıf hâlâ şanslı |
| Seviye başı stat | yok | saldırı/savunma +1, hız +0,5 | 5'e karşı 1 seviye yalnız %57 kazanıyordu |
| Ön saf / yedek | gemi kadrosu kadar | en çok 6 ön saf; yedekler 0,2×0,85^k payla | Kalabalık kadroda sınırsız güç artışı olmasın |
| Gemi kapasitesi (kadro / ön saf) | 2/5/6/8 | sandal 4/3, slup 8/5, brigantin 16/6, kalyon 30/6 | Mürettebat alımını artır, büyüklük azalan getiriyle |

Savaş gücü (tek sayı, `Rpg.savas_gucu`): (kaptan canı + mürettebat can katkısı) × A × D × √H. Mürettebat can katkısı ilk 6 kişi ×0,6, fazlası azalan payla (`Rpg.kadro_can_katkisi`).

### 14.2 (a) Strateji dengesi — 500 AI-AI savaşı (5 strateji × 5 × 20)
| Strateji | Genel kazanma | vs Dengeli/özel | vs Kırmızı | vs Mavi | vs Mor | vs Yeşil |
|---|---|---|---|---|---|---|
| Dengeli/özel taş | %52 | — | %38 | %63 | %60 | %48 |
| Kırmızı (saldırı) | %46 | %63 | — | %30 | %45 | %45 |
| Mavi (savunma) | %48 | %38 | %70 | — | %35 | %50 |
| Mor (sabotaj) | %52 | %40 | %55 | %65 | — | %48 |
| Yeşil (iyileştirme) | %53 | %53 | %55 | %50 | %53 | — |

Süre: ortalama 86 sn, medyan 84, en kısa 8, en uzun 171; süre sınırına (300 sn) takılan yok.
Hiçbir strateji %46-53 dışında değil. Taş-kâğıt-makas: Mavi Kırmızıyı (%70), Dengeli Maviyi (%63), Kırmızı Dengeliyi (%63) yener; Mor Maviye karşı güçlü (%65).

### 14.4 (c) Güç ölçeklemesi
| Stat çarpanı | Güç oranı | Kazanma | Ort. süre |
|---|---|---|---|
| ×0.7 | 0.58 | %13 | 75 sn |
| ×0.8 | 0.71 | %33 | 84 sn |
| ×0.9 | 0.85 | %43 | 83 sn |
| ×1.0 | 1.00 | %57 | 92 sn |
| ×1.1 | 1.17 | %50 | 107 sn |
| ×1.2 | 1.35 | %55 | 95 sn |
| ×1.3 | 1.54 | %78 | 80 sn |
| ×1.5 | 1.98 | %78 | 88 sn |
| ×2.0 | 3.38 | %98 | 67 sn |

(40 savaş/nokta; ±%8 gürültü.) 0,8 güçteki taraf %25-33 şanslı, 1,3 kat güçlü %75-80, 2 kat güçlü neredeyse kesin ve daha kısa sürede kazanır.

Seviye farkı (yetenek ağacı puanları kendiliğinden dağıtılmış, 40 savaş/nokta):
| Seviye A | Seviye B | A kazanma |
|---|---|---|
| 1 | 1 | %53 |
| 3 | 1 | %68 |
| 5 | 1 | %85 |
| 5 | 3 | %70 |
| 8 | 5 | %60 |
| 10 | 1 | %95 |

### 14.5 (d) Mürettebat sayısı (karşı taraf 5 kişi, 30 savaş/nokta)
| Mürettebat | Ön saf + yedek | Güç | Güç oranı | Kazanma |
|---|---|---|---|---|
| 1 | 1 + 0 | 320 | 0.40 | %0 |
| 2 | 2 + 0 | 421 | 0.52 | %0 |
| 4 | 4 + 0 | 609 | 0.75 | %33 |
| 6 | 6 + 0 | 985 | 1.22 | %60 |
| 8 | 6 + 2 | 1053 | 1.30 | %57 |
| 12 | 6 + 6 | 1148 | 1.42 | %70 |
| 16 | 6 + 10 | 1196 | 1.48 | %70 |
| 24 | 6 + 18 | 1236 | 1.53 | %77 |
| 30 | 6 + 24 | 1246 | 1.54 | %83 |

Altıya kadar her kişi büyük fark yapar; sonrası azalan getiri (30 kişi 6 kişiden yalnız %27 güçlü). Yedekler ayrıca bayılanın yerine geçer
(ekranda "X yedekten öne çıktı!"). Kalabalığın bedeli maaş + yiyecektir (14.7): kişi başı günde 1,0 altın; 30 kişilik kalyon günde 30 altın (saatte ≈ 3600).

### 14.6 G20 yetenekleri (veri/yetenekler.json)
| Sınıf | Aktif (enerji 100 → bekleme) | Pasif |
|---|---|---|
| Topçu | Gülle Yağmuru: rakipte 6 taş patlar, taş başı 3×A (9 sn) | Kırmızı +%10 |
| Cerrah | Acil Müdahale: bütün baygınlar %40 canla kalkar / yoksa toplu iyileşme (11 sn) | Yeşil +%15 |
| Casus | Sabotaj: 3 kilit + 1 mürekkep (9 sn) | Mor +%10 |
| Kılıç Ustası | Siper: sonraki 1 vuruş bloklanır + 6×A karşı hamle (10 sn) | Hasar payı %35 |
| Dümenci | Manevra: 6 sn gelen hasar -%30 + kalkan (10 sn) | Mavi +%10 |
| Tayfa | Bağırış: kalkan +10, tayfaya +15 enerji (8 sn) | Sarı +%8 |
| Kaptan (büyük düğme) | Kaptan Emri / Korsan Öfkesi / Demir İrade / Şifalı El | — |

Her sınıfa 3 dal × 3 kademe ağaç; zafer deneyimi 30 + 10×güç, seviye eşikleri 60/160/300/480/700/960/1260/1600/2000, seviye başı 1 puan.
AI yetenekleri koşul oluşunca kullanır (6 sn sonra yine de): kısa denemede kullanımların %74'ü koşullu.

### 14.7 (b) Ekonomi — 20 saatlik oyuncu simülasyonu (`-- --ekonomi`)
Model gerçek veriyle çalışır (ekonomi.json ganimet/maaş, gemi_yukseltme fiyat/kapasite, esya fiyat/stat, `Dukkan` kuralları, `Rpg.savas_gucu`).
Varsayımlar: oynanışın ~%60'ı savaş (4 dk'da bir), rakip güç oranı 0,75-1,25, kazanma p = r^2,7/(r^2,7+1) (14.4 eğrisi); 20 dk'da bir ticaret seferi
(kargo × 10 altın), 10 dk'da bir hazine; 15 dk'da bir liman alışverişi (sınıf > ön safı doldur > yedek > en ucuz güç artışı; ön saf doluyken
sonraki sınıfın %60'ı biriktirilir); yenilgide onarım + %35 bir tayfa kaybı; 1 oyun günü 30 sn.

**Sorun:** eski maaş 2 altın/kişi/gün (saatte 120 gün!) büyük kadroyla gelirin **%66'sını** yiyordu; kapasite artınca (G21d) oyuncu iflas ederdi.
**Ayar:** maaş 0,8 + yiyecek 0,2 = **1,0 altın/kişi/gün** (küsurat birikir, oyuncu ve AI aynı).

| Maaş + yiyecek | 1. saat | 5. saat | 10. saat | 20. saat | 20. saatte eldeki altın / toplam gelir | Gider payı |
|---|---|---|---|---|---|---|
| 2,0 + 0 (eski) | slup | slup | brigantin | kalyon | 1290 / 79473 | %66 |
| 0,5 + 0,2 | slup | brigantin | kalyon | kalyon | 22370 / 96890 (**enflasyon**) | %26 |
| **0,8 + 0,2 (seçilen)** | slup | brigantin | kalyon | kalyon | 2245 / 83115 | %42 |
| 1,2 + 0,2 | slup | brigantin | brigantin | kalyon | 509 / 72539 | %57 |

Seçilen değerle ilerleme eğrisi (tohum 7):
| Saat | Toplam gelir | Gelir kalemleri (savaş / yağma / ticaret / hazine) | Gemi, tayfa | Güç (başlangıca göre) | Zafer |
|---|---|---|---|---|---|
| 1 | 1800 | 768 / 282 / 461 / 288 | slup, 6 | ×1,8 | 7/15 |
| 2 | 4303 | 1953 / 814 / 943 / 593 | brigantin, 10 | ×2,4 | 16/30 |
| 5 | 12515 | 5157 / 2695 / 2908 / 1753 | brigantin, 11 | ×3,2 | 37/75 |
| 10 | 32779 | 12191 / 7193 / 9488 / 3906 | kalyon, 18 | ×6,7 | 72/150 |
| 20 | 83115 | 29091 / 17646 / 28028 / 8348 | kalyon, 18 | ×13,4 | 139/300 |

Kalyona ulaşma saati 6 tohumda: 5-20 (çoğu 10). Gelirin ~%35'i savaş, ~%33'ü ticaret, ~%21'i yağma, ~%10'u hazine — tek gelir kaynağı baskın değil.
**Enflasyon yok:** 20. saatte eldeki altın toplam gelirin %3'ü; para sürekli gemi, tayfa, eşya (kaptan + ön saf), maaş ve onarıma akıyor.
**Risk / sonraki iş:** 20. saatte oyuncu gücü ×13; dünyadaki en güçlü AI korsan Sv5 civarı. Geç oyunda dengi rakip için Korsan Denizi tehlike çarpanı,
kale garnizonları ve donanma amiral gemileri büyütülmeli; geç oyun para yutucuları (liman bina yükseltmeleri, kalyon süsleri) Aşama C'de eklenecek.

## 15. PERFORMANS (G22) — `betikler/performans.gd`, `betikler/isitici.gd`
**Ölçüm:** `godot --headless --path . -- --performans` (CPU; headless'ın kare başına 6,9 ms uykusu ölçümde kapatılır, kare süresi = gerçek iş) ve aynı komut xvfb + `--rendering-driver opengl3` altında (çizim çağrısı sayısı; yazılım GL olduğu için ms değerleri yalnız göreli). `--sahne=savas` yalnız Match-3 ölçer. Sahneler: hızlı deniz seyri (bölgeler arası, parça yükleme + tembel kasaba), kalabalık deniz, dünya günü bitişi, tembel kasabaya yaklaşma, karaya çıkış, kasabada yürüyüş, gemi içi, liman ekranı, Match-3 savaşı ve geçişler. "%1 düşük" = en kötü %1 karenin ortalaması; spike = 16,6 ms'yi aşan kare. Teşhis için `Perf.bas()/bit()` bölüm ölçümü (bütçeyi aşan karede en pahalı 4 bölüm yazılır).

**Bulunan takılma nedenleri**
1. **Sprite Atölye sayfaları ilk çizimde ana iş parçacığında yükleniyordu** (1024×768 kayıpsız PNG çözme 8-16 ms/sayfa): karaya çıkışta 40 ms, gemi içinde 55 ms, savaş açılışında 70+ ms.
2. **Prosedürel ses/müzik ilk kullanımda üretiliyordu:** savaş müziği 37 ms, deniz müziği 90 ms, her efekt 1-6 ms (ilk kombo, ilk zafer...).
3. **Yazı tipi glifleri** her (boyut, kontur) çifti ilk kullanıldığında çiziliyordu: 46 çift ≈ 80 ms; liman ekranı ve savaş ilk açılışında 20-30 ms.
4. **Uzak (soyut) gemilerin hepsi aynı karede** (her 0,5 sn) ilerletiliyordu; dünya günü (55 gemi ekonomisi + AI-AI karşılaşmaları) tek karede.
5. **Boşa çizim:** opak tam ekranlar (savaş, gemi içi, liman, dükkân, korsan tablosu) açıkken arkadaki deniz/kasaba/gemiler çizilmeye devam ediyordu (~600 çizim çağrısı); Match-3 tahtasında her taş + ikonu 3-6 ayrı çağrı (kod çizimi çokgenler toplanamaz): tahta başına ~227 çağrı.

**Düzeltmeler (görüntü ve oynanış aynı)**
- `Karakter.sayfalari_on_yukle()`: tüm sayfalar açılışta `ResourceLoader.load_threaded_request` ile arka planda; `sayfa()` bitmişi alır.
- `ses_yoneticisi.gd`: 14 efekt + 2 müzik açılışta `WorkerThreadPool` görevinde bir kez üretilir; müzik hazır değilse ana iş parçacığı beklemez, hazır olunca başlar.
- `isitici.gd`: oyunda ölçülen 47 (boyut, kontur) çifti + çizgi roman fontunun 7 çifti, kare başına 1,5 ms bütçeyle ekran dışına bir kez çizilir (~1 sn), sonra düğüm silinir.
- `dunya_sim._gun_parcali_isle()`: gün sonu kare başına 1,5 ms bütçeyle sıraya bölünür; sonuç `gun_isle()` ile birebir aynı (denemede 6 gün JSON karşılaştırması). `korsanlar.gd`: kare başına en çok 8 uzak gemi adımı, gemi başına biriken süreyle (hiçbiri geri kalmaz).
- `tam_ekran_opak` işaretli ekran açıkken `oyun._ortu_guncelle()` dünya düğümlerini gizler (yalnız çizim; mantık sürer), kapanınca aynen açar.
- `Cizim` taş atlası: 5 taş + ikonu 48 px'te bir kez SubViewport'ta çizilir, tahtada tek dokudan birebir piksel çizilir (atlas açık/kapalı karşılaştırma: en büyük piksel farkı 0,004 = yuvarlama, belirgin farklı piksel %0). Düşen/solan taş animasyonu ve diğer boyutlar eski yoldan.
- Karo atlası (`V.karo_atlasi_kur`): 96 ada/kayalık karosu açılışta tek dokuya (kenar pikselleri 2 px uzatılmış, saydam piksel rengi komşudan — içe aktarmadaki fix_alpha_border ile aynı) birebir çizilir; `V.karo()` aynı atlasa işaret eden AtlasTexture verir. Açık/kapalı karşılaştırma: en büyük fark 0,027 (yuvarlama), belirgin farklı piksel %0.
- Android: 120/180/240 Hz ekranda 60 FPS sınırı (60'ın katı → V-Sync ile pürüzsüz; ısınma azalır), 90/144 Hz'de sınır yok. Kalite ayarı düşürülmedi.

**Önce / sonra — CPU (headless, masaüstü, ms)**

| Sahne | Önce ort | Önce en kötü | Sonra ort | Sonra en kötü |
|---|---|---|---|---|
| Deniz seyri | 0,68 | 14,0 | 0,69 | 7,1 |
| Kalabalık deniz | 0,46 | 6,9 | 0,58 | 6,5 |
| Karaya çıkış (geçiş) | 5,1 | **39,4** | 1,3 | 2,4 |
| Kasaba | 1,12 | 8,5 | 1,17 | 8,9 |
| Gemi içi aç (geçiş) | 7,3 | **57,2** | 1,9 | 4,8 |
| Gemi içi | 1,68 | 6,7 | 1,60 | 8,9 |
| Liman ekranı (geçiş) | 4,6 | **23,1** | 2,6 | 6,4 |
| Savaş başlat (geçiş) | 13,9 | **114,7** | 2,1 | 8,4 |
| Match-3 savaşı | 2,74 | 14,6 | 2,59 | 6,5* |
| Savaş bitir (geçiş) | 6,8 | **56,7** | 1,8 | 6,5 |

\* bir çalıştırmada tek bir 25 ms kare görüldü; diğer 3 çalıştırmada en kötü 6,6-10,8 ms ve hep farklı bir fonksiyonda — 2 çekirdekli test makinesinin zamanlama gürültüsü.

**Önce / sonra — çizim çağrısı / kare (xvfb + opengl3)**

| Sahne | Önce | Sonra |
|---|---|---|
| Match-3 savaşı | 1502 | **456** |
| Liman ekranı | 1578 | **390** |
| Gemi içi | 1072 | **420** |
| Kasaba | 685 | **426** |
| Deniz seyri | 313 | **184** |
| Karaya çıkış | 657 | **393** |

Bellek: GL'de ~58 MB (dokular GPU'da); headless'ta 230 MB görünmesi sahte renderer'ın doku kopyası tutmasından.
**Sıradaki (performans bütçesi):** kasaba binaları/ağaçları ve NPC etiketlerini toplu çizme (kasaba ~430 çağrı), savaş kadro panelindeki yazıları toplu çizme; gerçek telefonda (orta seviye Android) ölçüm.
