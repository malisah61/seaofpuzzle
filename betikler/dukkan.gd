extends RefCounted
## DÜKKÂN (Shop) — G3: kaptan/mürettebat eşyası (silah, zırh, şapka, ceket, tılsım), gemi sınıfı, gemi yükseltmeleri,
## gemi eşyaları ve mürettebat kiralama. Veriler: veri/esya.json, veri/gemi_yukseltme.json.
## Mantık saf (static) fonksiyonlardır: hem oyuncu (oyun.gd) hem AI korsanlar (dunya_sim.gd) aynı kuralla alışveriş yapar.
## Satın alınan her şey statları gerçekten değiştirir ve Match-3 savaşına yansır (TASARIM.md 7):
##   kaptan:  A += Σ saldiri/100, D += Σ savunma/100, can_max = can_taban + Σ can, savaş başı kalkan = Σ kalkan
##   mürettebat: saldiri/savunma/hiz statına eşya puanı eklenir (formülde sadakatle çarpılır), can_max += Σ can
##   gemi (yalnız gemideyken/bordalama): yükseltme ve eşya bonusları kaptan çarpanına eklenir
##   renk bonusları (kirmizi..mor): o renk taşın etkisi × (1 + Σ oran)
## Görsel: kuşanılan eşyanın "gorunum" alanı karakter.gd paletine yazılır (kıyafet katmanı), gemi eşyası
## gemi_gorunum.gd'de kendi katmanını açar.

const RENKLER := ["kirmizi", "mavi", "yesil", "sari", "mor"]
const KIRALAMA := {"tayfa": 60, "topcu": 120, "dumenci": 120, "cerrah": 140, "casus": 140, "kilic_ustasi": 160}
static var _esya := {}
static var _gemi := {}


static func _json(yol: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(yol)) if FileAccess.file_exists(yol) else null
	return d if d is Dictionary else {}


static func esya_verisi() -> Dictionary:
	if _esya.is_empty():
		_esya = _json("res://veri/esya.json")
	return _esya


static func gemi_verisi() -> Dictionary:
	if _gemi.is_empty():
		_gemi = _json("res://veri/gemi_yukseltme.json")
	return _gemi


static func esya(id: String) -> Dictionary:
	for e in esya_verisi().get("esyalar", []):
		if e.id == id:
			return e
	return {}


static func esyalar(yuvalar: Array = []) -> Array:
	var l: Array = []
	for e in esya_verisi().get("esyalar", []):
		if yuvalar.is_empty() or yuvalar.has(e.yuva):
			l.append(e)
	return l


static func yuva_adi(y: String) -> String:
	return str(esya_verisi().get("yuvalar", {}).get(y, y))


static func siniflar() -> Array:
	return gemi_verisi().get("siniflar", [])


static func sinif(id: String) -> Dictionary:
	for s in siniflar():
		if s.id == id:
			return s
	return siniflar()[1] if siniflar().size() > 1 else {"id": "slup", "ad": "Slup", "sira": 1, "boy": [92, 32], "direk": 1, "top_yuva": 6, "kadro": 5, "ambar": 4, "govde_max": 100, "hiz": 1.0}


static func sonraki_sinif(id: String) -> Dictionary:
	var s := sinif(id)
	for x in siniflar():
		if int(x.sira) == int(s.sira) + 1:
			return x
	return {}


static func yukseltme(id: String) -> Dictionary:
	for y in gemi_verisi().get("yukseltmeler", []):
		if y.id == id:
			return y
	return {}


static func gemi_esyasi(id: String) -> Dictionary:
	for e in gemi_verisi().get("esyalar", []):
		if e.id == id:
			return e
	return {}


static func yeni_gemi() -> Dictionary:
	return (gemi_verisi().get("baslangic", {"sinif": "slup", "govde": 1, "yelken": 1, "top_sayi": 4, "top_kalite": 1, "ambar": 0, "esyalar": []}) as Dictionary).duplicate(true)


# --- Bonus hesapları ---------------------------------------------------------------------

static func _ekle(t: Dictionary, b: Dictionary, kat := 1.0) -> void:
	for k in b:
		t[k] = float(t.get(k, 0.0)) + float(b[k]) * kat


## Bir üyenin (kaptan ya da mürettebat) kuşandığı eşyaların toplam bonusu.
static func uye_bonusu(u: Dictionary) -> Dictionary:
	var t := {}
	var kus: Dictionary = u.get("kusanilan", {})
	for y in kus:
		var e := esya(str(kus[y]))
		if not e.is_empty():
			_ekle(t, e.get("bonus", {}))
	return t


## Üyenin türetilmiş değerlerini yeniler: u.ek (saldiri/savunma/hiz eşya puanı) ve can_max = can_taban + can.
## Eski kayıtlarda can_taban yoksa mevcut can_max taban sayılır.
static func uye_yenile(u: Dictionary) -> void:
	if not u.has("can_taban"):
		u.can_taban = float(u.get("can_max", 50))
	var b := uye_bonusu(u)
	u.ek = {"saldiri": float(b.get("saldiri", 0.0)), "savunma": float(b.get("savunma", 0.0)), "hiz": float(b.get("hiz", 0.0))}
	var eski_max := float(u.get("can_max", u.can_taban))
	u.can_max = float(u.can_taban) + float(b.get("can", 0.0))
	if u.can_max > eski_max:
		u.can = float(u.get("can", 0.0)) + (u.can_max - eski_max)   # yeni zırhın canı hemen gelir
	u.can = minf(float(u.get("can", u.can_max)), u.can_max)


## Gemi yükseltme + gemi eşyası bonusları.
static func gemi_bonusu(g: Dictionary) -> Dictionary:
	var t := {}
	for y in gemi_verisi().get("yukseltmeler", []):
		var sv := float(g.get(y.id, 0))
		if y.id in ["govde", "yelken", "top_kalite"]:
			sv -= 1.0   # 1. seviye taban
		if sv > 0.0:
			_ekle(t, y.get("seviye_bonus", {}), sv)
	for id in g.get("esyalar", []):
		_ekle(t, gemi_esyasi(str(id)).get("bonus", {}))
	return t


static func gemi_ambar(g: Dictionary) -> int:
	return int(sinif(str(g.get("sinif", "slup"))).get("ambar", 4)) + int(gemi_bonusu(g).get("ambar", 0.0))


static func gemi_kadro(g: Dictionary) -> int:
	return int(sinif(str(g.get("sinif", "slup"))).get("kadro", 5))


static func gemi_harita_hiz(g: Dictionary) -> float:
	return float(sinif(str(g.get("sinif", "slup"))).get("hiz", 1.0)) * (1.0 + float(gemi_bonusu(g).get("harita_hiz", 0.0)))


static func gemi_govde_max(g: Dictionary) -> float:
	return float(sinif(str(g.get("sinif", "slup"))).get("govde_max", 100)) + float(gemi_bonusu(g).get("govde_max", 0.0))


## Savaş tarafının ekipman sözlüğü (savas_yoneticisi Taraf.ekipman): rpg.carpanlar'ın saldiri/savunma bonusu,
## savaş başı kalkan ve renk çarpanları. mod "duello": gemi bonusu yok (karada yalnız kaptan, G4).
static func taraf_bonusu(kaptan: Dictionary, kadro: Array, g: Dictionary, mod := "bordalama") -> Dictionary:
	var kb := uye_bonusu(kaptan)
	var t := {"saldiri": float(kb.get("saldiri", 0.0)) / 100.0, "savunma": float(kb.get("savunma", 0.0)) / 100.0,
		"kalkan": float(kb.get("kalkan", 0.0)), "renk": {}, "ad": ""}
	var renk := {}
	for r in RENKLER:
		renk[r] = float(kb.get(r, 0.0))
	if mod != "duello":
		for u in kadro:
			var ub := uye_bonusu(u)
			for r in RENKLER:
				renk[r] += float(ub.get(r, 0.0)) * 0.5   # mürettebat tılsımı yarım etkili
		if not g.is_empty():
			var gb := gemi_bonusu(g)
			t.saldiri += float(gb.get("saldiri", 0.0)) / 100.0 + 0.02 * float(g.get("top_sayi", 0))
			t.savunma += float(gb.get("savunma", 0.0)) / 100.0
			t.kalkan += float(gb.get("kalkan", 0.0))
			for r in RENKLER:
				renk[r] += float(gb.get(r, 0.0))
	t.renk = renk
	var silah := esya(str(kaptan.get("kusanilan", {}).get("silah", "")))
	t.ad = str(silah.get("ad", ""))
	return t


## Tek satır bonus açıklaması: "Saldırı +18 · Kırmızı +%5"
static func bonus_yazi(b: Dictionary) -> String:
	var adlar := {"saldiri": "Saldırı", "savunma": "Savunma", "hiz": "Hız", "can": "Can", "kalkan": "Kalkan", "kirmizi": "Kırmızı",
		"mavi": "Mavi", "yesil": "Yeşil", "sari": "Sarı", "mor": "Mor", "govde_max": "Gövde", "ambar": "Ambar", "harita_hiz": "Seyir"}
	var p: Array = []
	for k in b:
		var v := float(b[k])
		if k in RENKLER or k == "harita_hiz":
			p.append("%s +%%%d" % [adlar.get(k, k), int(round(v * 100))])
		else:
			p.append("%s +%d" % [adlar.get(k, k), int(v)])
	return " · ".join(p)


# --- Satın alma (fiyat, uygunluk, uygulama) -------------------------------------------------
## tur: "esya" (id = esya id, uye = kuşanacak kişi) | "yukseltme" (id = govde|yelken|top_sayi|top_kalite|ambar)
##      | "gemi_esya" (id) | "sinif" (bir sonraki gemi sınıfı) | "murettebat" (id = sınıf)

static func fiyat(tur: String, id: String, g: Dictionary) -> int:
	match tur:
		"esya":
			return int(esya(id).get("fiyat", 0))
		"gemi_esya":
			return int(gemi_esyasi(id).get("fiyat", 0))
		"sinif":
			return int(sonraki_sinif(str(g.get("sinif", "slup"))).get("fiyat", 0))
		"murettebat":
			return int(KIRALAMA.get(id, 80))
		"yukseltme":
			var y := yukseltme(id)
			var f = y.get("fiyat", 0)
			if f is Array:
				var sv := int(g.get(id, 0))   # sıradaki seviyenin fiyatı
				if id in ["govde", "yelken", "top_kalite"]:
					sv = int(g.get(id, 1))
				return int(f[mini(sv, (f as Array).size() - 1)])
			return int(f)
	return 0


## Alınabilir mi? Boş metin = evet, değilse nedeni.
static func engel(tur: String, id: String, g: Dictionary, uye: Dictionary = {}, kadro_sayisi := 0) -> String:
	match tur:
		"esya":
			if esya(id).is_empty():
				return "yok"
			if uye.is_empty():
				return "kime?"
			var e := esya(id)
			if str(uye.get("kusanilan", {}).get(str(e.yuva), "")) == id:
				return "takılı"
		"gemi_esya":
			if gemi_esyasi(id).is_empty():
				return "yok"
			if (g.get("esyalar", []) as Array).has(id):
				return "takılı"
		"sinif":
			if sonraki_sinif(str(g.get("sinif", "slup"))).is_empty():
				return "en büyük sınıf"
		"murettebat":
			if kadro_sayisi >= gemi_kadro(g):
				return "gemi dolu"
		"yukseltme":
			var y := yukseltme(id)
			if y.is_empty():
				return "yok"
			var mx = y.get("max", 1)
			var ust := int(sinif(str(g.get("sinif", "slup"))).get("top_yuva", 6)) if str(mx) == "top_yuva" else int(mx)
			if int(g.get(id, 0)) >= ust:
				return "en üst seviye"
	return ""


## Satın alınanı uygular (para düşmeyi çağıran yapar). Kuşanılan eşyanın eskisi dönüş değeridir (sandığa).
static func uygula(tur: String, id: String, g: Dictionary, uye: Dictionary = {}) -> String:
	var eski := ""
	match tur:
		"esya":
			var e := esya(id)
			if not uye.has("kusanilan"):
				uye.kusanilan = {}
			eski = str(uye.kusanilan.get(str(e.yuva), ""))
			uye.kusanilan[str(e.yuva)] = id
			uye_yenile(uye)
		"gemi_esya":
			if not g.has("esyalar"):
				g.esyalar = []
			(g.esyalar as Array).append(id)
		"sinif":
			var s := sonraki_sinif(str(g.get("sinif", "slup")))
			if not s.is_empty():
				g.sinif = s.id
		"yukseltme":
			var taban := 1 if id in ["govde", "yelken", "top_kalite"] else 0
			g[id] = int(g.get(id, taban)) + 1
	return eski


## Kiralanan yeni mürettebat (dünya simülasyonu ve oyuncu için).
static func yeni_uye(sinif_id: String, rng: RandomNumberGenerator, ad := "", dusman := true) -> Dictionary:
	var s: Dictionary = {}
	var md: Dictionary = _json("res://veri/murettebat.json")
	for x in md.get("dusman_sablonlari", {}).get("kadro", []):
		if x.sinif == sinif_id:
			s = (x as Dictionary).duplicate(true)
	if s.is_empty():
		s = {"sinif": sinif_id, "saldiri": 7, "savunma": 6, "hiz": 8, "sadakat": 55, "can_max": 40, "gorunus": "m3_dusman_tayfa", "palet": "dusman_tayfa"}
	if ad == "":
		var adlar: Array = md.get("dusman_sablonlari", {}).get("adlar", ["Tayfa"])
		ad = str(adlar[rng.randi() % adlar.size()])
	s.ad = ad
	s.id = "%s_%d" % [sinif_id, rng.randi() % 1000000]
	s.can = float(s.can_max)
	s.can_taban = float(s.can_max)
	s.durum = "saglam"
	s.ton = rng.randf()
	s.kusanilan = {}
	if not dusman:
		var sinif_paleti := {"topcu": "topcu", "dumenci": "dumenci", "cerrah": "cerrah", "casus": "casus", "kilic_ustasi": "kilic_ustasi"}
		s.palet = sinif_paleti.get(sinif_id, "korsan")
		s.gorunus = "m3_" + sinif_id if sinif_paleti.has(sinif_id) else ""
		s.sadakat = 65
	return s


## Kuşanılan eşyaların görünümü → karakter.gd paletine yazılacak kıyafet katmanları.
static func giyim(u: Dictionary) -> Dictionary:
	var g := {}
	var kus: Dictionary = u.get("kusanilan", {})
	for y in ["ceket", "zirh", "sapka", "silah"]:
		var e := esya(str(kus.get(y, "")))
		for k in e.get("gorunum", {}):
			var v = e.gorunum[k]
			g[k] = Color(float(v[0]), float(v[1]), float(v[2])) if v is Array else v
	return g
