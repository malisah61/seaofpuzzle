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
const TEMEL_HASAR := 3.6           # G21(a): 4 → 3,6 (eşit güçte savaş 60-120 sn)
const TEMEL_KALKAN := 4.0         # G21(a): 3 → 4 (savunma stratejisi zayıftı)
const KADEME_ADIM := 0.15         # G21(a): 0,25 → 0,15
const KADEME_TAVAN := 1.6
const BUYUK_ESIK := 5
const BUYUK_PAY := 0.4
const YORGUNLUK_BAS := 100.0      # G21(a): uzayan savaşta fırtına — bu sn'den sonra hasar artar (kilitlenme olmasın)
const YORGUNLUK_OLCEK := 40.0     # her 40 sn'de +%100 hasar
const GUC_FARKI_US := 0.25        # G21(c): güç oranı^0,25 hasar çarpanı (güçlü taraf zayıfı daha hızlı yener)
const GUC_FARKI_SINIR := [0.6, 1.6]
const KRITIK_PAY := 0.75          # sarı yükü dolu kırmızı en çok ×1,75 (eskiden ×2)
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
## G20/G21(c): seviye başına saldırı/savunma +SEVIYE_STAT, hız yarısı (yetenek ağacının üstüne; AI tayfası da aynı kural).
const SEVIYE_STAT := 1.0


static func stat(u: Dictionary, ad: String) -> float:
	var sv := maxi(0, int(u.get("seviye", 1)) - 1) * SEVIYE_STAT * (0.5 if ad == "hiz" else 1.0)
	return float(u.get(ad, 0.0)) + float(u.get("ek", {}).get(ad, 0.0)) + float(u.get("agac_ek", {}).get(ad, 0.0)) + sv


## G21(d): savaşta en çok ON_SAF_MAX kişi ön safta (tahta başında) çalışır; gerisi YEDEK.
## Yedekler azalan getiriyle pasif bonus verir: k. yedeğin payı YEDEK_PAY × YEDEK_AZALMA^k (toplam tavan ≈ 1,3 kişi).
const ON_SAF_MAX := 6
const YEDEK_PAY := 0.2
const YEDEK_AZALMA := 0.85


## Yedek payları: [0.2, 0.17, 0.1445, ...] — sınırsız artış yok.
static func yedek_payi(k: int) -> float:
	return YEDEK_PAY * pow(YEDEK_AZALMA, k)


## Güç çarpanları (TASARIM.md 4.1). ekipman: {saldiri, savunma} kaptanın bonusu.
## kadro'nun ilk ON_SAF_MAX ayaktaki üyesi tam sayılır; fazlası ve yedek listesi azalan payla (G21 d).
static func carpanlar(kadro: Array, ekipman := {}, yedek: Array = []) -> Dictionary:
	var s := 0.0
	var d := 0.0
	var h := 0.0
	var c := 0.0
	var tam := 0
	var yk := 0
	var hepsi: Array = kadro + yedek
	for i in hepsi.size():
		var u: Dictionary = hepsi[i]
		var m: float = DURUM_KATSAYI.get(str(u.get("durum", "saglam")), 0.0)
		if m <= 0.0:
			continue
		var pay := 1.0
		if tam < ON_SAF_MAX and i < kadro.size():
			tam += 1
		else:
			pay = yedek_payi(yk)
			yk += 1
		var sad := float(u.get("sadakat", 100)) / 100.0 * pay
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


## G21(a): kademe başına +KADEME_ADIM, en çok KADEME_TAVAN (uzun zincir tek başına savaşı bitirmesin).
static func kademe_carpani(k: int) -> float:
	return minf(KADEME_TAVAN, 1.0 + KADEME_ADIM * maxf(0.0, k - 1))


## G21(c): güç farkı hasar çarpanı — kendi gücü / rakip gücü üzeri GUC_FARKI_US, sınırlı.
static func guc_farki_carpani(kendi: float, rakip: float) -> float:
	return clampf(pow(maxf(1.0, kendi) / maxf(1.0, rakip), GUC_FARKI_US), GUC_FARKI_SINIR[0], GUC_FARKI_SINIR[1])


## G21(a): savaş YORGUNLUK_BAS sn'yi geçince bütün hasar artar (iki taraf da kalkan/iyileşmeyle sonsuza dek dayanamasın).
static func yorgunluk(sure: float) -> float:
	return 1.0 + maxf(0.0, sure - YORGUNLUK_BAS) / YORGUNLUK_OLCEK


## G21(a): büyük temizlemede (çizgili/fıçı/pusula) BUYUK_ESIK'ten sonraki taşlar BUYUK_PAY kadar sayılır.
static func etkin_tas(n: int) -> float:
	return float(n) if n <= BUYUK_ESIK else BUYUK_ESIK + (n - BUYUK_ESIK) * BUYUK_PAY


static func kirmizi_hasar(n: int, A: float, k: int, kritik: float) -> float:
	return etkin_tas(n) * TEMEL_HASAR * A * kademe_carpani(k) * kritik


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


## G21(d): mürettebatın kaptan canına eşdeğer katkısı — ilk ON_SAF_MAX tam (×0,6), fazlası azalan payla.
## dunya_sim.guc_puani için ortak formül (sınırsız kalabalık sınırsız güç demek olmasın).
static func kadro_can_katkisi(kadro: Array) -> float:
	var t := 0.0
	var tam := 0
	var yk := 0
	for u in kadro:
		if not ayakta(u):
			continue
		var can := float(u.get("can_max", 40)) * 0.6
		if tam < ON_SAF_MAX:
			tam += 1
			t += can
		else:
			t += can * yedek_payi(yk)
			yk += 1
	return t


## G21(c): tek sayılık savaş gücü (denge tabloları, AI-AI karşılaştırma). Match-3 ile aynı statlar:
## (kaptan canı + mürettebat can katkısı) × A × D × hız payı.
static func savas_gucu(kaptan: Dictionary, kadro: Array, ekipman := {}, yedek: Array = []) -> float:
	var c := carpanlar(kadro, ekipman, yedek)
	var can := float(kaptan.get("can_max", 200)) + kadro_can_katkisi(kadro + yedek)
	return can * float(c.A) * float(c.D) * sqrt(float(c.H))


## G21(d): gemi sınıfına göre ön saf (savaşta tahta başındaki) en çok kişi. veri/gemi_yukseltme.json siniflar.on_saf.
static func on_saf_kapasitesi(sinif_id: String) -> int:
	for s in veri("gemi_yukseltme").get("siniflar", []):
		if str(s.get("id", "")) == sinif_id:
			return mini(ON_SAF_MAX, int(s.get("on_saf", s.get("kadro", 5))))
	return 5
