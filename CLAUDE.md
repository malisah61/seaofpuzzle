# Sea of Puzzle — geliştirme kuralları

- Kullanıcıyla (Mehmet Ali) **her zaman Türkçe** konuş. Kod içi adlar ve yorumlar da Türkçe.
- Motor: **Godot 4.3, GDScript**, renderer GL Compatibility, yatay ekran 1280x720 (stretch: canvas_items / expand).
- **YENİ YÖN (29 Kasım 2026):** Commandos 2 + Puzzle Pirates + Candy Crush → korsan temalı deniz fethi ve taktik RPG. Kaynak doğruluk: **`TASARIM.md`** (sütunlar, formüller, şemalar, yol haritası A–F). Eski belge: https://claude.ai/artifact/KiGH3z44ZyqLpqGHgjucn1
- **G4 kuralı: KARADA savaş teke tek kaptan düellosu (mürettebatsız), GEMİDEYKEN mürettebatlı bordalama** — `oyun.savas_modu_yer()`; savaş başlatan her yer bundan geçer.
- **KESİN KURAL: oyundaki TÜM savaşlar yalnızca eş zamanlı Match-3 dövüşüyle yapılır** (`betikler/savas/savas_yoneticisi.gd`). Eski savaş mekanikleri (`savas.gd` 16x16 tahta, `puzzle/duello.gd`, `puzzle/baskin.gd`) savaş akışına geri bağlanmaz; baskin.gd yalnızca meyhanedeki dostane taş oyunudur. Yeni savaş türü = aynı motor, farklı `mod`.
- Görseller ve isimler tamamen özgün olmalı; Puzzle Pirates / Seafight'ın sanatı, isimleri ve markaları kopyalanmaz, sadece mekaniklerinden ilham alınır.
- Var olan özellikleri silme; geliştir. Telefon performansı öncelikli (takılma, donma olmamalı).
- Sahneler kodla kurulur (`oyun.tscn` sadece kök düğüm). Yeni puzzle'lar `betikler/puzzle/puzzle_taban.gd`'den türetilir ve `katki(tur, miktar)` sinyaliyle gemiye bağlanır.

## Görsel yön ve ücretsiz varlıklar
- Hedef his: Puzzle Pirates gibi renkli, canlı, çizgi film tarzı; puzzle'lar parlak taşlı ve **animasyonlu** (kayan/düşen taşlar, parıltı parçacıkları, "ÇAT! BAM! BUUM!" tarzı çizgi roman patlamaları, ses efektleri). Kullanıcı bunu özellikle istedi.
- **Sprite Atölye (29 Kasım kararı):** yeni görseller kullanıcının kendi üreticisi Sprite Atölye'den (malisah61/sprite-atolye) sipariş edilir: liste `varliklar/siparis.json`, çıktılar `varliklar/uretilen/`. `V.uretilen(yol)` üretilmiş görseli verir (yoksa null), `V.doku(yol)` aynı yolda üretilmiş görsel varsa onu tercih eder. Görsel yoksa oyun eski çizime/Kenney'e düşer. Atölyenin `modal/` klasörüne dokunulmaz.
- Temel varlıklar `varliklar/` klasöründe, **Kenney CC0** (lisans: `varliklar/LISANS.md`). Yükleme `betikler/varlik.gd` ile (`V.doku("gemiler/gemi_05.png")`, `V.karo(70)`, `V.font()`), sesler `betikler/ses.gd` (`ses_cal("eslesme")`).
- Yeni varlık gerekirse önce Kenney aynasına bak: `git clone --depth 1 https://github.com/ETdoFresh/kenney.nl` (opengameart/kenney.nl bu ortamdan erişilemez, github.com erişilebilir). Orada Pirate Pack, Pirate Kit (3D), Puzzle Pack 1-2, Particle/Smoke, UI Pack, Fonts, Impact/Interface/RPG sesleri, Music Jingles, Toon Characters, Modular Characters ve daha fazlası var. Sadece gereken dosyaları kopyala, depoyu şişirme; LISANS.md'yi güncelle.
- Sadece CC0 (veya açıkça serbest) varlık kullan; Puzzle Pirates/Seafight görselleri asla kullanılmaz.
- Gemi sprite'ları: `gemi_NN.png`, renk r (0 beyaz,1 siyah,2 kırmızı,3 yeşil,4 mavi,5 sarı) → sağlam r+1, hasarlı r+7, ağır hasarlı r+13, batık r+19. Pruva aşağı bakar (-90° döndür).
- Adalar Kenney 9 dilim karolarıyla kurulur (`deniz.gd` CIMLI/KUMLU/SIG). Kenney Future fontunda Türkçe harf yok ve "K" harfi "H" gibi okunur: sadece K içermeyen patlama sözlerinde kullan, başlık/isimlerde varsayılan fontu kullan.
- Gelecek hedefi: Puzzle Pirates'taki gibi izometrik **güverte görünümü** (tayfa karakterleri istasyonlarda çalışırken) — Kenney Pirate Kit 3D modelleri izometrik kamerayla render edilebilir ya da Toon/Modular Characters kullanılabilir.

## Yapı
- `betikler/varlik.gd` varlık yükleyici, `ses.gd` ses yöneticisi, `oyun.gd` ana oyun, `deniz.gd` harita, `gemi.gd` gemi sistemleri, `arayuz.gd` HUD, `sis.gd`, `hazineler.gd`, `su.gdshader`
- `betikler/puzzle/` — `yelken.gd` (tetris), `tamir.gd` (yama yerleştirme), `pompa.gd` (yatay takaslı eşleştirme), `top.gd` (barut-gülle-fitil zinciri)
- **Match-3 savaş modülleri:** `betikler/durum/rpg.gd` (State/RPG: kadro, güç çarpanları, hasar/kalkan/iyileşme, baygın→ölüm, rehin, moral), `betikler/savas/match3_motoru.gd` (Match3Engine, çizimsiz), `betikler/savas/savas_yoneticisi.gd` (BattleController: iki tahta, mürettebat paneli, bitiş/rehin kartı), `betikler/savas/murettebat_ai.gd` (CrewAI: 112 takası tarar, APM), `betikler/ses_yoneticisi.gd` (AudioManager: dosya yoksa prosedürel ses, deniz↔savaş müziği), `betikler/harita/cizim.gd` (Map/Renderer: taş çizimi, izometrik yardımcılar), `betikler/savas/match3_deneme.gd` (birim denemeleri). Veri: `veri/gemiler.json`, `murettebat.json`, `limanlar.json`, `rehin.json`. Oyuncu kadrosu/rehineler/moral `oyun.durum`'da, kayda yazılır.
- **Yeni modüller (G1-G7):** `dukkan.gd` (Shop mantığı, AI korsanlar da aynı kuralla alır) + `dukkan_ekrani.gd` (satın alma ekranı), `gemi_gorunum.gd` (katmanlı gemi: sınıf/top/yelken/bayrak/fener/zırh katmanları + `GemiIc` gemi içi kesit sahnesi), `dunya_sim.gd` (yaşayan korsan dünyası, `KorsanTablosu` ün tablosu). Veri: `veri/esya.json`, `gemi_yukseltme.json`, `korsanlar.json`. Oyuncu gemisi `oyun.durum.gemi`, sandık `durum.sandik`, ün `durum.un`; dünya `kayit.dunya`.
- **Aşama C (30 Kasım):** `liman.gd` (Limanlar: sahiplik oyuncu/tarafsiz/kale/korsan, vergi kasası, garnizon, AI kuşatmaları `dunya_sim.gun_bitti` ile, harita sancakları + `LimanEkrani`). Kuşatma = garnizona karşı Match-3 bordalama (karadan istense de önce gemiye binilir). Kolay modda Başlangıç Limanı (`"ana": true`) AI'ye düşmez. Kayıt `kayit.json → limanlar`.
- **30 Kasım (G8-G14):** `karakter_gorunum.gd` (TEK GÖRÜNÜM KAYNAĞI: kaptan/mürettebat/AI korsan her sahnede `KG.ciz` ile; sahneye özel kıyafet yok), `sans_oyunu.gd` (Gemi-Kaptan-Tayfa zarı, masa seviyeleri), `deneme_g8.gd` (G8-G14 denemeleri + önizleme 37-44), `ticaret.gd` (Aşama C ticaret rotaları: limanda mal al/sat, `durum.kargo`; liman ekranı "Ticaret" sekmesi). Veri: `veri/ekonomi.json` (tüm altın değerlerinin tek kaynağı; NPC zenginlik sınıfları), `veri/npc_konusma.json` (diyaloglar.json'un üstüne eklenir: dugumler, secenek_ekle, giris_ekle, ortam_ekle, yeni NPC'ler + `kiyafet` paleti, `_npc_sohbetleri`). Mor sabotaj tahtayı KARARTMAZ: mürekkepli taş (`motor.murekkep`). Korsan takibi menzil/süre/güvenli bölgeyle biter, kaçış hız farkına bağlı şans. AI korsanlar kasaba limanına demirler, karaya iner (`kasaba.ziyaretciler`), oyuncu konuşup düelloya davet eder.
- `korsanlar.gd` denizdeki AI korsanlar (kayıtları `dunya_sim.liste`) (`saldiri` sinyali → karşılaşma konuşması → `oyun.savas_baslat(k, tohum, "bordalama"|"duello")`), `canavarlar.gd` deniz canavarları (aynı sinyal, `canavar: true`; `canavar_ciz` statik çizim)
- ARŞİV (savaş akışında kullanılmaz): `betikler/savas.gd` 16x16 turlu savaş tahtası, `betikler/puzzle/duello.gd` Kılıç Düellosu. `betikler/puzzle/baskin.gd` yalnızca meyhanedeki dostane taş oyunu (`hizli_baskin(..., dostane=true)`).
- Zaferde %25 bakım payı gövde onarımına gider (`oyun.savas_bitti`); Top istasyonunun gülleleri savaşa mürettebat enerjisi olarak taşınır.
- Kara katmanı: `kasaba.gd` (veri: `veri/kasabalar.json`; Y-sıralı çizim, yürünebilirlik), `karakter.gd` (parçalı, paletle renklenen karakter; `varliklar/uretilen/karakterler/<id>_sprite_sheet.png/.json` varsa Sprite Atölye sayfası), `joystick.gd`, `diyalog.gd` (veri: `veri/diyaloglar.json`; etki/koşul dili dosyanın başında). Durum (`oyun.durum`: dostluk, görev) `user://kayit.json`'a yazılır; test modlarında kayıt kapalı.
- NPC replikleri Speko (Cartesia Türkçe sesleri) ile üretilir → `varliklar/ses/konusma/<ad>.ogg`, JSON'da `"ses": "<ad>"`.
- Kolay mod (kullanıcı isteği, 29 Kasım): mini oyunlar şimdilik zorlaştırılmaz; Match-3 düşmanı kolayda da sıkmayacak hızda (G2: taban APM kolay 26 / normal 36 / zor 48), AI korsanlar kolayda biraz yavaş büyür (`Rpg.zorluk = "kolay"`).
- **Karakter tarzı (kullanıcı kararı, 29 Kasım akşamı): tombul, büyük kafalı (Puzzle Pirates oranları).** Kod çizimi bu oranlarda; NPC görselleri Sprite Atölye chibi hattından (kıyafet hattının ince gövdesi kullanılmaz). Gemi içi = izometrik güverte (`GemiIc`, üst güverte + alt kat).
- Mürettebat görselleri: Sprite Atölye chibi hattı (`m3_*` sayfaları, telefon belleği için 64 px kareye küçültülür); yoksa `karakter.gd` PALETLER ile kod çizimi.

## Test (göndermeden önce mutlaka)
```
godot --headless --path . --editor --quit          # içe aktar, parse hatası var mı
godot --headless --path . -- --deneme              # "TEST TAMAM" yazmalı
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 -- --onizleme=onizleme
```
Son komut `onizleme/` klasörüne 30 ekran görüntüsü yazar (7-10, 12, 27 Match-3 bordalama, 30 karada kaptan düellosu, 21 hareket halinde harita (G1 siyah oranı yazılır), 22 gemi sınıfları, 23-24 dükkân, 25 gemi içi, 26 korsanlar tablosu, 28-29 yeni NPC'ler, 33-36 Aşama C: liman ekranı, harita sancakları (34, 34b korsan limanı), kuşatma savaşı, kendi limanın). `-- --dunya` yalnız 100 günlük dünya dengesini çalıştırır; görüntülere bakıp kontrol et ve depoya ekle.

## Derleme
`main`'e her push'ta `.github/workflows/android.yml` APK derler ve `son-surum` sürümüne yükler.
Her çalışmanın özeti `GUNLUK.md`'ye eklenir.
