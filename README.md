# Sea of Puzzle

Korsan temalı deniz fethi ve taktik RPG: Commandos 2 tarzı uzman mürettebat + Puzzle Pirates denizciliği + Candy Crush tarzı **eş zamanlı Match-3 savaş**. Godot 4.3 + GDScript ile yapılıyor; online kısım ileride Nakama sunucusuyla gelecek.

**Tasarım:** [`TASARIM.md`](TASARIM.md) (yeni yön, 29 Kasım 2026) · eski belge: https://claude.ai/artifact/KiGH3z44ZyqLpqGHgjucn1

## Telefona kurmak
Her `main` güncellemesinde GitHub Actions APK'yı derler. **Releases → "Sea of Puzzle (son sürüm)"** sayfasındaki `SeaOfPuzzle.apk` dosyasına dokunup kur.

## Nasıl oynanır (1. aşama prototipi)
- **Denize dokun:** gemi oraya yelken açar. Sis kalktıkça yeni adalar görünür; parlayan sandıklar altın verir; kayalıklar gövdeye zarar verir; limanlarda gemi onarılır.
- **Yelken (tetris):** sıra tamamla → rüzgar → gemi hızlanır.
- **Tamir:** tepsiden yama seç (tekrar dokun: döndür), uyan deliğe dokun → gövde onarılır.
- **Pompa:** taşa dokun, sağındakiyle yer değiştirsin; 3+ aynı taş → sintinedeki su boşalır.
- **Top:** parmağını sürükle, Barut > Gülle > Fitil sırasıyla zincir kur → gülle doldurulur (Demir / Zincir / Ateşli).
- Boş istasyonları yapay zekâ tayfa yavaşça çalıştırır; sen oynarsan çok daha etkili olur.

## Kolay oynanış: joystick, kasabalar ve konuşmalar
- **Joystick (sol alt):** denizde gemiyi, karada korsanını yürütür.
- **Kasabalar:** Başlangıç Limanı, Mercan Kasabası ve Fırtına Kalesi. İskeleye yanaş → **Karaya Çık**. Evler, meyhane, tersane, pazar, kale; dolaşan köylüler.
- **Konuş:** NPC'ye yaklaş → **Konuş**. Seçimlerin dostluğu değiştirir (küs → can dostu); dostlar indirim yapar, küsler terslenir. Önemli replikler Türkçe seslendirildi.
- **İki mini oyun:** Meyhaneci Hatice ile **Taş Eşleştirme** (Candy Crush tarzı), Rıza Usta için **Kereste İstifi** (tetris) → gemin bedava onarılır.
- **Görev:** Kaptan Tuzsakal'ın "Kara Martı'yı batır" görevi.
- **Korsan yaklaşınca** konuşma açılır: Bordala (mürettebatla), Kaptan düellosu ya da kaç!
- Oyun kendini kaydeder.

## Savaş: eş zamanlı Match-3 (tek savaş mekaniği)
- Solda senin, sağda düşman kaptanın 8x8 tahtası. **Sıra yok:** ikiniz aynı anda oynarsınız. Taşı kaydır ya da iki taşa sırayla dokun.
- **Kırmızı** hasar + zırh kırma · **Mavi** kalkan, 4+ mavi rakibi yavaşlatır · **Yeşil** can, bayılanı kaldırır, zehri siler · **Sarı** mürettebat enerjisi + kritik · **Mor** rakip tahtada taş kilitler, 6+ mor mürekkep sisi.
- **Özel taşlar:** 4'lü → Çizgili Taş (satır/sütun), L/T → Barut Fıçısı (3x3), 5'li → Lanetli Pusula (takas ettiğin rengin tamamı).
- **Mürettebat** (Topçu, Dümenci, Cerrah, Casus, Kılıç Ustası): güçleri hasarı ve kalkanı çarpar, enerjileri dolunca kendiliğinden yetenek kullanır. Büyük kombolar ön safa da vurur; bayılan 22 sn içinde yeşille kaldırılmazsa ölür (cerrah varken ölmez).
- **Bordala** (kadroyla) ya da **Kaptan düellosu** (yalnız kaptanlar). Canavarlar kadrosuzdur ama ısırıkları zehirler.
- **Rehin:** zaferde bayılan ya da teslim olan düşmanlar (kaptan bile) ambara alınır. Sonraki savaşta **Rehini Göster**: düşman morali ve hızı düşer. Morali kırılan tayfa teslim olur.
- Kolay mod: düşman dakikada ~14 hamle yapar. Top istasyonunda doldurduğun gülleler savaşa enerji olarak gelir.
- Eski 16x16 savaş tahtası, Kılıç Düellosu ve Bordalama Baskını savaştan çıkarıldı (baskın tahtası meyhanede dostane oyun olarak duruyor).

## Büyük açık dünya ve yaşayan deniz (G15–G21, 1 Aralık 2026)
- **24000 × 18000 piksellik dünya** (eskinin 5,8 katı): 5 deniz bölgesi (Tropik Sığlar, Açık Okyanus, Sisli Fırtına Denizi, Korsan Denizi, Donanma Suları), 128 ada (köy, şehir, kale, gizli koy, ıssız), 44 liman. Tohumla üretilir, keşfedilmemiş yerler sisli, mini harita + ekran kenarında pusula. Dünya 2000 px parçalar hâlinde yüklenir (telefon dostu).
- **30 karaya çıkılabilir kasaba**, her birinde 7-18 kişi (satıcılar, köylüler, balıkçılar, muhafızlar, çocuklar) günlük rutinle dolaşır; 5 ada teması.
- **Her satıcı kendi malını satar:** silahçı, zırhçı, terzi, kuyumcu, tersane, top dökümcüsü, yelkenci, şifacı, meyhaneci, rehin tüccarı, tüccar — kendi stoğu, 3 günde yenilenir, adaya göre fiyat.
- **~55 gemi:** korsan, tüccar, donanma, balıkçı, kaçakçı; yakındakiler tam, uzaktakiler soyut simüle edilir.
- **Gemi içinde yürü:** dokun → kaptan yürür, merdivenle kat değiştir, tayfayla konuş ve görev yerine gönder; tayfa yemek/uyku/nöbet rutininde, alarmda görev yerine koşar.
- **Yetenekler:** Gülle Yağmuru, Acil Müdahale, Sabotaj, Siper, Manevra, Bağırış + kaptan gücü (büyük düğme), yetenek ağacı (HUD "Yetenek").
- **Denge:** 5 strateji %46-53, savaş ~86 sn, mürettebat azalan getiriyle (en çok 6 ön saf), kapasite sandal 4 / slup 8 / brigantin 16 / kalyon 30; 20 saatlik ekonomi simülasyonu (TASARIM.md 14).

| Büyük harita + pusula | Kalabalık kasaba | Gemi içinde yürüyüş | Yetenek düğmeleri |
|---|---|---|---|
| ![](onizleme/50_buyuk_harita_pusula.png) | ![](onizleme/55_kalabalik_kasaba_sabah.png) | ![](onizleme/60_gemi_ici_yuruyen_kaptan.png) | ![](onizleme/65_yetenek_dugmeleri.png) |

## Akıcılık (G22, 1 Aralık 2026)
Telefonda takılmalar ölçülüp giderildi (görüntü ve oynanış aynı): karakter sayfaları ve sesler arka planda hazırlanır, yazı tipleri açılışta ısıtılır, dünya günü ve uzak gemiler karelere bölünür, opak ekranlar açıkken arkadaki dünya çizilmez, savaş taşları ve ada karoları tek dokudan çizilir. Savaş açılışındaki 115 ms'lik donma 8 ms'ye, savaştaki çizim çağrısı 1502'den 456'ya, denizde 313'ten 184'e indi. Ölçüm: `godot --headless --path . -- --performans` (ayrıntı TASARIM.md 15).

## Görseller
Tüm görseller, font ve sesler Kenney'nin ücretsiz CC0 paketlerinden (bkz. `varliklar/LISANS.md`). Teşekkürler, [Kenney.nl](https://www.kenney.nl)!

## Ekran görüntüleri
| Deniz | Yelken | Tamir | Pompa |
|---|---|---|---|
| ![](onizleme/1_deniz.png) | ![](onizleme/2_yelken.png) | ![](onizleme/3_tamir.png) | ![](onizleme/4_pompa.png) |

| Top | Korsan | Savaş planı | Savaş: atış |
|---|---|---|---|
| ![](onizleme/5_top.png) | ![](onizleme/6_korsan.png) | ![](onizleme/7_savas.png) | ![](onizleme/8_savas_atis.png) |

| Rampa düellosu | Savaş özeti | Canavar | Harpun avı |
|---|---|---|---|
| ![](onizleme/9_duello.png) | ![](onizleme/10_savas_ozet.png) | ![](onizleme/11_canavar.png) | ![](onizleme/12_canavar_savas.png) |

| Kanca seçimi | Bordalama Baskını | Görev raporu |
|---|---|---|
| ![](onizleme/13_kanca_secim.png) | ![](onizleme/14_baskin.png) | ![](onizleme/15_gorev_raporu.png) |

| Kasaba | Konuşma | Taş Eşleştirme | Kereste İstifi | Korsan karşılaşması |
|---|---|---|---|---|
| ![](onizleme/16_kasaba.png) | ![](onizleme/17_diyalog.png) | ![](onizleme/18_tas_esleme.png) | ![](onizleme/19_kereste_istifi.png) | ![](onizleme/20_karsilasma.png) |

## Sprite Atölye ile özel görseller
`varliklar/siparis.json` hazır (canavarlar, korsan, 7 NPC, 6 bina). GitHub'da **malisah61/sprite-atolye → Actions → Sipariş → Run workflow**, hedef: `malisah61/seaofpuzzle`, dosya: `varliklar/siparis.json`. Gelen PR birleşince oyun korsan, NPC ve bina görsellerini otomatik kullanır.

## Yol haritası
1. **Prototip** — tek oyunculu deniz + Yelken/Tamir/Pompa ✅ (ilk sürüm)
2. Savaş ve canavarlar — savaş tahtası ✅, Top puzzle'ı ✅, NPC korsanlar ✅, harpun ve canavarlar ✅, rampa düellosu ✅, bordalama baskını ✅, kaçış ✅
3. Online deniz — Nakama, ekip, aynı gemide birden çok oyuncu
4. Ekonomi — pazarlar, dükkânlar, üretim puzzle'ları
5. Bayraklar, ada kuşatması, Google Play
