extends RefCounted
## DURUM / RPG — mürettebat, güç çarpanları, hasar/kalkan/iyileşme formülleri, baygın→ölüm, rehin ve moral.
## Formüllerin açık hali: TASARIM.md 4.1–4.3. Veriler: veri/murettebat.json, gemiler.json, limanlar.json, rehin.json.
## Mürettebat kaydı bir Dictionary'dir (şema veri/murettebat.json'da); savaşta ek alanlar: enerji, olum_sayaci, on_saf.

## G2 (29 Kasım akşamı): düşman çok yavaştı (kolay 13). Yeni taban APM: kolay 26, normal 36, zor 48 (TASARIM.md 4.5)
const ZORLUK_APM := {"kolay": 26.0, "normal": 36.0, "zor": 48.0}
const APM_TAVAN := 70.0
const OLUM_SURESI := {"kolay": 22.0, "normal": 15.0, "zor": 10.0}
const DURUM_KATSAYI := {"saglam": 1.0, "yarali": 0.6}
const KALKAN_MAX := 60.0
const TEMEL_HASAR := 4.0
const TEMEL_KALKAN := 3.0
const TEMEL_IYI := 2.5
const TEMEL_ENERJI := 6.0
const KILIC_USTASI_PAYI := 0.35
const ALAN_PAYI := 0.4
static var zorluk := "kolay"       # kolay mod (kullanıcı kararı)
static var _veri := {}


static func veri(ad: String) -> Dictionary:
	if not _veri.has(ad):
		var yol := "res://veri/%s.json" % ad
		var d = JSON.parse_string(FileAccess.get_file_as_string(yol)) if FileAccess.file_exists(yol) else null
		_veri[ad] = d if d is Dictionary else {}
	return _veri[ad]


static func sinif_adi(s: String) -> String:
	return str(veri("murettebat").get("siniflar", {}).get(s, {}).get("ad", s.capitalize()))


static func yeni_kaptan() -> Dictionary:
	return (veri("murettebat").get("oyuncu_kaptan", {}) as Dictionary).duplicate(true)


static func yeni_kadro() -> Array:
	return (veri("murettebat").get("oyuncu_kadro", []) as Array).duplicate(true)


static func gemi_bilgisi(id := "") -> Dictionary:
	var g: Dictionary = veri("gemiler")
	if id == "":
		id = str(g.get("oyuncu_baslangic", "sloop"))
	for s in g.get("gemiler", []):
		if s.id == id:
			return s
	return {"id": "sloop", "ambar": 4, "kadro_kapasitesi": 5, "zirh": 0}


## Korsanın gücüne (1-3) göre düşman kaptanı ve kadrosu. canavar: kadrosuz tek dev.
static func dusman_kur(ad: String, guc: int, rng: RandomNumberGenerator, canavar := false, duello := false) -> Dictionary:
	var s: Dictionary = veri("murettebat").get("dusman_sablonlari", {})
	var olcek := 1.0 + 0.18 * (guc - 1)
	var kap: Dictionary = (s.get("canavar" if canavar else "kaptan", {}) as Dictionary).duplicate(true)
	kap.id = "dusman_kaptan"
	kap.ad = ad
	kap.can_max = round(float(kap.get("can_max", 90)) * olcek)
	kap.can = kap.can_max
	kap.saldiri = float(kap.get("saldiri", 9)) * olcek
	kap.durum = "saglam"
	kap.ton = rng.randf()
	var kadro: Array = []
	if not canavar and not duello:
		var adlar: Array = s.get("adlar", ["Tayfa"])
		var sablon: Array = s.get("kadro", [])
		var adet := mini(sablon.size(), 1 + guc)
		var sira := range(sablon.size())
		for k in adet:
			var u: Dictionary = (sablon[sira[k]] as Dictionary).duplicate(true)
			u.id = "d%d" % k
			u.ad = str(adlar[rng.randi_range(0, adlar.size() - 1)])
			u.can_max = round(float(u.can_max) * olcek)
			u.can = u.can_max
			u.durum = "saglam"
			u.ton = rng.randf()
			kadro.append(u)
	adlari_tekillestir(kadro, rng)
	return {"kaptan": kap, "kadro": kadro}


static func ayakta(u: Dictionary) -> bool:
	return str(u.get("durum", "saglam")) in ["saglam", "yarali"]


static func sinif_ayakta(kadro: Array, sinif: String) -> bool:
	for u in kadro:
		if u.sinif == sinif and ayakta(u):
			return true
	return false


## Etkin stat: ham değer + kuşanılan eşyanın puanı (dukkan.gd uye_yenile → u.ek). G3.
static func stat(u: Dictionary, ad: String) -> float:
	return float(u.get(ad, 0.0)) + float(u.get("ek", {}).get(ad, 0.0))


## Güç çarpanları (TASARIM.md 4.1). ekipman: {saldiri, savunma} kaptanın bonusu.
static func carpanlar(kadro: Array, ekipman := {}) -> Dictionary:
	var s := 0.0
	var d := 0.0
	var h := 0.0
	var c := 0.0
	for u in kadro:
		var m: float = DURUM_KATSAYI.get(str(u.get("durum", "saglam")), 0.0)
		var sad := float(u.get("sadakat", 100)) / 100.0
		s += stat(u, "saldiri") * m * sad
		d += stat(u, "savunma") * m * sad
		h += stat(u, "hiz") * m * sad
		c += stat(u, "savunma") * m * sad
	return {
		"A": 1.0 + s / 100.0 + float(ekipman.get("saldiri", 0.0)),
		"D": 1.0 + d / 100.0 + float(ekipman.get("savunma", 0.0)),
		"C": 1.0 + (0.5 if sinif_ayakta(kadro, "cerrah") else 0.0) + c / 400.0,
		"H": 1.0 + h / 200.0,
	}


## Dakikada hamle (düşman AI'si için). koz: güvertede rehin gösteriliyor.
static func apm(kadro: Array, koz := 0.0, z := "") -> float:
	var hiz := 0.0
	for u in kadro:
		hiz += stat(u, "hiz") * float(DURUM_KATSAYI.get(str(u.get("durum", "saglam")), 0.0))
	var taban: float = ZORLUK_APM.get(z if z != "" else zorluk, 13.0)
	return minf(APM_TAVAN, taban * (1.0 + hiz / 150.0) * (1.0 - koz))


static func kademe_carpani(k: int) -> float:
	return 1.0 + 0.25 * maxf(0.0, k - 1)


static func kirmizi_hasar(n: int, A: float, k: int, kritik: float) -> float:
	return n * TEMEL_HASAR * A * kademe_carpani(k) * kritik


static func kalkan_degeri(n: int, D: float) -> float:
	return n * TEMEL_KALKAN * D


static func iyilesme(n: int, C: float) -> float:
	return n * TEMEL_IYI * C


static func enerji_degeri(n: int, H: float) -> float:
	return n * TEMEL_ENERJI * H


## Mürettebata hasar. Dönüş: "" | "baygin" | "olu". alan: patlama/alan hasarı (baygını öldürür).
static func hasar_al(u: Dictionary, miktar: float, alan := false) -> String:
	var dur := str(u.get("durum", "saglam"))
	if dur == "olu" or dur == "esir":
		return ""
	if dur == "baygin":
		if alan:
			u.durum = "olu"
			u.can = 0.0
			return "olu"
		return ""
	u.can = maxf(0.0, float(u.can) - miktar)
	if u.can <= 0.0:
		u.durum = "baygin"
		u.olum_sayaci = OLUM_SURESI.get(zorluk, 22.0)
		return "baygin"
	if u.can < float(u.can_max) * 0.5:
		u.durum = "yarali"
	return ""


## İyileştirme. Baygını %30 canla kaldırır. Dönüş: "kalkti" | "".
static func tedavi(u: Dictionary, miktar: float) -> String:
	var dur := str(u.get("durum", "saglam"))
	if dur == "olu" or dur == "esir":
		return ""
	if dur == "baygin":
		u.durum = "yarali"
		u.can = float(u.can_max) * 0.3
		u.erase("olum_sayaci")
		return "kalkti"
	u.can = minf(float(u.can_max), float(u.can) + miktar)
	if u.can >= float(u.can_max) * 0.5:
		u.durum = "saglam"
	return ""


## Baygınların ölüm sayacı (savaş sırasında her karede). Cerrah ayaktaysa işlemez. Ölenleri döndürür.
static func baygin_isle(kadro: Array, delta: float) -> Array:
	var olen: Array = []
	if sinif_ayakta(kadro, "cerrah"):
		return olen
	for u in kadro:
		if u.durum == "baygin":
			u.olum_sayaci = float(u.get("olum_sayaci", 20.0)) - delta
			if u.olum_sayaci <= 0.0:
				u.durum = "olu"
				olen.append(u)
	return olen


## Savaş sonu: tedavi edilmemiş baygınlar cerrah varsa yaralı kurtulur, yoksa ölür. Ölenlerin adları.
static func savas_sonu_bayginlar(kadro: Array) -> Array:
	var cerrah := sinif_ayakta(kadro, "cerrah")
	var olen: Array = []
	for u in kadro:
		if u.durum == "baygin":
			if cerrah:
				u.durum = "yarali"
				u.can = float(u.can_max) * 0.2
			else:
				u.durum = "olu"
				olen.append(str(u.ad))
		u.erase("olum_sayaci")
		u.erase("enerji")
	return olen


## Ön saf: ayaktaki ilk iki üye + kılıç ustası.
static func on_saf(kadro: Array) -> Array:
	var on: Array = []
	for u in kadro:
		if ayakta(u) and (on.size() < 2 or u.sinif == "kilic_ustasi"):
			on.append(u)
	return on


static func rehin_sansi(kaptan_mi: bool, casus: bool, teslim: bool) -> float:
	var s := (0.45 if kaptan_mi else 0.55) + (0.25 if casus else 0.0) + (0.35 if teslim else 0.0)
	return minf(1.0, s)


static func rehin_kaydi(u: Dictionary, kaynak: String, guc: int, kaptan_mi := false) -> Dictionary:
	var kur: Dictionary = veri("rehin").get("kurallar", {}).get("deger", {})
	var deger := int(kur.get("kaptan" if kaptan_mi else str(u.sinif), 40)) + int(kur.get("guc_basina", 15)) * guc
	var uye := u.duplicate(true)
	uye.durum = "yarali"
	uye.can = float(uye.get("can_max", 40)) * 0.3
	return {"id": "r_%s_%d" % [str(u.ad).to_lower().replace(" ", "_"), Time.get_ticks_msec() % 100000], "ad": str(u.ad), "sinif": str(u.sinif),
		"kaynak": kaynak, "kaptan_mi": kaptan_mi, "deger": deger, "ikna": 0, "sadakat": 20, "uyeden": uye}


## Oyuncu kadrosunun moral değişimi (TASARIM.md 4.3).
static func moral_degisimi(zafer: bool, olen_sayisi: int, paylasim := true) -> float:
	return (5.0 if zafer else -4.0) + (3.0 if zafer and paylasim else 0.0) - 12.0 * olen_sayisi


## Aynı kadroda aynı adı taşıyan iki tayfa olmasın (savaş panelinde üç "Mızrak Ali" görünüyordu).
## Tekrar eden adlar listeden kullanılmayan bir adla değişir; liste biterse "II", "III" eklenir.
static func adlari_tekillestir(kadro: Array, rng: RandomNumberGenerator = null) -> void:
	var adlar: Array = veri("murettebat").get("dusman_sablonlari", {}).get("adlar", [])
	var kullanilan := {}
	for u in kadro:
		var ad := str(u.get("ad", ""))
		if not kullanilan.has(ad):
			kullanilan[ad] = true
			continue
		var bos: Array = adlar.filter(func(a): return not kullanilan.has(str(a)))
		var yeni := ""
		if not bos.is_empty():
			yeni = str(bos[(rng.randi() if rng != null else kullanilan.size()) % bos.size()])
		else:
			var n := 2
			while kullanilan.has("%s %s" % [ad, ["", "", "II", "III", "IV", "V", "VI"][mini(n, 6)]]):
				n += 1
			yeni = "%s %s" % [ad, ["", "", "II", "III", "IV", "V", "VI"][mini(n, 6)]]
		u.ad = yeni
		kullanilan[yeni] = true
