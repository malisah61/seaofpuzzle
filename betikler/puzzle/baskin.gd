extends "res://betikler/puzzle/puzzle_taban.gd"
## BORDALAMA BASKINI — kanca tutunca açılan 8x8 eşleştirme dövüşü (2. aşama).
## İki taşı kaydır (ya da sırayla dokun): 3+ aynı taş düşmana vurur. Özel taşlar:
##   4'lü çizgi → ÇİZGİLİ (satırı/sütunu temizler), L/T → BOMBA (3x3), 2x2 kare → MARTI (en tehlikeli hedefe uçar),
##   5'li çizgi → KÜRE (takas edildiği rengin hepsini siler).
## HASAR KÖPRÜSÜ: denizde alınan gövde hasarı tahtaya kırılmaz ENKAZ olarak taşınır (sadece özel taşlar kırar).
## Düşman her 3 hamlede bir tahtaya kilit, zırh plakası ya da geri sayımlı bomba koyar veya morale saldırır.
## Düşmanın canı bitince kazanırsın; moral biter ya da hamleler tükenirse kaybedersin.
## Sonuç katki("duello", 1) / katki("duello", -1) ile bildirilir (Rampa Düellosu ile aynı bağlantı).

const S := 8
const HC := 54.0
const TAHTA := Vector2(20, 112)
const HAMLE := 30                 # kolay mod (kullanıcı isteği: şimdilik zorlaştırma)
const KURE := 5
const ENKAZ := 6
const ZIRH := 7
const YATAY := 1
const DIKEY := 2
const BOMBA := 3
const MARTI := 4
const TASLAR := [["Red", "04"], ["Blue", "05"], ["Green", "07"], ["Yellow", "09"], ["Pink", "10"]]
const PARCACIK := ["beyaz", "mavi", "sari", "sari", "beyaz"]
const KOMBO_SOZU := ["", "ÇAT!", "BAM!", "PAT!", "BUUM!", "VUŞŞ!"]
const DUSMAN_SURE := 4
const KOMSU := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var tur := PackedInt32Array()      # 0-4 renk, 5 küre, 6 enkaz, 7 zırh plakası, -1 boş (geçici)
var ozel := PackedInt32Array()     # 0 yok, 1 yatay çizgili, 2 dikey çizgili, 3 bomba, 4 martı
var dayan := PackedInt32Array()    # enkaz / zırh dayanıklılığı
var kilit := PackedByteArray()     # 1 = zincirli taş (kaydırılamaz)
var sayac := PackedInt32Array()    # düşman bombası geri sayımı (0 = yok)
var ofs := PackedFloat32Array()    # düşüş animasyonu (hücre cinsinden kalan yol)

var rakip_ad := "Korsan"
var guc := 1
var dusman_can := 80.0
var dusman_can_max := 80.0
var dusman_zirh := 0.0
var dusman_zirh_max := 0.0
var dusman_sayac := DUSMAN_SURE
var moral := 100.0
var hamle := HAMLE
var tayfa := 0.0
var kademe := 0
var en_iyi_kombo := 0
var ozel_sayisi := 0
var enkaz_baslangic := 0
var asama := "bekle"               # bekle | takas | dusus | bitti
var bitti := false
var kazandi := false

var _rng := RandomNumberGenerator.new()
var _secili := -1
var _surukle_bas := -1
var _surukle_nokta := Vector2.ZERO
var _takas_a := -1
var _takas_b := -1
var _takas_t := 0.0
var _takas_geri := false
var _son_takas: Array = []
var _solan: Array = []             # silinen taşların sönme animasyonu {p, t, ozel, yas}
var _zaman := 0.0
var _bos := 0.0
var _ipucu: Array = []
var _bitis_bekle := -1.0
var _salvo_parilti := 0.0


func baslat() -> void:
	baslik = "Taş Eşleştirme" if dostane else "Bordalama Baskını"
	aciklama = "İki taşı kaydır: 3+ aynı taş düşmana vurur"
	ses_cal("kilic", -2.0)
	if tur.size() > 0:
		return   # kur() tahtayı zaten hazırladı
	_diziler_hazirla()
	_rng.randomize()
	_tahta_kur()
	_cikmaz_coz()


func _diziler_hazirla() -> void:
	# Not: Packed diziler değer tipidir; döngüde kopyası değişir, bu yüzden tek tek boyutlanır
	tur.resize(S * S)
	ozel.resize(S * S)
	dayan.resize(S * S)
	sayac.resize(S * S)
	tur.fill(0)
	ozel.fill(0)
	dayan.fill(0)
	sayac.fill(0)
	kilit.resize(S * S)
	kilit.fill(0)
	ofs.resize(S * S)
	ofs.fill(0.0)


## Rakibe ve gemi durumuna göre kurulum (hasar köprüsü burada işler).
var dostane := false              # meyhane oyunu: enkaz, bomba ve moral saldırısı yok


func kur(ad: String, rakip_guc: int, tohum := -1, dostane_mi := false) -> void:
	rakip_ad = ad
	guc = rakip_guc
	dostane = dostane_mi
	if tur.size() == 0:
		_diziler_hazirla()
	if tohum >= 0:
		_rng.seed = tohum
	else:
		_rng.randomize()
	dusman_can_max = 45.0 + 18.0 * guc if not dostane else 40.0
	dusman_can = dusman_can_max
	dusman_zirh_max = 6.0 * guc if not dostane else 0.0
	dusman_zirh = dusman_zirh_max
	_tahta_kur()
	if dostane:
		baslik = "Taş Eşleştirme"
		moral = 100.0
		_cikmaz_coz()
		return
	# Denizde alınan hasar: kırılmaz enkaz (gövde her 15 eksikte 1, en çok 6)
	var govde: float = gemi.govde if gemi != null else 100.0
	enkaz_baslangic = clampi(int((100.0 - govde) / 15.0), 0, 6)
	_engel_koy(ENKAZ, enkaz_baslangic, 1, 4)
	if guc >= 2:
		_engel_koy(ZIRH, guc - 1, 2, 2)
	# Sintinedeki su morali düşürür
	if gemi != null:
		moral = clampf(100.0 - gemi.su * 0.3, 60.0, 100.0)
	_cikmaz_coz()


func _tahta_kur() -> void:
	for y in S:
		for x in S:
			var i := y * S + x
			tur[i] = _uygun_renk(x, y)
			ozel[i] = 0
			kilit[i] = 0
			sayac[i] = 0
			dayan[i] = 0


## Başlangıçta eşleşme ve 2x2 kare oluşturmayan renk.
func _uygun_renk(x: int, y: int) -> int:
	for deneme in 20:
		var r := _rng.randi() % 5
		if x >= 2 and tur[y * S + x - 1] == r and tur[y * S + x - 2] == r:
			continue
		if y >= 2 and tur[(y - 1) * S + x] == r and tur[(y - 2) * S + x] == r:
			continue
		if x >= 1 and y >= 1 and tur[y * S + x - 1] == r and tur[(y - 1) * S + x] == r and tur[(y - 1) * S + x - 1] == r:
			continue
		return r
	return _rng.randi() % 5


func _engel_koy(t: int, adet: int, can: int, ust_satir: int) -> void:
	var konan := 0
	var deneme := 0
	while konan < adet and deneme < 200:
		deneme += 1
		var i := _rng.randi_range(ust_satir * S, S * S - 1)
		if _renk(i) >= 0 and ozel[i] == 0 and kilit[i] == 0 and sayac[i] == 0:
			tur[i] = t
			dayan[i] = can
			konan += 1


func _renk(i: int) -> int:
	return tur[i] if tur[i] >= 0 and tur[i] <= 4 else -1


func _hareketli(i: int) -> bool:
	return tur[i] >= 0 and tur[i] <= KURE and kilit[i] == 0


func _hucre(p: Vector2) -> int:
	var q := (p - TAHTA) / HC
	if q.x < 0 or q.y < 0 or q.x >= S or q.y >= S:
		return -1
	return int(q.y) * S + int(q.x)


# --- Eşleşme bulma ------------------------------------------------------------

## Tüm eşleşme gruplarını döner: [{renk, hucreler: Array, uzun, yatay, dikey, kare}]
func _eslesmeler() -> Array:
	var parcalar: Array = []   # [renk, hücreler, tür ("y", "d", "k"), uzunluk]
	for y in S:
		var x := 0
		while x < S:
			var r := _renk(y * S + x)
			var son := x
			while son + 1 < S and r >= 0 and _renk(y * S + son + 1) == r:
				son += 1
			if r >= 0 and son - x + 1 >= 3:
				var h: Array = []
				for k in range(x, son + 1):
					h.append(y * S + k)
				parcalar.append([r, h, "y", h.size()])
			x = son + 1
	for x in S:
		var y := 0
		while y < S:
			var r := _renk(y * S + x)
			var son := y
			while son + 1 < S and r >= 0 and _renk((son + 1) * S + x) == r:
				son += 1
			if r >= 0 and son - y + 1 >= 3:
				var h: Array = []
				for k in range(y, son + 1):
					h.append(k * S + x)
				parcalar.append([r, h, "d", h.size()])
			y = son + 1
	for y in S - 1:
		for x in S - 1:
			var i := y * S + x
			var r := _renk(i)
			if r >= 0 and _renk(i + 1) == r and _renk(i + S) == r and _renk(i + S + 1) == r:
				parcalar.append([r, [i, i + 1, i + S, i + S + 1], "k", 4])
	# Hücre paylaşan parçaları birleştir
	var gruplar: Array = []
	for p in parcalar:
		var yeni := {"renk": p[0], "hucreler": {}, "uzun": 0, "yatay": false, "dikey": false, "kare": false}
		for c in p[1]:
			yeni.hucreler[c] = true
		_parca_isle(yeni, p)
		var i := 0
		while i < gruplar.size():
			var g: Dictionary = gruplar[i]
			var ortak := false
			for c in p[1]:
				if g.hucreler.has(c):
					ortak = true
					break
			if ortak:
				yeni.hucreler.merge(g.hucreler)
				yeni.uzun = maxi(yeni.uzun, g.uzun)
				yeni.yatay = yeni.yatay or g.yatay
				yeni.dikey = yeni.dikey or g.dikey
				yeni.kare = yeni.kare or g.kare
				gruplar.remove_at(i)
			else:
				i += 1
		gruplar.append(yeni)
	return gruplar


func _parca_isle(g: Dictionary, p: Array) -> void:
	match p[2]:
		"y":
			g.yatay = true
			g.uzun = maxi(g.uzun, p[3])
		"d":
			g.dikey = true
			g.uzun = maxi(g.uzun, p[3])
		"k":
			g.kare = true


## Gruptan çıkacak özel taş: [tur, ozel] ya da boş.
func _ozel_karari(g: Dictionary) -> Array:
	if g.uzun >= 5:
		return [KURE, 0]
	if g.yatay and g.dikey:
		return [g.renk, BOMBA]
	if g.uzun == 4:
		return [g.renk, YATAY if g.yatay else DIKEY]
	if g.kare:
		return [g.renk, MARTI]
	return []


# --- Oyuncu hamlesi -------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	# Kaydırma: basılan taştan parmağın gittiği yöne takas
	if event is InputEventMouseMotion and _surukle_bas >= 0:
		accept_event()
		var fark: Vector2 = event.position - _surukle_nokta
		if fark.length() > HC * 0.45:
			var d := Vector2i(signi(int(fark.x)), 0) if absf(fark.x) > absf(fark.y) else Vector2i(0, signi(int(fark.y)))
			var a := _surukle_bas
			_surukle_bas = -1
			var q := Vector2i(a % S, a / S) + d
			if q.x >= 0 and q.y >= 0 and q.x < S and q.y < S:
				_secili = -1
				takas(a, q.y * S + q.x)
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_surukle_bas = -1
	super._gui_input(event)


func dokun(p: Vector2) -> void:
	if tus_bul(p) == "salvo":
		salvo()
		return
	var c := _hucre(p)
	if c < 0 or asama != "bekle":
		return
	_bos = 0.0
	_ipucu.clear()
	if _secili >= 0 and _komsu_mu(_secili, c):
		var a := _secili
		_secili = -1
		takas(a, c)
		return
	if _hareketli(c):
		_secili = c
		_surukle_bas = c
		_surukle_nokta = p
		ses_cal("tik", -12.0)
	else:
		_secili = -1
		if kilit[c] == 1:
			bildir("Zincirli taş kaydırılamaz")


func _komsu_mu(a: int, b: int) -> bool:
	return absi(a % S - b % S) + absi(a / S - b / S) == 1


func _degistir(a: int, b: int) -> void:
	var t := tur[a]
	tur[a] = tur[b]
	tur[b] = t
	t = ozel[a]
	ozel[a] = ozel[b]
	ozel[b] = t
	t = sayac[a]
	sayac[a] = sayac[b]
	sayac[b] = t
	t = dayan[a]
	dayan[a] = dayan[b]
	dayan[b] = t


## İki komşu taşı takas eder. Eşleşme yoksa geri döner (hamle harcanmaz).
func takas(a: int, b: int) -> bool:
	if bitti or asama != "bekle" or not _komsu_mu(a, b) or not _hareketli(a) or not _hareketli(b):
		return false
	_bos = 0.0
	_ipucu.clear()
	_degistir(a, b)
	var kure_var := tur[a] == KURE or tur[b] == KURE
	var ikili_ozel := ozel[a] != 0 and ozel[b] != 0
	if not kure_var and not ikili_ozel and _eslesmeler().is_empty():
		_degistir(a, b)
		_takas_a = a
		_takas_b = b
		_takas_t = 0.0
		_takas_geri = true
		asama = "takas"
		ses_cal("hata", -10.0)
		return false
	hamle -= 1
	kademe = 0
	_son_takas = [b, a]
	_takas_a = a
	_takas_b = b
	_takas_t = 0.0
	_takas_geri = false
	asama = "takas"
	ses_cal("tas", -8.0)
	return true


func _takas_bitti() -> void:
	if _takas_geri:
		asama = "bekle"
		return
	var a := _takas_a
	var b := _takas_b
	if tur[a] == KURE or tur[b] == KURE:
		_kure_patlat(a, b)
	elif ozel[a] != 0 and ozel[b] != 0:
		kademe = 1
		_patlat({a: true, b: true}, [], false)
	else:
		_coz_adim()


## Küre takası: diğer taşın rengindeki bütün taşlar silinir. Küre+küre tüm tahtayı temizler.
## Küre + özel taş: o renkteki her taş o özel taşa dönüşüp patlar.
func _kure_patlat(a: int, b: int) -> void:
	var k := a if tur[a] == KURE else b
	var o := b if k == a else a
	var sil := {k: true}
	if tur[o] == KURE:
		for i in S * S:
			if _renk(i) >= 0 or tur[i] == KURE:
				sil[i] = true
		patlama_yazisi(TAHTA + Vector2(S, S) * HC / 2.0, "BUUM!", Color(0.9, 0.4, 1.0))
	else:
		var r := _renk(o)
		var donusum: int = ozel[o]
		for i in S * S:
			if _renk(i) == r:
				sil[i] = true
				if donusum != 0:
					ozel[i] = donusum if donusum != YATAY and donusum != DIKEY else (YATAY if _rng.randf() < 0.5 else DIKEY)
		patlama_yazisi(_merkez(k), "VUŞŞ!", Color(0.7, 0.5, 1.0))
	ozel_sayisi += 1
	tayfa = minf(100.0, tayfa + 15.0)
	kademe = 1
	_patlat(sil, [], false)


func _coz_adim() -> void:
	var gruplar := _eslesmeler()
	if gruplar.is_empty():
		_tur_sonu()
		return
	kademe += 1
	en_iyi_kombo = maxi(en_iyi_kombo, kademe)
	var sil := {}
	var yeni_ozel: Array = []
	for g in gruplar:
		var karar := _ozel_karari(g)
		var yer := -1
		if not karar.is_empty():
			for aday in _son_takas:
				if g.hucreler.has(aday):
					yer = aday
					break
			if yer < 0:
				var liste: Array = g.hucreler.keys()
				liste.sort()
				yer = liste[liste.size() / 2]
			yeni_ozel.append([yer, karar[0], karar[1]])
		for c in g.hucreler:
			if c != yer or ozel[c] != 0:
				sil[c] = true
	_son_takas.clear()
	_patlat(sil, yeni_ozel, true)


## Hücreleri patlatır: özel taşları zincirleme etkinleştirir, engelleri aşındırır, düşmana vurur.
func _patlat(sil: Dictionary, yeni_ozel: Array, eslesme: bool) -> void:
	var kuyruk: Array = sil.keys()
	var islenen := {}
	var bonus := 0.0
	while not kuyruk.is_empty():
		var i: int = kuyruk.pop_back()
		if islenen.has(i):
			continue
		islenen[i] = true
		if ozel[i] != 0 or (tur[i] == KURE and not sil.has(i)):
			bonus += 3.0
			tayfa = minf(100.0, tayfa + 6.0)
			for j in _ozel_alan(i):
				if not islenen.has(j):
					kuyruk.append(j)
	# Eşleşen taşların yanındaki zırh plakaları birer kat aşınır
	if eslesme:
		var asinan := {}
		for i in sil:
			for d in KOMSU:
				var q: Vector2i = Vector2i(i % S, i / S) + d
				if q.x >= 0 and q.y >= 0 and q.x < S and q.y < S and tur[q.y * S + q.x] == ZIRH:
					asinan[q.y * S + q.x] = true
		for j in asinan:
			if not islenen.has(j):
				islenen[j] = true
	var tas_sayisi := 0
	var merkez := Vector2.ZERO
	var korunan := {}
	for y in yeni_ozel:
		korunan[y[0]] = true
	for i in islenen:
		var p := _merkez(i)
		merkez += p
		if tur[i] == ENKAZ or tur[i] == ZIRH:
			dayan[i] -= 1
			if dayan[i] <= 0:
				_solan.append({"p": p, "t": tur[i], "ozel": 0, "yas": 0.0})
				parcacik_patlat(p, "beyaz", 4, 200.0)
				tur[i] = -1
			continue
		if tur[i] < 0:
			continue
		if sayac[i] > 0:
			patlama_yazisi(p, "TAMAM!", Color(0.5, 1.0, 0.6))
			sayac[i] = 0
		kilit[i] = 0
		tas_sayisi += 1
		if korunan.has(i):
			continue
		_solan.append({"p": p, "t": tur[i], "ozel": ozel[i], "yas": 0.0})
		if _solan.size() <= 40:
			parcacik_patlat(p, PARCACIK[tur[i]] if tur[i] <= 4 else "beyaz", 2, 180.0)
		tur[i] = -1
		ozel[i] = 0
	for y in yeni_ozel:
		tur[y[0]] = y[1]
		ozel[y[0]] = y[2]
		kilit[y[0]] = 0
		ozel_sayisi += 1
		tayfa = minf(100.0, tayfa + 10.0)
		parcacik_patlat(_merkez(y[0]), "sari", 8, 240.0)
	# Düşmana vuruş: zincir (kademe) çarpanı
	var vurus := (tas_sayisi + bonus) * (1.0 + 0.25 * maxf(0.0, kademe - 1.0))
	_dusmana_vur(vurus)
	if not islenen.is_empty():
		merkez /= float(islenen.size())
		var soz: String = KOMBO_SOZU[clampi(kademe, 1, 5)]
		if bonus > 0.0 or tas_sayisi >= 6 or kademe >= 2:
			patlama_yazisi(merkez, soz, Color(1, 0.75, 0.2) if kademe <= 1 else Color(0.95, 0.35, 0.3))
		ses_cal("kombo" if kademe >= 2 or bonus > 0.0 else "eslesme", -4.0)
	_yercekimi()
	asama = "dusus"


func _ozel_alan(i: int) -> Array:
	var x := i % S
	var y := i / S
	var alan: Array = []
	if tur[i] == KURE:
		# Başka bir özel taşın vurduğu küre: rastgele bir rengi siler
		var r := _rng.randi() % 5
		for j in S * S:
			if _renk(j) == r:
				alan.append(j)
		return alan
	match ozel[i]:
		YATAY:
			for k in S:
				alan.append(y * S + k)
		DIKEY:
			for k in S:
				alan.append(k * S + x)
		BOMBA:
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if x + dx >= 0 and x + dx < S and y + dy >= 0 and y + dy < S:
						alan.append((y + dy) * S + x + dx)
		MARTI:
			alan.append(_marti_hedefi(i))
	return alan


## Martı en tehlikeli hedefe uçar: düşman bombası > zırh > zincir > enkaz > rastgele taş.
func _marti_hedefi(kaynak: int) -> int:
	for kosul in ["bomba", "zirh", "kilit", "enkaz"]:
		var adaylar: Array = []
		for j in S * S:
			if j == kaynak:
				continue
			match kosul:
				"bomba":
					if sayac[j] > 0:
						adaylar.append(j)
				"zirh":
					if tur[j] == ZIRH:
						adaylar.append(j)
				"kilit":
					if kilit[j] == 1:
						adaylar.append(j)
				"enkaz":
					if tur[j] == ENKAZ:
						adaylar.append(j)
		if not adaylar.is_empty():
			return adaylar[_rng.randi() % adaylar.size()]
	return _rng.randi() % (S * S)


func _dusmana_vur(m: float) -> void:
	if m <= 0.0:
		return
	var zirha := minf(dusman_zirh, m)
	dusman_zirh -= zirha
	dusman_can = maxf(0.0, dusman_can - (m - zirha))


func _yercekimi() -> void:
	for x in S:
		var yaz := S - 1
		for y in range(S - 1, -1, -1):
			var i := y * S + x
			if tur[i] < 0:
				continue
			if yaz != y:
				var j := yaz * S + x
				tur[j] = tur[i]
				ozel[j] = ozel[i]
				dayan[j] = dayan[i]
				kilit[j] = kilit[i]
				sayac[j] = sayac[i]
				ofs[j] = float(yaz - y) + ofs[i]
				tur[i] = -1
				ozel[i] = 0
				kilit[i] = 0
				sayac[i] = 0
				dayan[i] = 0
				ofs[i] = 0.0
			yaz -= 1
		var bos := yaz + 1
		for y in range(yaz, -1, -1):
			var i := y * S + x
			tur[i] = _rng.randi() % 5
			ozel[i] = 0
			kilit[i] = 0
			sayac[i] = 0
			ofs[i] = float(bos)


# --- Tur sonu ve düşman ------------------------------------------------------------

func _tur_sonu() -> void:
	asama = "bekle"
	kademe = 0
	# Düşman bombaları geri sayar; sıfırlanan bomba güverteyi enkaza çevirir
	for i in S * S:
		if sayac[i] > 0:
			sayac[i] -= 1
			if sayac[i] == 0:
				_moral_dus(14.0 + 4.0 * guc)
				tur[i] = ENKAZ
				ozel[i] = 0
				dayan[i] = 1
				kilit[i] = 0
				patlama_yazisi(_merkez(i), "BUUM!", Color(0.95, 0.3, 0.25))
				ses_cal("top", -2.0)
	if dusman_can <= 0.0:
		_bitir(true, rakip_ad + " teslim oldu!")
		return
	dusman_sayac -= 1
	if dusman_sayac <= 0:
		dusman_sayac = DUSMAN_SURE
		_dusman_hamle()
	if moral <= 0.0:
		_bitir(false, "Tayfanın morali çöktü!")
		return
	if hamle <= 0:
		_bitir(false, "Hamlelerin bitti!")
		return
	_cikmaz_coz()


func _dusman_hamle() -> void:
	var secim := _rng.randi() % 4
	if dostane:
		secim = _rng.randi() % 2   # dostane oyunda sadece zincir ve zırh
	match secim:
		0:
			var n := 2 + guc / 2
			var konan := 0
			for deneme in 60:
				var i := _rng.randi() % (S * S)
				if _renk(i) >= 0 and kilit[i] == 0 and sayac[i] == 0:
					kilit[i] = 1
					konan += 1
					if konan >= n:
						break
			bildir(rakip_ad + ": zincir attı!")
			ses_cal("kanca", -6.0)
		1:
			_engel_koy(ZIRH, 1 + guc / 2, 2, 1)
			bildir(rakip_ad + ": zırh plakası!")
			ses_cal("cekic", -4.0)
		2:
			for deneme in 60:
				var i := _rng.randi() % (S * S)
				if _renk(i) >= 0 and kilit[i] == 0 and sayac[i] == 0 and ozel[i] == 0:
					sayac[i] = 5
					break
			bildir(rakip_ad + ": bomba kurdu! Kır onu!")
			ses_cal("hata", -6.0)
		_:
			_moral_dus(6.0 + 3.0 * guc)
			bildir(rakip_ad + " saldırdı!")
			ses_cal("kesik", -2.0)


func _moral_dus(m: float) -> void:
	moral = maxf(0.0, moral - m)
	patlama_yazisi(TAHTA + Vector2(S * HC / 2.0, S * HC * 0.45), "-" + str(int(m)), Color(0.95, 0.4, 0.35))


## Geçerli hamle kalmadıysa renkleri karıştırır.
func _cikmaz_coz() -> void:
	var karisti := false
	for deneme in 30:
		if _eslesmeler().is_empty() and not olasi_takas().is_empty():
			if karisti:
				bildir("Taşlar karıştırıldı")
			return
		karisti = true
		for i in S * S:
			if _renk(i) >= 0 and ozel[i] == 0:
				tur[i] = _rng.randi() % 5


## En çok taş eşleştiren takas [a, b] (bot ve ipucu). Küre her zaman geçerli bir takastır.
func olasi_takas() -> Array:
	var en_iyi: Array = []
	var en_iyi_puan := 0
	for i in S * S:
		if not _hareketli(i):
			continue
		for j in [i + 1, i + S]:
			if j >= S * S or (j == i + 1 and i % S == S - 1) or not _hareketli(j):
				continue
			if tur[i] == KURE or tur[j] == KURE:
				if en_iyi_puan < 20:
					en_iyi_puan = 20
					en_iyi = [i, j]
				continue
			# Hızlı yerel puan (telefon performansı: tüm tahtayı taramadan)
			_degistir(i, j)
			var puan := _yerel_puan(i) + _yerel_puan(j)
			_degistir(i, j)
			if puan > en_iyi_puan:
				en_iyi_puan = puan
				en_iyi = [i, j]
	return en_iyi


## Hücreden geçen yatay/dikey dizi uzunlukları ve 2x2 kareye göre eşleşme puanı (0 = eşleşme yok).
func _yerel_puan(i: int) -> int:
	var r := _renk(i)
	if r < 0:
		return 0
	var x := i % S
	var y := i / S
	var sol := x
	while sol > 0 and _renk(y * S + sol - 1) == r:
		sol -= 1
	var sag := x
	while sag < S - 1 and _renk(y * S + sag + 1) == r:
		sag += 1
	var ust := y
	while ust > 0 and _renk((ust - 1) * S + x) == r:
		ust -= 1
	var alt := y
	while alt < S - 1 and _renk((alt + 1) * S + x) == r:
		alt += 1
	var puan := 0
	if sag - sol + 1 >= 3:
		puan += sag - sol + 1
	if alt - ust + 1 >= 3:
		puan += alt - ust + 1
	if puan == 0:
		for dx in [-1, 1]:
			for dy in [-1, 1]:
				var qx: int = x + dx
				var qy: int = y + dy
				if qx >= 0 and qy >= 0 and qx < S and qy < S and _renk(y * S + qx) == r and _renk(qy * S + x) == r and _renk(qy * S + qx) == r:
					puan = 4
	return puan


## Tayfa yeteneği: Topçu Salvosu — en kalabalık satırı temizler, zırhı delip 12 vurur.
func salvo() -> void:
	if tayfa < 100.0 or asama != "bekle" or bitti:
		return
	tayfa = 0.0
	dusman_can = maxf(0.0, dusman_can - 12.0)
	var satir := _rng.randi_range(2, S - 1)
	var sil := {}
	for x in S:
		sil[satir * S + x] = true
	patlama_yazisi(_merkez(satir * S + S / 2), "BUUM!", Color(1, 0.55, 0.15))
	ses_cal("top")
	_salvo_parilti = 0.5
	kademe = 1
	_patlat(sil, [], false)


func _bitir(k: bool, neden: String) -> void:
	if bitti:
		return
	bitti = true
	kazandi = k
	asama = "bitti"
	bildir(("ZAFER! " if k else "YENİLGİ! ") + neden)
	_bildirim_sure = 2.0
	patlama_yazisi(Vector2(GENISLIK / 2.0, 320), "BUUM!" if k else "VUŞŞ!", Color(1, 0.8, 0.2) if k else Color(0.6, 0.6, 0.7))
	ses_cal("basari" if k else "hata")
	_bitis_bekle = 1.6


## Kapat düğmesi: geri çekilmek baskını kaybetmektir.
func teslim() -> void:
	_bitir(false, "Geri çekildin")


## Görev raporu için dövüş derecesi.
func rapor() -> Dictionary:
	var derece := "D"
	if kazandi:
		var p := moral / 100.0 * 0.5 + float(hamle) / HAMLE * 0.5
		derece = "A" if p >= 0.6 else ("B" if p >= 0.35 else "C")
	return {"tur": "Baskın", "derece": derece, "ayrinti": "en iyi kombo x%d, %d özel taş" % [en_iyi_kombo, ozel_sayisi]}


## Test/önizleme botu: en çok taş eşleştiren takası yapar.
func bot_hamle() -> void:
	if asama != "bekle" or bitti:
		return
	if tayfa >= 100.0:
		salvo()
		return
	var t := olasi_takas()
	if not t.is_empty():
		takas(t[0], t[1])


# --- Akış -------------------------------------------------------------------------

func _process(delta: float) -> void:
	super._process(delta)
	_zaman += delta
	_salvo_parilti = maxf(0.0, _salvo_parilti - delta)
	var hareket_var := false
	for i in ofs.size():
		if ofs[i] > 0.0:
			ofs[i] = maxf(0.0, ofs[i] - delta * 11.0)
			hareket_var = true
	for i in range(_solan.size() - 1, -1, -1):
		_solan[i].yas += delta
		if _solan[i].yas > 0.25:
			_solan.remove_at(i)
	if _bitis_bekle >= 0.0:
		_bitis_bekle -= delta
		if _bitis_bekle < 0.0:
			katki.emit("duello", 1.0 if kazandi else -1.0)
		return
	match asama:
		"takas":
			_takas_t += delta / 0.14
			if _takas_t >= 1.0:
				_takas_bitti()
		"dusus":
			if not hareket_var:
				_coz_adim()
		"bekle":
			if visible:
				_bos += delta
				if _bos > 6.0 and _ipucu.is_empty():
					_ipucu = olasi_takas()


# --- Çizim ---------------------------------------------------------------------------

func _merkez(i: int) -> Vector2:
	return TAHTA + (Vector2(i % S, i / S) + Vector2(0.5, 0.5)) * HC


func _cizim_yeri(i: int) -> Vector2:
	var p := TAHTA + Vector2(i % S, float(i / S) - ofs[i]) * HC
	if asama == "takas" and (i == _takas_a or i == _takas_b):
		var diger := _takas_b if i == _takas_a else _takas_a
		var hedef := TAHTA + Vector2(diger % S, diger / S) * HC
		var t := clampf(_takas_t, 0.0, 1.0)
		if _takas_geri:
			t = sin(t * PI) * 0.45   # geçersiz: gidip geri döner
			return p.lerp(hedef, t)
		# Takas zaten yapıldı: taş eski yerinden yeni yerine kayar
		return hedef.lerp(p, t)
	return p


func _tas_ciz(i: int) -> void:
	var t := tur[i]
	if t < 0:
		return
	var k := _cizim_yeri(i)
	if k.y < TAHTA.y - HC * 0.4:
		return
	var r := Rect2(k, Vector2(HC, HC))
	var m := r.get_center()
	match t:
		ENKAZ:
			_enkaz_ciz(r)
		ZIRH:
			_zirh_ciz(r, dayan[i])
		KURE:
			_kure_ciz(m)
		_:
			var vurgu := i == _secili or _ipucu.has(i)
			if vurgu:
				var a := 0.5 + 0.4 * sin(_zaman * 8.0)
				draw_rect(r.grow(-1), Color(1, 1, 0.7, a * (0.6 if i == _secili else 0.4)))
			tas_ciz(r.grow(-4), TASLAR[t][0], TASLAR[t][1])
			_ozel_ciz(m, ozel[i])
	if kilit[i] == 1:
		var c := Color(0.75, 0.75, 0.8)
		draw_line(r.position + Vector2(6, 6), r.end - Vector2(6, 6), c, 4.0)
		draw_line(Vector2(r.end.x - 6, r.position.y + 6), Vector2(r.position.x + 6, r.end.y - 6), c, 4.0)
		draw_circle(m, 9, Color(0.45, 0.45, 0.5))
		draw_arc(m + Vector2(0, -7), 6, PI, TAU, 8, c, 3.0)
	if sayac[i] > 0:
		var nabiz := 1.0 + 0.12 * sin(_zaman * (6.0 + 6.0 / sayac[i]))
		draw_circle(m + Vector2(14, -14), 12 * nabiz, Color(0.85, 0.15, 0.1))
		draw_arc(m + Vector2(14, -14), 12 * nabiz, 0, TAU, 16, Color(1, 0.9, 0.6), 2.0)
		metin_ortala(Rect2(m + Vector2(2, -26), Vector2(24, 24)), str(sayac[i]), 16, Color(1, 1, 1))


func _ozel_ciz(m: Vector2, o: int) -> void:
	var beyaz := Color(1, 1, 1, 0.9)
	match o:
		YATAY:
			for dy in [-7, 0, 7]:
				draw_line(m + Vector2(-18, dy), m + Vector2(18, dy), beyaz, 3.0)
		DIKEY:
			for dx in [-7, 0, 7]:
				draw_line(m + Vector2(dx, -18), m + Vector2(dx, 18), beyaz, 3.0)
		BOMBA:
			var a := 0.6 + 0.4 * sin(_zaman * 7.0)
			draw_circle(m, 13, Color(0.1, 0.08, 0.08, 0.85))
			draw_arc(m, 15, 0, TAU, 20, Color(1, 0.85, 0.3, a), 3.0)
			draw_line(m + Vector2(6, -10), m + Vector2(12, -18), Color(0.9, 0.8, 0.5), 2.0)
			draw_circle(m + Vector2(12, -18), 3.0 + a * 2.0, Color(1, 0.6, 0.2))
		MARTI:
			var kanat := 4.0 * sin(_zaman * 10.0)
			draw_polyline(PackedVector2Array([m + Vector2(-16, -2 - kanat), m + Vector2(-7, 4), m + Vector2(0, -2), m + Vector2(7, 4), m + Vector2(16, -2 - kanat)]), Color(0.1, 0.1, 0.15), 6.0)
			draw_polyline(PackedVector2Array([m + Vector2(-16, -2 - kanat), m + Vector2(-7, 4), m + Vector2(0, -2), m + Vector2(7, 4), m + Vector2(16, -2 - kanat)]), Color(1, 1, 1), 3.0)


func _kure_ciz(m: Vector2) -> void:
	var renkler := [Color(0.95, 0.3, 0.3), Color(0.3, 0.6, 1.0), Color(0.4, 0.85, 0.4), Color(1, 0.85, 0.25), Color(1, 0.5, 0.8)]
	draw_circle(m + Vector2(2, 3), 22, Color(0, 0, 0, 0.3))
	for k in 5:
		var a := _zaman * 2.0 + k * TAU / 5.0
		draw_arc(m, 19, a, a + TAU / 5.0 + 0.05, 8, renkler[k], 8.0)
	draw_circle(m, 13, Color(0.15, 0.1, 0.25))
	draw_circle(m + Vector2(-4, -4), 5, Color(1, 1, 1, 0.8))


func _enkaz_ciz(r: Rect2) -> void:
	var ic := r.grow(-3)
	draw_rect(ic, Color(0.42, 0.27, 0.14))
	for k in 3:
		var y := ic.position.y + 4 + k * ic.size.y / 3.0
		draw_rect(Rect2(ic.position.x + 2, y, ic.size.x - 4, ic.size.y / 3.0 - 4), Color(0.55, 0.36, 0.19))
		draw_circle(Vector2(ic.position.x + 7, y + 6), 2, Color(0.25, 0.25, 0.28))
		draw_circle(Vector2(ic.end.x - 7, y + 6), 2, Color(0.25, 0.25, 0.28))
	draw_line(ic.position + Vector2(4, ic.size.y * 0.3), ic.end - Vector2(6, ic.size.y * 0.2), Color(0.2, 0.12, 0.06), 3.0)


func _zirh_ciz(r: Rect2, can: int) -> void:
	var ic := r.grow(-3)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.55, 0.58, 0.64) if can >= 2 else Color(0.45, 0.47, 0.52)
	sb.border_color = Color(0.82, 0.85, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	draw_style_box(sb, ic)
	for p in [Vector2(7, 7), Vector2(ic.size.x - 7, 7), Vector2(7, ic.size.y - 7), ic.size - Vector2(7, 7)]:
		draw_circle(ic.position + p, 3, Color(0.85, 0.88, 0.92))
	if can < 2:
		draw_polyline(PackedVector2Array([ic.position + Vector2(10, 8), ic.position + Vector2(22, 22), ic.position + Vector2(18, 32), ic.position + Vector2(34, 42)]), Color(0.15, 0.15, 0.18), 2.5)


func _cubuk_dikey(r: Rect2, oran: float, renk: Color) -> void:
	draw_rect(r, Color(0, 0, 0, 0.5))
	var h := r.size.y * clampf(oran, 0.0, 1.0)
	draw_rect(Rect2(r.position.x, r.end.y - h, r.size.x, h), renk)
	draw_rect(r, Color(1, 1, 1, 0.25), false, 1.0)


func ciz() -> void:
	# Arkadaki savaş rehberi görünmesin: gövde alanı tam opak
	draw_rect(Rect2(6, 62, size.x - 6, size.y - 100), Color(AHSAP, 1.0))
	# Düşman başlığı: can, zırh ve saldırı sayacı
	metin(Vector2(20, 84), rakip_ad, 18, Color(1, 0.7, 0.6))
	var cr := Rect2(170, 68, 230, 16)
	draw_rect(cr, Color(0, 0, 0, 0.5))
	draw_rect(Rect2(cr.position, Vector2(cr.size.x * dusman_can / dusman_can_max, cr.size.y)), Color(0.9, 0.35, 0.3))
	metin(cr.position + Vector2(cr.size.x - 34, 14), str(int(ceil(dusman_can))), 14)
	if dusman_zirh_max > 0.0:
		var zr := Rect2(170, 88, 230, 8)
		draw_rect(zr, Color(0, 0, 0, 0.5))
		draw_rect(Rect2(zr.position, Vector2(zr.size.x * dusman_zirh / dusman_zirh_max, zr.size.y)), Color(0.75, 0.8, 0.88))
	var sm := Vector2(440, 82)
	draw_circle(sm, 19, Color(0.35, 0.1, 0.08))
	draw_arc(sm, 19, -PI / 2.0, -PI / 2.0 + TAU * float(dusman_sayac) / DUSMAN_SURE, 20, Color(1, 0.5, 0.35), 3.0)
	metin_ortala(Rect2(sm - Vector2(19, 19), Vector2(38, 38)), str(dusman_sayac), 18, YAZI)
	# Tahta
	var alan := Rect2(TAHTA, Vector2(S * HC, S * HC))
	draw_rect(alan.grow(5), Color(0.45, 0.3, 0.16))
	draw_rect(alan, Color(0.2, 0.14, 0.09))
	for y in S:
		for x in S:
			if (x + y) % 2 == 0:
				draw_rect(Rect2(TAHTA + Vector2(x, y) * HC, Vector2(HC, HC)), Color(1, 1, 1, 0.04))
	for i in S * S:
		_tas_ciz(i)
	for s in _solan:
		var o: float = 1.0 - s.yas / 0.25
		var boy := HC * (0.4 + 0.6 * o)
		var r := Rect2(s.p - Vector2(boy, boy) / 2.0, Vector2(boy, boy))
		if s.t <= 4:
			tas_ciz(r, TASLAR[s.t][0], TASLAR[s.t][1], o)
		draw_rect(r, Color(1, 1, 0.9, 0.5 * o))
	if _salvo_parilti > 0.0:
		draw_rect(alan, Color(1, 0.7, 0.3, _salvo_parilti * 0.5))
	# Sağ sütun
	var sx := 466.0
	metin(Vector2(sx, 136), "Hamle", 16, SOLUK)
	metin(Vector2(sx, 166), str(hamle), 28, Color(1, 0.88, 0.45) if hamle > 5 else Color(1, 0.45, 0.35))
	metin(Vector2(sx - 2, 204), "Moral", 14, SOLUK)
	metin(Vector2(sx + 44, 204), "Tayfa", 14, SOLUK)
	_cubuk_dikey(Rect2(sx + 6, 212, 26, 160), moral / 100.0, Color(0.5, 0.85, 0.45))
	_cubuk_dikey(Rect2(sx + 50, 212, 26, 160), tayfa / 100.0, Color(1, 0.8, 0.3))
	var br := Rect2(sx - 4, 386, 88, 64)
	var hazir := tayfa >= 100.0 and asama == "bekle"
	if hazir:
		draw_rect(br.grow(4), Color(1, 0.8, 0.3, 0.3 + 0.3 * sin(_zaman * 6.0)))
	tus_ciz(br, "", hazir)
	tus_ekle(br, "salvo")
	metin_ortala(Rect2(br.position + Vector2(0, -10), br.size), "Salvo", 18, YAZI if hazir else Color(0.6, 0.55, 0.5))
	metin_ortala(Rect2(br.position + Vector2(0, 14), br.size), "tayfa", 13, SOLUK)
	metin(Vector2(sx - 4, 480), "Kombo x" + str(en_iyi_kombo), 15, SOLUK)
	metin(Vector2(sx - 4, 502), "Özel " + str(ozel_sayisi), 15, SOLUK)
	metin(Vector2(sx - 4, 524), "Enkaz " + str(enkaz_baslangic), 15, SOLUK)
	# Rehber
	var y := TAHTA.y + S * HC + 30
	metin(Vector2(20, y), "4'lü: çizgili  ·  L/T: bomba  ·  2x2: martı  ·  5'li: küre", 16, YAZI)
	if dostane:
		metin(Vector2(20, y + 24), "Dostane oyun: rakibin canını bitir, ödülü kap!", 15, SOLUK)
		metin(Vector2(20, y + 46), "Özel taş yap: tayfa göstergesi dolunca Salvo!", 15, SOLUK)
		return
	metin(Vector2(20, y + 24), "Enkaz gövde hasarından gelir, sadece özel taşlar kırar.", 15, SOLUK)
	metin(Vector2(20, y + 46), "Zırh plakası: yanında eşleştir. Kırmızı bomba: sayaç bitmeden kır!", 15, SOLUK)
	metin(Vector2(20, y + 68), "Düşman sayacı sıfırlanınca saldırır (üstteki halka).", 15, SOLUK)
