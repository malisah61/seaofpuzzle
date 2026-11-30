extends Node2D
## Deniz haritası (G15: BÜYÜK AÇIK DÜNYA): adalar, kayalıklar, hazineler, bölgeler ve sis verisi.
## - Dünya ~24000x18000 px. Eski 10000x7500'lük alan "Tropik Sığlar" başlangıç bölgesi olarak AYNEN eski algoritmayla
##   (aynı rastgele dizisiyle) üretilir: eski kayıtlar ve liman kimlikleri bozulmaz. Gerisi 2000 px'lik PARÇALAR halinde
##   dünya TOHUMUYLA üretilir (parça tohumu = karma(tohum, px, py)): aynı tohum → aynı dünya. Tohum kayda yazılır.
## - Ada türleri: issiz (küçük ıssız), koy (köy adası, iskeleli), sehir (büyük liman şehri), kale (kale adası),
##   gizli_koy (kaçakçı koyu). Yerleşimler (koy/sehir/kale) liman.gd'nin liman listesine girer.
##   `kasaba_uretici` (Callable) doluysa köy/şehir adaları için kasaba verisi üretilir (karaya çıkılabilir; oyun.gd TEMBEL kurar).
## - PARÇA SİSTEMİ: çizim düğümleri yalnız kameranın görüş dikdörtgeni + 1 parça + gidiş yönünde önden yüklenir,
##   uzaklaşınca boşaltılır (telefon belleği). Çarpışma/liman sorguları parça uzamsal diziniyle (bütün adaları taramadan).
##   Yüklenmemiş yer deniz rengidir (su ColorRect tüm dünyayı kaplar; G1 siyah oranı 0).
## - Bölge tonu: 500 px/piksel tek doku (tek çizim çağrısı). Sisli bölgede keşif yarıçapı küçük ve yağmur çizilir.
## - Sis: keşfedilmemiş yer açık pusla kapalı; kesfet() yalnız değişen hücreleri `degisen`e yazar (sis.gd yalnız onları günceller).

const Bolgeler := preload("res://betikler/harita/bolgeler.gd")
const HUCRE := 200.0
## Keşif yarıçapı ekranın yarı köşegeninden (1280x720 → ≈734 px) en az bir hücre büyük: ekranın içi hep açık (G1)
const KESIF_YARICAP := 1000.0
const ILERI_BAKIS := 480.0   # gemi yönünde ileriye bakış (gemi varmadan 2 hücre önü açılır)
const PARCA := 2000.0
const ESKI := Vector2(10000, 7500)          # eski haritanın boyutu (başlangıç bölgesi)
const VARSAYILAN_TOHUM := 20261130
const BOLGE_HUCRE := 500.0
const ADA_ADLARI := [
	"Martı Adası", "Kırık Pusula", "Mercan Koyu", "Fırtına Burnu", "Yeşil Kaplumbağa",
	"Rom Adası", "Sisli Kayalar", "İnci Körfezi", "Kartal Yuvası", "Tuzlu Liman",
	"Kemik Burnu", "Altın Kum", "Rüzgarlı Tepe", "Yalnız Palmiye", "Kara Mercan", "Ay Koyu",
]
## Yeni adalar için ad kökleri (bölgeye göre) ve türe göre son ek
const AD_KOK := {
	"tropik": ["Palmiye", "Mercan", "Yunus", "Kaplumbağa", "Hindistan", "Papağan", "Sedef", "Kumru", "Muz", "Turkuaz"],
	"acik": ["Balina", "Albatros", "Ufuk", "Pusula", "Rüzgâr", "Dalga", "Yıldız", "Mavi", "Kartal", "Usta"],
	"sisli": ["Puslu", "Gölge", "Hayalet", "Duman", "Gri", "Fısıltı", "Yağmur", "Şimşek", "Sis", "Kuzgun"],
	"korsan": ["Kızıl", "Kurukafa", "Kanlı", "Kemik", "Kara Bayrak", "Kanca", "Barut", "Zehir", "Yamyam", "Rom"],
	"donanma": ["Amiral", "Sancak", "Kraliyet", "Hilal", "Kalkan", "Tuğra", "Burç", "Kule", "Mızrak", "Lâle"],
}
const AD_EK := {"issiz": ["Adası", "Adacığı", "Kayası", "Burnu"], "koy": ["Köyü"], "sehir": ["Şehri", "Limanı"], "kale": ["Kalesi", "Hisarı"], "gizli_koy": ["Koyu", "Mağarası"]}

var boyut := Vector2(6000, 6000)
var tohum := VARSAYILAN_TOHUM
var bolgeler := Bolgeler.new()
var kasaba_uretici: Callable          # G15 kancası: func(ada: Dictionary) -> Dictionary (kasabalar.json şeması) ya da {}
var adalar: Array = []        # {merkez, r, kum, cim, sig, palmiyeler, ad, liman, kasaba, tur, bolge, tohum, yerlesim, ...}
var kasaba_verileri: Array = []   # veri/kasabalar.json
var kayaliklar: Array = []    # {merkez, r}
var hazineler: Array = []     # Vector2
var sis_w := 0
var sis_h := 0
var acik := PackedByteArray()
var degisen := PackedInt32Array()   # sis.gd için: son güncellemeden beri açılan hücreler
var parca_w := 0
var parca_h := 0
var yuklu := {}               # Vector2i → ParcaDugumu
var istatistik := {"yuklenen": 0, "bosaltilan": 0, "en_cok_aktif": 0}
var bolge_doku: ImageTexture
var _bolge_izgara := PackedByteArray()
var _bolge_listesi: Array = []
var _bw := 0
var _bh := 0
var _parca_ada := {}          # Vector2i → [ada no] (merkezi bu parçada olan; çizim)
var _parca_kaya := {}         # Vector2i → [kaya no] (çizim)
var _dizin_ada := {}          # Vector2i → [ada no] (300 px payla değdiği parçalar; sorgu)
var _dizin_kaya := {}         # Vector2i → [kaya no]
var _son_merkez := Vector2.INF
var _ileri := Vector2.ZERO
var _guncelleme_sayac := 0.0
var _kullanilan_ad := {}
var _ton_sprite: Sprite2D
var hava: Node2D
var _rng := RandomNumberGenerator.new()


func olustur(b: Vector2) -> void:
	boyut = b
	bolgeler.kur(tohum)
	parca_w = int(ceil(boyut.x / PARCA))
	parca_h = int(ceil(boyut.y / PARCA))
	_rng.seed = 20261116
	# Kasaba adaları (karaya çıkılabilen, evli ve NPC'li büyük adalar). İlki başlangıç limanıdır.
	var f := FileAccess.open("res://veri/kasabalar.json", FileAccess.READ)
	if f != null:
		var j = JSON.parse_string(f.get_as_text())
		if j is Dictionary:
			kasaba_verileri = j.get("kasabalar", [])
	for kv in kasaba_verileri:
		var a := _ada(Vector2(kv.merkez[0], kv.merkez[1]), 0.0, str(kv.ad), true, int(kv.boyut[0]), int(kv.boyut[1]))
		a["kasaba"] = kv
		a.tur = "kale" if str(kv.get("id", "")) == "firtina" or str(kv.ad).contains("Kale") else "sehir"
		_ada_ekle(a, "tropik")
	if adalar.is_empty():
		_ada_ekle(_ada(Vector2(800, 3000), 260.0, "Başlangıç Limanı", true), "tropik")
	# 1) BAŞLANGIÇ BÖLGESİ: eski algoritma, eski boyutla (aynı rastgele dizisi → aynı adalar, aynı liman kimlikleri)
	var ada_hedef := 32 if boyut.x > 7000 else 17
	var deneme := 0
	while adalar.size() < ada_hedef and deneme < 3000:
		deneme += 1
		var r := _rng.randf_range(130.0, 330.0)
		var m := Vector2(_rng.randf_range(r + 200, ESKI.x - r - 200), _rng.randf_range(r + 200, ESKI.y - r - 200))
		if _bos_mu(m, r + 260.0):
			var ad: String = ADA_ADLARI[(adalar.size() - 1) % ADA_ADLARI.size()]
			var liman := adalar.size() % 4 == 0
			var a := _ada(m, r, ad, liman)
			a.tur = "koy" if liman else "issiz"
			_ada_ekle(a, "tropik")
	deneme = 0
	var kaya_hedef := 80 if boyut.x > 7000 else 45
	while kayaliklar.size() < kaya_hedef and deneme < 4000:
		deneme += 1
		var kr := _rng.randf_range(16.0, 34.0)
		var km := Vector2(_rng.randf_range(150, ESKI.x - 150), _rng.randf_range(150, ESKI.y - 150))
		if _bos_mu(km, kr + 160.0) and km.distance_to(baslangic_noktasi()) > 500.0:
			_kaya_ekle({"merkez": km, "r": 22.0, "karo": [49, 50, 51][_rng.randi() % 3], "aci": _rng.randf() * TAU})
	deneme = 0
	var hazine_hedef := 60 if boyut.x > 7000 else 32
	while hazineler.size() < hazine_hedef and deneme < 4000:
		deneme += 1
		var hm := Vector2(_rng.randf_range(150, ESKI.x - 150), _rng.randf_range(150, ESKI.y - 150))
		if _bos_mu(hm, 120.0):
			hazineler.append(hm)
	# 2) GENİŞ DÜNYA: parça parça, dünya tohumuyla
	if boyut.x > ESKI.x + 1000.0:
		for py in parca_h:
			for px in parca_w:
				_parca_uret(px, py)
	# Yerleşim adalarına kasaba verisi (kanca) ve süs/bina
	for a in adalar:
		if a.kasaba == null and a.yerlesim and a.tur != "kale" and kasaba_uretici.is_valid():
			var kv = kasaba_uretici.call(a)
			if kv is Dictionary and not (kv as Dictionary).is_empty():
				a.kasaba = kv
				a.tembel = true   # oyun.gd yalnız gemi yakındayken kurar
		if a.kasaba == null and a.yerlesim and (a.binalar as Array).is_empty():
			_bina_susle(a)
	sis_w = int(ceil(boyut.x / HUCRE))
	sis_h = int(ceil(boyut.y / HUCRE))
	acik.resize(sis_w * sis_h)
	acik.fill(0)
	_bolge_tonu_kur()
	hava = HavaEfekti.new()
	hava.d = self
	hava.z_index = 15
	add_child(hava)
	queue_redraw()


# --- Üretim ---------------------------------------------------------------------------------

static func karma(a: int, b: int, c: int) -> int:
	var h := hash([a, b, c])
	return h & 0x7fffffff


func _parca_uret(px: int, py: int) -> void:
	var r_parca := Rect2(px * PARCA, py * PARCA, PARCA, PARCA)
	var eski_alan := Rect2(Vector2.ZERO, ESKI).grow(350.0)
	if eski_alan.encloses(r_parca):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = karma(tohum, px, py)
	var bid := bolgeler.bolge_id(r_parca.get_center())
	var bv := bolgeler.bolge(bid)
	var yog := float(bv.get("ada_yogunluk", 1.0))
	var n := int(yog) + (1 if rng.randf() < yog - floor(yog) else 0)
	for i in n:
		var tur := Bolgeler.agirlikli(bv.get("ada_tur", {"issiz": 1}), rng)
		for deneme in 25:
			var a := _ada_aday(tur, rng, r_parca, bid)
			if not a.is_empty():
				_ada_ekle(a, bolgeler.bolge_id(a.merkez))
				break
	# Kayalıklar (sisli/korsan sularında daha çok) ve hazineler (zenginliğe göre)
	var kaya_n := rng.randi_range(3, 6) + (2 if bid == "sisli" or bid == "korsan" else 0)
	for i in kaya_n:
		var km := Vector2(rng.randf_range(r_parca.position.x + 100, r_parca.end.x - 100), rng.randf_range(r_parca.position.y + 100, r_parca.end.y - 100))
		if km.x > boyut.x - 150 or km.y > boyut.y - 150 or eski_alan.has_point(km):
			continue
		if _bos_mu_dizin(km, 180.0):
			_kaya_ekle({"merkez": km, "r": 22.0, "karo": [49, 50, 51][rng.randi() % 3], "aci": rng.randf() * TAU})
	var haz_n := int(round(rng.randf_range(1.5, 3.0) * float(bv.get("zenginlik", 1.0))))
	for i in haz_n:
		var hm := Vector2(rng.randf_range(r_parca.position.x + 150, r_parca.end.x - 150), rng.randf_range(r_parca.position.y + 150, r_parca.end.y - 150))
		if hm.x > boyut.x - 150 or hm.y > boyut.y - 150 or eski_alan.has_point(hm):
			continue
		if _bos_mu_dizin(hm, 120.0):
			hazineler.append(hm)


func _ada_aday(tur: String, rng: RandomNumberGenerator, rp: Rect2, bid: String) -> Dictionary:
	var w := 0
	var h := 0
	var r := 0.0
	match tur:
		"koy":   # G16 kasaba üreticisinin köy boyu (12x9) — satıcı tezgâhları ve halk sığsın
			w = rng.randi_range(11, 12)
			h = rng.randi_range(8, 9)
		"sehir":   # şehir 16x11
			w = rng.randi_range(15, 16)
			h = rng.randi_range(10, 11)
		"kale":
			w = rng.randi_range(7, 9)
			h = rng.randi_range(6, 8)
		"gizli_koy":
			r = rng.randf_range(150.0, 250.0)
		_:
			r = rng.randf_range(110.0, 240.0)
	var yaricap := r if w == 0 else Vector2(w, h).length() * K * 0.5
	var pay := yaricap + 200.0
	if rp.size.x < pay * 2.0 or rp.size.y < pay * 2.0:
		pay = minf(rp.size.x, rp.size.y) * 0.45
	var m := Vector2(rng.randf_range(rp.position.x + pay, rp.end.x - pay), rng.randf_range(rp.position.y + pay, rp.end.y - pay))
	if m.x > boyut.x - yaricap - 250 or m.y > boyut.y - yaricap - 250 or m.x < yaricap + 250 or m.y < yaricap + 250:
		return {}
	if Rect2(Vector2.ZERO, ESKI).grow(yaricap + 300.0).has_point(m):
		return {}
	if not _bos_mu_dizin(m, yaricap + 300.0):
		return {}
	var ad := _ad_uret(tur, bid, rng)
	var yerlesim := tur == "koy" or tur == "sehir" or tur == "kale"
	var a := _ada(m, r, ad, yerlesim, w, h, rng)
	a.tur = tur
	if tur == "gizli_koy":
		a.gizli = true
	return a


func _ad_uret(tur: String, bid: String, rng: RandomNumberGenerator) -> String:
	var kokler: Array = AD_KOK.get(bid, AD_KOK.acik)
	var ekler: Array = AD_EK.get(tur, ["Adası"])
	for deneme in 30:
		var ad := "%s %s" % [kokler[rng.randi() % kokler.size()], ekler[rng.randi() % ekler.size()]]
		if not _kullanilan_ad.has(ad):
			_kullanilan_ad[ad] = true
			return ad
	var no := 2
	while true:
		var ad := "%s %s %d" % [kokler[0], ekler[0], no]
		if not _kullanilan_ad.has(ad):
			_kullanilan_ad[ad] = true
			return ad
		no += 1
	return "Ada"


func _ada_ekle(a: Dictionary, bid: String) -> void:
	var no := adalar.size()
	a.no = no
	a.bolge = bid
	if not a.has("tur"):
		a.tur = "issiz"
	a.yerlesim = a.tur == "koy" or a.tur == "sehir" or a.tur == "kale"
	a.tohum = karma(tohum if no >= 32 else 20261116, no, int((a.merkez as Vector2).x))
	if not a.has("binalar"):
		a.binalar = []
	if not a.has("gizli"):
		a.gizli = false
	_kullanilan_ad[str(a.ad)] = true
	adalar.append(a)
	var pa := parca_no(a.merkez)
	if not _parca_ada.has(pa):
		_parca_ada[pa] = []
	(_parca_ada[pa] as Array).append(no)
	var gr: Rect2 = (a.rect as Rect2).grow(300.0)
	for py in range(maxi(0, int(gr.position.y / PARCA)), mini(parca_h, int(gr.end.y / PARCA) + 1)):
		for px in range(maxi(0, int(gr.position.x / PARCA)), mini(parca_w, int(gr.end.x / PARCA) + 1)):
			var anahtar := Vector2i(px, py)
			if not _dizin_ada.has(anahtar):
				_dizin_ada[anahtar] = []
			(_dizin_ada[anahtar] as Array).append(no)


func _kaya_ekle(k: Dictionary) -> void:
	var no := kayaliklar.size()
	kayaliklar.append(k)
	var pa := parca_no(k.merkez)
	if not _parca_kaya.has(pa):
		_parca_kaya[pa] = []
	(_parca_kaya[pa] as Array).append(no)
	var gr := Rect2(k.merkez - Vector2(80, 80), Vector2(160, 160))
	for py in range(maxi(0, int(gr.position.y / PARCA)), mini(parca_h, int(gr.end.y / PARCA) + 1)):
		for px in range(maxi(0, int(gr.position.x / PARCA)), mini(parca_w, int(gr.end.x / PARCA) + 1)):
			var anahtar := Vector2i(px, py)
			if not _dizin_kaya.has(anahtar):
				_dizin_kaya[anahtar] = []
			(_dizin_kaya[anahtar] as Array).append(no)


func parca_no(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int(p.x / PARCA), 0, maxi(0, parca_w - 1)), clampi(int(p.y / PARCA), 0, maxi(0, parca_h - 1)))


## Yerleşim adası (kasabasız) için basit evler / kale duvarları (çizimde kullanılır; kasaba kurulunca çizilmez).
func _bina_susle(a: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(a.tohum)
	var r: Rect2 = (a.rect as Rect2).grow(-K * 1.2)
	var n: int = {"koy": rng.randi_range(4, 6), "sehir": rng.randi_range(10, 14), "kale": 1}.get(a.tur, 0)
	var konan: Array = []
	for i in n * 6:
		if konan.size() >= n:
			break
		var p := Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
		var bos := true
		for q in konan:
			if (q[0] as Vector2).distance_to(p) < 90.0:
				bos = false
		if a.tur == "kale":
			p = r.get_center()
		if bos:
			konan.append([p, a.tur, rng.randi() % 4])
	a.binalar = konan
	# Kenarlara birkaç palmiye
	for i in 4 + n / 2:
		var kenar := Vector2(rng.randf_range(r.position.x, r.end.x), [r.position.y, r.end.y][rng.randi() % 2])
		(a.suslar as Array).append([kenar, [70, 71, 72][rng.randi() % 3], rng.randf_range(0.8, 1.1), rng.randf() * TAU])


func _bos_mu(m: Vector2, mesafe: float) -> bool:
	for a in adalar:
		if m.distance_to(a.merkez) < a.r + mesafe:
			return false
	for k in kayaliklar:
		if m.distance_to(k.merkez) < k.r + mesafe * 0.5:
			return false
	return true


## Uzamsal dizinle boşluk denetimi: yalnız çevredeki 3x3 parça (adalar ≤ ~650 px yarıçaplı).
func _bos_mu_dizin(m: Vector2, mesafe: float) -> bool:
	var pn := parca_no(m)
	for py in range(pn.y - 1, pn.y + 2):
		for px in range(pn.x - 1, pn.x + 2):
			var anahtar := Vector2i(px, py)
			for i in _parca_ada.get(anahtar, []):
				var a: Dictionary = adalar[i]
				if m.distance_to(a.merkez) < float(a.r) + mesafe:
					return false
			for i in _parca_kaya.get(anahtar, []):
				var k: Dictionary = kayaliklar[i]
				if m.distance_to(k.merkez) < float(k.r) + mesafe * 0.5:
					return false
	return true


const K := 64.0
const V := preload("res://betikler/varlik.gd")
# Kenney Pirate Pack karo numaraları (9 dilim)
const CIMLI := {"sol_ust": 6, "ust": [7, 8], "sag_ust": 9, "sol": [22, 38], "orta": [23, 24, 39, 40], "sag": [25, 41], "sol_alt": 54, "alt": [55, 56], "sag_alt": 57}
const KUMLU := {"sol_ust": 1, "ust": [2], "sag_ust": 3, "sol": [17], "orta": [18, 4, 20], "sag": [19], "sol_alt": 33, "alt": [34], "sag_alt": 35}
const SIG := {"sol_ust": 10, "ust": [11], "sag_ust": 12, "sol": [26], "orta": [27], "sag": [28], "sol_alt": 42, "alt": [43], "sag_alt": 44}


func _secim(kume: Dictionary, x: int, y: int, w: int, h: int, rng: RandomNumberGenerator) -> int:
	var anahtar := "orta"
	if y == 0:
		anahtar = "sol_ust" if x == 0 else ("sag_ust" if x == w - 1 else "ust")
	elif y == h - 1:
		anahtar = "sol_alt" if x == 0 else ("sag_alt" if x == w - 1 else "alt")
	elif x == 0:
		anahtar = "sol"
	elif x == w - 1:
		anahtar = "sag"
	var v = kume[anahtar]
	if v is Array:
		return v[rng.randi() % v.size()]
	return v


func _ada(m: Vector2, r: float, ad: String, liman: bool, w_zorla := 0, h_zorla := 0, rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = _rng
	var w := clampi(int(round(r / 55.0)), 3, 8)
	var h := clampi(int(round(r / 55.0 * rng.randf_range(0.7, 1.1))), 3, 7)
	if w_zorla > 0:
		w = w_zorla
		h = h_zorla
	var kose := (m - Vector2(w, h) * K / 2.0).snapped(Vector2(K, K))
	var rect := Rect2(kose, Vector2(w, h) * K)
	var kume := CIMLI if (w >= 4 and h >= 4) else KUMLU
	var karolar: Array = []
	for y in h:
		for x in w:
			karolar.append([kose + Vector2(x, y) * K, _secim(kume, x, y, w, h, rng)])
	var sig: Array = []
	for y in h + 2:
		for x in w + 2:
			sig.append([kose + Vector2(x - 1, y - 1) * K, _secim(SIG, x, y, w + 2, h + 2, rng)])
	var suslar: Array = []
	for y in range(1, h - 1 if w_zorla == 0 else 1):
		for x in range(1, w - 1):
			var zar := rng.randf()
			var p := kose + (Vector2(x, y) + Vector2(rng.randf_range(0.3, 0.7), rng.randf_range(0.3, 0.7))) * K
			if zar < 0.35:
				suslar.append([p, [70, 71, 72][rng.randi() % 3], rng.randf_range(0.8, 1.15), rng.randf() * TAU])
			elif zar < 0.45:
				suslar.append([p, [65, 66, 67][rng.randi() % 3], 0.8, rng.randf() * TAU])
			elif zar < 0.6 and kume == CIMLI:
				suslar.append([p, [87, 88][rng.randi() % 2], 1.0, rng.randf() * TAU])
	if liman and w_zorla == 0:
		suslar.append([kose + Vector2(1.5, 1.5) * K, 14, 1.0, 0.0])
	return {
		"merkez": rect.get_center(), "r": rect.size.length() / 2.0, "rect": rect, "ad": ad, "liman": liman,
		"karolar": karolar, "sig": sig, "suslar": suslar,
		"iskele": rect.position + Vector2(w * K, floor(h / 2.0) * K), "kasaba": null,
	}


func baslangic_noktasi() -> Vector2:
	var r: Rect2 = adalar[0].rect
	return Vector2(r.end.x + 230.0, r.get_center().y + 90.0)


# --- Bölgeler --------------------------------------------------------------------------------

func _bolge_tonu_kur() -> void:
	_bw = int(ceil(boyut.x / BOLGE_HUCRE))
	_bh = int(ceil(boyut.y / BOLGE_HUCRE))
	_bolge_listesi = bolgeler.idler()
	_bolge_izgara.resize(_bw * _bh)
	var img := Image.create(_bw, _bh, false, Image.FORMAT_RGBA8)
	for y in _bh:
		for x in _bw:
			var id := bolgeler.bolge_id(Vector2((x + 0.5) * BOLGE_HUCRE, (y + 0.5) * BOLGE_HUCRE))
			_bolge_izgara[y * _bw + x] = maxi(0, _bolge_listesi.find(id))
			img.set_pixel(x, y, bolgeler.ton(id))
	bolge_doku = ImageTexture.create_from_image(img)
	if _ton_sprite == null:
		_ton_sprite = Sprite2D.new()
		_ton_sprite.centered = false
		_ton_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_ton_sprite.z_index = -1   # adaların altında, suyun üstünde
		add_child(_ton_sprite)
	_ton_sprite.texture = bolge_doku
	_ton_sprite.scale = Vector2(BOLGE_HUCRE, BOLGE_HUCRE)


## Noktanın bölgesi (önbellekli ızgaradan).
func bolge_id(p: Vector2) -> String:
	if _bw == 0:
		return bolgeler.bolge_id(p)
	var x := clampi(int(p.x / BOLGE_HUCRE), 0, _bw - 1)
	var y := clampi(int(p.y / BOLGE_HUCRE), 0, _bh - 1)
	return str(_bolge_listesi[_bolge_izgara[y * _bw + x]])


func bolge(p: Vector2) -> Dictionary:
	return bolgeler.bolge(bolge_id(p))


## Bölgede rastgele deniz noktası (gemi doğumu için). Bulamazsa boş Vector2.INF.
func bolgede_nokta(id: String, rng: RandomNumberGenerator, kacin := Vector2.INF, kacin_mesafe := 0.0) -> Vector2:
	for deneme in 300:
		var p := Vector2(rng.randf_range(300, boyut.x - 300), rng.randf_range(300, boyut.y - 300))
		if bolge_id(p) != id:
			continue
		if kacin != Vector2.INF and p.distance_to(kacin) < kacin_mesafe:
			continue
		if carpisma(p).itme == Vector2.ZERO and not limanda_mi(p):
			return p
	return Vector2.INF


func yerlesimler() -> Array:
	return adalar.filter(func(a): return bool(a.yerlesim))


func turden(tur: String) -> Array:
	return adalar.filter(func(a): return str(a.tur) == tur)


# --- Sis ---------------------------------------------------------------------------------------

func kesif_yaricapi(p: Vector2) -> float:
	return KESIF_YARICAP * float(bolge(p).get("gorus", 1.0))


## Gemi çevresindeki sisi açar. Yeni hücre açıldıysa true döner.
func kesfet(p: Vector2) -> bool:
	var degisti := false
	var yr := kesif_yaricapi(p)
	var hr := int(ceil(yr / HUCRE))
	var cx := int(p.x / HUCRE)
	var cy := int(p.y / HUCRE)
	for y in range(max(0, cy - hr), min(sis_h, cy + hr + 1)):
		for x in range(max(0, cx - hr), min(sis_w, cx + hr + 1)):
			var i := y * sis_w + x
			if acik[i] == 0:
				var merkez := Vector2((x + 0.5) * HUCRE, (y + 0.5) * HUCRE)
				if merkez.distance_to(p) <= yr:
					acik[i] = 1
					degisen.append(i)
					degisti = true
	return degisti


## Bir dikdörtgenin altındaki bütün sis hücrelerini açar (kasabaya çıkınca).
func alan_ac(r: Rect2) -> void:
	for y in range(maxi(0, int(r.position.y / HUCRE)), mini(sis_h, int(r.end.y / HUCRE) + 1)):
		for x in range(maxi(0, int(r.position.x / HUCRE)), mini(sis_w, int(r.end.x / HUCRE) + 1)):
			var i := y * sis_w + x
			if acik[i] == 0:
				acik[i] = 1
				degisen.append(i)


func acik_mi(p: Vector2) -> bool:
	var x := int(p.x / HUCRE)
	var y := int(p.y / HUCRE)
	if x < 0 or y < 0 or x >= sis_w or y >= sis_h:
		return false
	return acik[y * sis_w + x] == 1


func kesif_orani() -> float:
	var n := 0
	for v in acik:
		n += v
	return float(n) / maxf(1.0, float(acik.size()))


# --- Sorgular (uzamsal dizinle) -------------------------------------------------------------------

## Gemiyi karadan ve kayalıklardan iter. {"itme": Vector2, "hasar": float}
func carpisma(p: Vector2) -> Dictionary:
	var itme := Vector2.ZERO
	var hasar := 0.0
	var pn := parca_no(p)
	for i in _dizin_ada.get(pn, []):
		var a: Dictionary = adalar[i]
		var r: Rect2 = a.rect.grow(18.0)
		if r.has_point(p):
			var sol := p.x - r.position.x
			var sag := r.end.x - p.x
			var ust := p.y - r.position.y
			var alt := r.end.y - p.y
			var en_az := minf(minf(sol, sag), minf(ust, alt))
			if en_az == sol:
				itme.x -= sol
			elif en_az == sag:
				itme.x += sag
			elif en_az == ust:
				itme.y -= ust
			else:
				itme.y += alt
	for i in _dizin_kaya.get(pn, []):
		var k: Dictionary = kayaliklar[i]
		var d2: Vector2 = p - k.merkez
		var sinir2: float = k.r + 20.0
		if d2.length() < sinir2:
			itme += d2.normalized() * (sinir2 - d2.length() + 10.0)
			hasar = 7.0
	return {"itme": itme, "hasar": hasar}


func hazine_topla(p: Vector2) -> int:
	for i in range(hazineler.size() - 1, -1, -1):
		if p.distance_to(hazineler[i]) < 70.0:
			hazineler.remove_at(i)
			# G15: zengin bölgelerde (Korsan Denizi, Sisli) hazine daha değerli
			return int(round(_rng.randi_range(20, 80) * float(bolge(p).get("zenginlik", 1.0))))
	return 0


func limanda_mi(p: Vector2) -> bool:
	for i in _dizin_ada.get(parca_no(p), []):
		var a: Dictionary = adalar[i]
		if a.liman and (a.rect as Rect2).grow(240.0).has_point(p):
			return true
	return false


## Noktaya en yakın ada (yalnız çevre parçalar). Yoksa {}.
func yakin_ada(p: Vector2, mesafe := 1500.0) -> Dictionary:
	var en := {}
	var mes := mesafe
	var pn := parca_no(p)
	for py in range(pn.y - 1, pn.y + 2):
		for px in range(pn.x - 1, pn.x + 2):
			for i in _parca_ada.get(Vector2i(px, py), []):
				var d: float = (adalar[i].merkez as Vector2).distance_to(p)
				if d < mes:
					mes = d
					en = adalar[i]
	return en


# --- Parça yükleme / boşaltma -----------------------------------------------------------------

class ParcaDugumu extends Node2D:
	var d: Node2D
	var anahtar: Vector2i

	func _draw() -> void:
		d.parca_ciz(self, anahtar)


## Kamera merkezine göre parçaları yükler/boşaltır. ekran: görünen alan (px). zorla: eşiksiz hemen.
func parca_guncelle(merkez: Vector2, ekran: Vector2, delta := 0.0, zorla := false) -> void:
	if _son_merkez != Vector2.INF:
		_ileri = _ileri.lerp(merkez - _son_merkez, 0.2) if delta > 0.0 else _ileri
	_son_merkez = merkez
	_guncelleme_sayac -= delta
	var orta := parca_no(merkez)
	if not zorla and _guncelleme_sayac > 0.0 and yuklu.has(orta):
		return
	_guncelleme_sayac = 0.2
	var gorus := Rect2(merkez - ekran / 2.0, ekran)
	var istenen := {}
	_parcalari_isaretle(gorus.grow(PARCA), istenen)
	# Gidiş yönünde önden yükleme (G1: gemi varmadan hazır)
	if _ileri.length() > 0.5:
		var on := gorus
		on.position += _ileri.normalized() * PARCA * 1.5
		_parcalari_isaretle(on.grow(PARCA * 0.5), istenen)
	for anahtar in istenen:
		if not yuklu.has(anahtar):
			var n := ParcaDugumu.new()
			n.d = self
			n.anahtar = anahtar
			add_child(n)
			yuklu[anahtar] = n
			istatistik.yuklenen += 1
	var tut := gorus.grow(PARCA * 2.2)
	for anahtar in yuklu.keys():
		if istenen.has(anahtar):
			continue
		var pr := Rect2(Vector2(anahtar) * PARCA, Vector2(PARCA, PARCA))
		if not tut.intersects(pr):
			yuklu[anahtar].queue_free()
			yuklu.erase(anahtar)
			istatistik.bosaltilan += 1
	istatistik.en_cok_aktif = maxi(int(istatistik.en_cok_aktif), yuklu.size())


func _parcalari_isaretle(r: Rect2, istenen: Dictionary) -> void:
	for py in range(maxi(0, int(floor(r.position.y / PARCA))), mini(parca_h, int(floor(r.end.y / PARCA)) + 1)):
		for px in range(maxi(0, int(floor(r.position.x / PARCA))), mini(parca_w, int(floor(r.end.x / PARCA)) + 1)):
			istenen[Vector2i(px, py)] = true


func parca_ciz(ci: CanvasItem, anahtar: Vector2i) -> void:
	for i in _parca_kaya.get(anahtar, []):
		var k: Dictionary = kayaliklar[i]
		var t: Texture2D = V.karo(k.karo)
		ci.draw_circle(k.merkez, 34.0, Color(1, 1, 1, 0.18))
		ci.draw_set_transform(k.merkez, k.aci, Vector2.ONE)
		ci.draw_texture(t, -t.get_size() / 2.0)
		ci.draw_set_transform(Vector2.ZERO)
	for i in _parca_ada.get(anahtar, []):
		ada_ciz(ci, adalar[i])


func ada_ciz(ci: CanvasItem, a: Dictionary) -> void:
	var font := ThemeDB.fallback_font
	for k in a.sig:
		ci.draw_texture_rect(V.karo(k[1]), Rect2(k[0], Vector2(K, K)), false)
	if a.liman:
		for i in 3:
			ci.draw_texture_rect(V.karo(76), Rect2(a.iskele + Vector2(i * K, 0), Vector2(K, K)), false)
	for k in a.karolar:
		ci.draw_texture_rect(V.karo(k[1]), Rect2(k[0], Vector2(K, K)), false)
	var kasabali: bool = a.kasaba != null
	if not kasabali:
		for su in a.suslar:
			var t: Texture2D = V.karo(su[1])
			ci.draw_set_transform(su[0], su[3], Vector2(su[2], su[2]))
			ci.draw_texture(t, -t.get_size() / 2.0)
		ci.draw_set_transform(Vector2.ZERO)
		for b in a.get("binalar", []):
			_bina_ciz(ci, b[0], str(b[1]), int(b[2]), a)
		if a.get("gizli", false):
			# Gizli koy: mağara ağzı ve kum içinde sandık izi
			var c: Vector2 = (a.rect as Rect2).get_center()
			ci.draw_circle(c, 30.0, Color(0.15, 0.12, 0.1))
			ci.draw_arc(c, 30.0, PI, TAU, 16, Color(0.4, 0.35, 0.3), 6.0)
	var ek := ""
	if a.kasaba != null:
		ek = " (kasaba)"
	var yazi: String = str(a.ad) + ek
	var gen := font.get_string_size(yazi, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	var r: Rect2 = a.rect
	var yp := Vector2(r.get_center().x - gen / 2.0, r.end.y + K + 34.0)
	ci.draw_string_outline(font, yp, yazi, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 7, Color(0.08, 0.2, 0.3, 0.85))
	ci.draw_string(font, yp, yazi, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 0.97, 0.88))


const CATI := [Color(0.78, 0.28, 0.2), Color(0.25, 0.45, 0.75), Color(0.85, 0.6, 0.2), Color(0.35, 0.6, 0.3)]


func _bina_ciz(ci: CanvasItem, p: Vector2, tur: String, renk: int, a: Dictionary) -> void:
	if tur == "kale":
		# Kale: taş sur, köşe kuleleri ve ortada burç
		var r: Rect2 = (a.rect as Rect2).grow(-K * 1.4)
		ci.draw_rect(r, Color(0.55, 0.52, 0.48))
		ci.draw_rect(r.grow(-16), Color(0.45, 0.6, 0.35))
		ci.draw_rect(r, Color(0.3, 0.28, 0.26), false, 4.0)
		for kose in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
			ci.draw_circle(kose, 22.0, Color(0.6, 0.57, 0.52))
			ci.draw_arc(kose, 22.0, 0, TAU, 14, Color(0.3, 0.28, 0.26), 3.0)
		var m := r.get_center()
		ci.draw_rect(Rect2(m - Vector2(34, 34), Vector2(68, 68)), Color(0.62, 0.58, 0.54))
		ci.draw_rect(Rect2(m - Vector2(34, 34), Vector2(68, 68)), Color(0.3, 0.28, 0.26), false, 3.0)
		ci.draw_line(m, m + Vector2(0, -70), Color(0.35, 0.25, 0.15), 3.0)
		ci.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -70), m + Vector2(34, -60), m + Vector2(0, -50)]), Color(0.85, 0.2, 0.18))
		return
	var boy := Vector2(46, 34) if tur == "koy" else Vector2(56, 42)
	ci.draw_rect(Rect2(p - boy / 2.0 + Vector2(4, 6), boy), Color(0, 0, 0, 0.2))
	ci.draw_rect(Rect2(p - boy / 2.0, boy), Color(0.93, 0.86, 0.7))
	var cati: Color = CATI[renk % CATI.size()]
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-boy.x / 2 - 6, -boy.y / 2 + 4), p + Vector2(0, -boy.y / 2 - 22), p + Vector2(boy.x / 2 + 6, -boy.y / 2 + 4)]), cati)
	ci.draw_rect(Rect2(p + Vector2(-6, boy.y / 2 - 16), Vector2(12, 16)), Color(0.45, 0.3, 0.18))


# --- Kayıt -------------------------------------------------------------------------------------

func kaydet() -> Dictionary:
	return {"tohum": tohum, "w": sis_w, "h": sis_h, "sis": Marshalls.raw_to_base64(acik.compress(FileAccess.COMPRESSION_DEFLATE)), "sis_boy": acik.size()}


## Keşif sisini geri yükler (tohum dünya üretilmeden önce oyun.gd'de okunur).
func yukle(d: Dictionary) -> bool:
	if int(d.get("w", 0)) != sis_w or int(d.get("h", 0)) != sis_h or str(d.get("sis", "")) == "":
		return false
	var ham := Marshalls.base64_to_raw(str(d.sis))
	var acilmis := ham.decompress(int(d.get("sis_boy", sis_w * sis_h)), FileAccess.COMPRESSION_DEFLATE)
	if acilmis.size() != acik.size():
		return false
	acik = acilmis
	degisen.clear()
	return true


## Dünya imzası (deneme): ada ad/konum/tür özetinin karması.
func imza() -> int:
	var parcalar: Array = []
	for a in adalar:
		parcalar.append("%s|%d|%d|%s" % [a.ad, int((a.merkez as Vector2).x), int((a.merkez as Vector2).y), a.tur])
	return hash("/".join(parcalar))


# --- Hava (sisli fırtına bölgesinde yağmur) --------------------------------------------------------

class HavaEfekti extends Node2D:
	var d: Node2D
	var siddet := 0.0
	var _zaman := 0.0

	func _process(delta: float) -> void:
		_zaman += delta
		var kam := get_viewport().get_camera_2d()
		if kam == null:
			return
		position = kam.get_screen_center_position()
		var hedef := clampf((float(d.bolge(position).get("ruzgar", 0.0)) - 0.5) * 2.0, 0.0, 1.0)
		siddet = move_toward(siddet, hedef, delta * 1.2)
		if siddet > 0.01 or visible:
			visible = siddet > 0.01
			queue_redraw()

	func _draw() -> void:
		if siddet <= 0.01:
			return
		var ekran := get_viewport_rect().size
		draw_rect(Rect2(-ekran / 2.0 - Vector2(50, 50), ekran + Vector2(100, 100)), Color(0.15, 0.18, 0.25, 0.18 * siddet))
		var n := int(70 * siddet)
		for i in n:
			var x := fposmod(i * 97.3 + _zaman * 160.0, ekran.x + 100) - ekran.x / 2.0 - 50
			var y := fposmod(i * 53.7 + _zaman * 700.0, ekran.y + 100) - ekran.y / 2.0 - 50
			draw_line(Vector2(x, y), Vector2(x - 9, y + 26), Color(0.8, 0.85, 0.95, 0.45 * siddet), 1.5)
