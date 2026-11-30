# DENGE ANALİZİ — Savaş, güç ölçeklemesi, mürettebat (G20 + G21 a/c/d)

Kaynak: `betikler/deneme_g20.gd` (çizimsiz eş zamanlı Match-3 motoruyla AI-AI savaşı, 0,1 sn adım, normal zorluk, iki taraf da
aynı AI; taraf yanlılığı için güç/seviye/mürettebat turlarında taraflar her savaşta yer değiştirir). Uzun tur: `godot --headless --path . -- --denge`
(≈8 dk), hızlı ayar: `-- --denge --kisa`. `--deneme` her çalıştırmada 100 savaşlık kısa turu hedef aralıkla denetler.

## Yapılan ayarlar ve gerekçe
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

## (a) Strateji dengesi — 500 AI-AI savaşı (5 strateji × 5 × 20)
| Strateji | Genel kazanma | vs Dengeli/özel | vs Kırmızı | vs Mavi | vs Mor | vs Yeşil |
|---|---|---|---|---|---|---|
| Dengeli/özel taş | %52 | — | %38 | %63 | %60 | %48 |
| Kırmızı (saldırı) | %46 | %63 | — | %30 | %45 | %45 |
| Mavi (savunma) | %48 | %38 | %70 | — | %35 | %50 |
| Mor (sabotaj) | %52 | %40 | %55 | %65 | — | %48 |
| Yeşil (iyileştirme) | %53 | %53 | %55 | %50 | %53 | — |

Süre: ortalama 86 sn, medyan 84, en kısa 8, en uzun 171; süre sınırına (300 sn) takılan yok.
Hiçbir strateji %46-53 dışında değil. Taş-kâğıt-makas: Mavi Kırmızıyı (%70), Dengeli Maviyi (%63), Kırmızı Dengeliyi (%63) yener; Mor Maviye karşı güçlü (%65).

## (c) Güç ölçeklemesi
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

## (d) Mürettebat sayısı (karşı taraf 5 kişi, 30 savaş/nokta)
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
(ekranda "X yedekten öne çıktı!"). Maaş (ekonomi.json `maas.kisi_basina_gun` = 2) kalabalığın bedelidir: 30 kişilik kalyon günde 60 altın.
Öneri (ekonomi kolu): yiyecek gideri ve kalabalık moral cezası (kapasitenin %80'i üstünde günlük -1 moral) ekonomi.json'a eklenebilir.

## G20 yetenekleri (veri/yetenekler.json)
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
