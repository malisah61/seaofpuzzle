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
  | Mor (Hile/Sabotaj) | sabotaj yükü `+ n`; her 3 yükte rakip tahtada 1 taş kilitlenir; tek kademede `n ≥ 6` → rakibe 4 sn mürekkep sisi |
- **Özel taşlar:** 4'lü sıra → **Çizgili Taş** (yatay 4 → satırı, dikey 4 → sütunu temizler);
  L/T → **Barut Fıçısı** (3x3); 5'li → **Lanetli Pusula** (renksiz; takas edildiği taşın rengindeki tüm taşları patlatır;
  pusula + pusula = tüm tahta; zincirde kendiliğinden patlarsa tahtadaki en çok renk).
- **Kilitli taş (zincir):** takas edilemez; içinde bulunduğu eşleşme ya da patlama zinciri kırar (taş yerinde kalır).
- **Mürekkep sisi:** tahtanın ortası 4 sn karanlık; oyuncu görmekte zorlanır, AI sisli hücreleri hesaba katamaz.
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
- `taban_apm`: kolay 13, normal 22, zor 32. Kolay mod varsayılan. Oyuncunun APM'i elinin hızıdır.
- Düello modunda kadro yoktur: `A = 1 + ekipman_saldiri`, `D = 1 + ekipman_savunma` (kaptanın kılıç/zırh bonusu).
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
Enerji barı sarı taşlarla ve zamanla (`hiz / 10` saniyede) dolar; 100'de yetenek kendiliğinden çalışır:
| Sınıf | Pasif | Ek etki |
|---|---|---|
| Topçu/Bombacı | Top salvosu: `14 × A` hasar | Kırmızı+Sarı aynı kademede → `+%25` alan hasarı |
| Dümenci/Gözcü | Dümen kırma: kalkan `+18 × D` | Mavi ile %15 kaçınma; rakip özel taş kurmak üzereyken "Gözcü: dikkat!" uyarısı |
| Gemi Cerrahı | Pansuman: kaptan `+16 × C`, bir baygını kaldırır | Yeşil `+%50`; baygın ölüm sayacı durur |
| Casus/Sızma | Sabotaj: rakip tahtada 3 taş kilitler | Mor yükü `+1`; rehin şansı `+%25` |
| Ağır Kılıç Ustası | Kılıç hamlesi: `10 × A` hasar | Kaptana gelen hasarın %35'ini üstüne alır |
| Tayfa | Bağırış: kendi kaptanına `+6` kalkan | — |

### 4.5 Düşman AI (CrewAI)
- Her düşünme anında **tüm 112 komşu takası** dener (tahtayı gerçekten tarar), sisli hücreleri hesaba katmaz.
- Puan: `taş sayısı + 10 × [5'li] + 7 × [L/T] + 5 × [4'lü] + 4 × (yakalanan özel taş) + renk isteği`.
  Renk isteği duruma göre: canı < %50 → yeşil +3; kalkansızsa mavi +2; oyuncu kalkansızsa kırmızı +2; casus varsa mor +1.
- Kolay modda AI ara sıra (%25) ikinci en iyi hamleyi seçer ve düşünme süresine ±%30 oynama eklenir.
- Hamle arası bekleme `60 / APM` saniye; mavi yavaşlatması ve mürekkep sisi bu süreyi uzatır.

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
| B | Bordalama ve düello modlarının ayrışması (ekipman, kadro seçimi ekranı), sınıf yeteneklerinin derinleşmesi, AI iyileştirme | sırada |
| C | İzometrik deniz/strateji haritası: adalar, limanlar, rotalar, kaleler; liman ele geçirme, vergi, tamir, mürettebat alımı | |
| D | Rehin ambarı ve 4 kullanımın arayüzü, moral/sadakat ve isyan | |
| E | Composite karakter + renk tonu, Sprite Atölye görselleri, Y-sıralı iki katmanlı güverte sahneleri, uyarlanabilir müzik | |
| F | Online (Nakama) ve Google Play | |
