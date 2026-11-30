extends RefCounted
## MATCH-3 MOTORU (Match3Engine) — saf mantık, çizim yok; birim denemeleri --deneme'de.
## 8x8 tahta, 5 renk (Kırmızı, Mavi, Yeşil, Sarı, Mor), 3 özel taş:
##   4'lü sıra → Çizgili Taş (yatay 4 → satır, dikey 4 → sütun), L/T → Barut Fıçısı (3x3), 5'li → Lanetli Pusula (renksiz).
## Akış: takas(a, b) → geçerliyse adim() her çağrıda bir kademe çözer (eşleş → patlat → yerçekimi → doldur) ve
## olayları döndürür; null dönünce tahta durulmuştur. Görsel katman (savas_yoneticisi) kademeler arasında bekleyip canlandırır.

const S := 8
const N := 64
const RENK := 5
const KIRMIZI := 0
const MAVI := 1
const YESIL := 2
const SARI := 3
const MOR := 4
const PUSULA_RENK := 9      # Lanetli Pusula renksizdir, hiçbir şeyle eşleşmez
const OZ_YOK := 0
const OZ_YATAY := 1         # satırı temizler
const OZ_DIKEY := 2         # sütunu temizler
const OZ_VARIL := 3         # 3x3 patlar
const OZ_PUSULA := 4        # bir rengin tamamı

var renk := PackedInt32Array()     # -1 boş
var ozel := PackedInt32Array()
var kilit := PackedInt32Array()    # 1 = zincirli (takas edilemez)
## G8: mürekkepli taş — rengi gizlenir ("?"), takas edilebilir; komşusunda eşleşme olunca 1 azalır, 0'da temizlenir.
var murekkep := PackedInt32Array()
var murekkep_sure := PackedFloat32Array()   # kalan saniye (zamanla da kendiliğinden kurur)
const MUREKKEP_SURE := 7.0
var rng := RandomNumberGenerator.new()
var kademe := 0                    # mevcut çözümdeki kademe (1'den başlar)
var _oncelik: Array = []           # son takasın hücreleri: özel taş buraya doğar
var _pusula_bekleyen: Array = []   # [pusula_hucresi, hedef_hucre] takasla tetiklenen pusula
var karistirma_sayisi := 0


func kur(tohum := -1) -> void:
	if tohum >= 0:
		rng.seed = tohum
	else:
		rng.randomize()
	renk.resize(N)
	ozel.resize(N)
	kilit.resize(N)
	_murekkep_sifirla()
	for i in N:
		ozel[i] = OZ_YOK
		kilit[i] = 0
		renk[i] = -1
	for i in N:
		renk[i] = _uygun_renk(i % S, i / S)
	if olasi_hamleler().is_empty():
		karistir()


## Başlangıçta 3'lü oluşturmayan rastgele renk.
func _uygun_renk(x: int, y: int) -> int:
	for _d in 20:
		var r := rng.randi_range(0, RENK - 1)
		if x >= 2 and renk[y * S + x - 1] == r and renk[y * S + x - 2] == r:
			continue
		if y >= 2 and renk[(y - 1) * S + x] == r and renk[(y - 2) * S + x] == r:
			continue
		return r
	return rng.randi_range(0, RENK - 1)


static func komsu_mu(a: int, b: int) -> bool:
	if a < 0 or b < 0 or a >= N or b >= N:
		return false
	var ax := a % S
	var bx := b % S
	return (absi(ax - bx) == 1 and a / S == b / S) or (ax == bx and absi(a / S - b / S) == 1)


func _degistir(a: int, b: int) -> void:
	var r := renk[a]
	renk[a] = renk[b]
	renk[b] = r
	var o := ozel[a]
	ozel[a] = ozel[b]
	ozel[b] = o
	var k := kilit[a]
	kilit[a] = kilit[b]
	kilit[b] = k
	var m := murekkep[a]
	murekkep[a] = murekkep[b]
	murekkep[b] = m
	var ms := murekkep_sure[a]
	murekkep_sure[a] = murekkep_sure[b]
	murekkep_sure[b] = ms


func _murekkep_sifirla() -> void:
	murekkep.resize(N)
	murekkep_sure.resize(N)
	for i in N:
		murekkep[i] = 0
		murekkep_sure[i] = 0.0


## G8 sabotajı: kilitsiz, sıradan n taşın rengini mürekkeple gizler (tahta kararmaz, taşlar görünür kalır).
func murekkeple(n: int) -> Array:
	var aday: Array = []
	for i in N:
		if murekkep[i] == 0 and kilit[i] == 0 and renk[i] >= 0 and renk[i] < RENK and ozel[i] == OZ_YOK:
			aday.append(i)
	var sonuc: Array = []
	for _k in n:
		if aday.is_empty():
			break
		var j := rng.randi_range(0, aday.size() - 1)
		murekkep[aday[j]] = 2
		murekkep_sure[aday[j]] = MUREKKEP_SURE
		sonuc.append(aday[j])
		aday.remove_at(j)
	return sonuc


## Mürekkep zamanla kurur. Temizlenen hücreleri döndürür.
func murekkep_zaman(delta: float) -> Array:
	var biten: Array = []
	for i in N:
		if murekkep[i] > 0:
			murekkep_sure[i] -= delta
			if murekkep_sure[i] <= 0.0:
				murekkep[i] = 0
				biten.append(i)
	return biten


func murekkepli_sayisi() -> int:
	var n := 0
	for i in N:
		if murekkep[i] > 0:
			n += 1
	return n


## Mürekkepli hücreler (AI bunları göremez: rengini bilmeden hamle seçemez).
func murekkepli_hucreler() -> Dictionary:
	var g := {}
	for i in N:
		if murekkep[i] > 0:
			g[i] = true
	return g


func takas_edilebilir(i: int) -> bool:
	return i >= 0 and i < N and renk[i] >= 0 and kilit[i] == 0


## Takas dener. Eşleşme oluşturmuyorsa (ve pusula yoksa) geri alır ve false döner.
func takas(a: int, b: int) -> bool:
	if not komsu_mu(a, b) or not takas_edilebilir(a) or not takas_edilebilir(b):
		return false
	kademe = 0
	_pusula_bekleyen = []
	if ozel[a] == OZ_PUSULA or ozel[b] == OZ_PUSULA:
		_degistir(a, b)
		# pusula b'ye geçti (a'dan geldiyse) — hedef diğer hücre
		var p := b if ozel[b] == OZ_PUSULA else a
		var h := a if p == b else b
		_pusula_bekleyen = [p, h]
		_oncelik = [a, b]
		return true
	_degistir(a, b)
	if _hucrede_eslesme(a) or _hucrede_eslesme(b):
		_oncelik = [a, b]
		return true
	_degistir(a, b)
	return false


## Bu hücre şu an 3'lü bir sıranın parçası mı?
func _hucrede_eslesme(i: int) -> bool:
	var r := renk[i]
	if r < 0 or r >= RENK:
		return false
	return _sira_uzunlugu(i, 1, 0) >= 3 or _sira_uzunlugu(i, 0, 1) >= 3


func _sira_uzunlugu(i: int, dx: int, dy: int) -> int:
	var r := renk[i]
	var x := i % S
	var y := i / S
	var n := 1
	var cx := x + dx
	var cy := y + dy
	while cx < S and cy < S and renk[cy * S + cx] == r:
		n += 1
		cx += dx
		cy += dy
	cx = x - dx
	cy = y - dy
	while cx >= 0 and cy >= 0 and renk[cy * S + cx] == r:
		n += 1
		cx -= dx
		cy -= dy
	return n


## Tüm eşleşme grupları: [{hucreler: [...], renk, yatay: en uzun yatay, dikey: en uzun dikey, kesisim: hücre|-1}]
func eslesmeler() -> Array:
	var yatay_isaret := PackedInt32Array()   # hücrenin içinde olduğu yatay sıra uzunluğu (0 yok)
	var dikey_isaret := PackedInt32Array()
	yatay_isaret.resize(N)
	dikey_isaret.resize(N)
	for y in S:
		var x := 0
		while x < S:
			var r := renk[y * S + x]
			var son := x
			while son + 1 < S and r >= 0 and r < RENK and renk[y * S + son + 1] == r:
				son += 1
			var uz := son - x + 1
			if r >= 0 and r < RENK and uz >= 3:
				for k in range(x, son + 1):
					yatay_isaret[y * S + k] = uz
			x = son + 1
	for x in S:
		var y := 0
		while y < S:
			var r := renk[y * S + x]
			var son := y
			while son + 1 < S and r >= 0 and r < RENK and renk[(son + 1) * S + x] == r:
				son += 1
			var uz := son - y + 1
			if r >= 0 and r < RENK and uz >= 3:
				for k in range(y, son + 1):
					dikey_isaret[k * S + x] = uz
			y = son + 1
	# Aynı renkte birbirine değen işaretli hücreleri grupla (L/T ve paralel sıralar birleşir)
	var grup_no := PackedInt32Array()
	grup_no.resize(N)
	grup_no.fill(-1)
	var gruplar: Array = []
	for i in N:
		if grup_no[i] >= 0 or (yatay_isaret[i] == 0 and dikey_isaret[i] == 0):
			continue
		var g := {"hucreler": [], "renk": renk[i], "yatay": 0, "dikey": 0, "kesisim": -1}
		var yigin := [i]
		grup_no[i] = gruplar.size()
		while not yigin.is_empty():
			var c: int = yigin.pop_back()
			g.hucreler.append(c)
			g.yatay = maxi(g.yatay, yatay_isaret[c])
			g.dikey = maxi(g.dikey, dikey_isaret[c])
			if yatay_isaret[c] > 0 and dikey_isaret[c] > 0:
				g.kesisim = c
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = c % S + d.x
				var ny: int = c / S + d.y
				if nx < 0 or ny < 0 or nx >= S or ny >= S:
					continue
				var n := ny * S + nx
				if grup_no[n] < 0 and renk[n] == g.renk and (yatay_isaret[n] > 0 or dikey_isaret[n] > 0):
					# yalnızca aynı sıra boyunca ya da kesişimle bağlı olanlar
					if (d.y == 0 and yatay_isaret[c] > 0 and yatay_isaret[n] > 0) or (d.x == 0 and dikey_isaret[c] > 0 and dikey_isaret[n] > 0):
						grup_no[n] = gruplar.size()
						yigin.append(n)
		gruplar.append(g)
	return gruplar


## Grubun oluşturacağı özel taş: [hücre, tür] ya da [].
func ozel_karari(g: Dictionary) -> Array:
	var tur := OZ_YOK
	if g.yatay >= 5 or g.dikey >= 5:
		tur = OZ_PUSULA
	elif g.yatay >= 3 and g.dikey >= 3:
		tur = OZ_VARIL
	elif g.yatay == 4:
		tur = OZ_YATAY
	elif g.dikey == 4:
		tur = OZ_DIKEY
	if tur == OZ_YOK:
		return []
	var yer := -1
	for o in _oncelik:
		if g.hucreler.has(o):
			yer = o
	if yer < 0:
		yer = g.kesisim if tur == OZ_VARIL and g.kesisim >= 0 else _orta(g.hucreler)
	return [yer, tur]


func _orta(h: Array) -> int:
	var t := Vector2.ZERO
	for c in h:
		t += Vector2(c % S, c / S)
	t /= h.size()
	var en := h[0] as int
	var ed := INF
	for c in h:
		var d := Vector2(c % S, c / S).distance_squared_to(t)
		if d < ed:
			ed = d
			en = c
	return en


## Bir kademe çözer. Olay: {kademe, sayim: [5 renk], hucreler: [[i, renk, ozel]], olusan: [[i, tur]],
## patlayan: [[i, tur]], kilit_kirilan: [i], dusme: PackedFloat32Array (hücre başına düşülen kare), pusula: bool}
## Tahta durulduysa null.
func adim() -> Variant:
	var sil := {}             # hücre -> true
	var yeni_ozel: Array = []  # [hücre, tür, renk]
	var pusula_oldu := false
	if not _pusula_bekleyen.is_empty():
		var p: int = _pusula_bekleyen[0]
		var h: int = _pusula_bekleyen[1]
		_pusula_bekleyen = []
		pusula_oldu = true
		sil[p] = true
		if ozel[h] == OZ_PUSULA:
			for i in N:
				if renk[i] >= 0:
					sil[i] = true
		else:
			var hedef := renk[h]
			for i in N:
				if renk[i] == hedef:
					sil[i] = true
	else:
		var gruplar := eslesmeler()
		if gruplar.is_empty():
			_oncelik = []
			return null
		for g in gruplar:
			for c in g.hucreler:
				sil[c] = true
			var oz := ozel_karari(g)
			if not oz.is_empty():
				yeni_ozel.append([oz[0], oz[1], g.renk])
	kademe += 1
	var olay := _patlat(sil, yeni_ozel)
	olay.pusula = pusula_oldu
	olay.dusme = _yercekimi()
	_oncelik = []
	return olay


## Silinecek hücreleri özel taş zincirleriyle genişletir, sayar ve boşaltır.
func _patlat(sil: Dictionary, yeni_ozel: Array) -> Dictionary:
	var olay := {"kademe": kademe, "sayim": [0, 0, 0, 0, 0], "hucreler": [], "olusan": [], "patlayan": [], "kilit_kirilan": []}
	var dogum := {}
	for y in yeni_ozel:
		dogum[y[0]] = y
	# Zincirleme özel taşlar
	var kuyruk: Array = sil.keys()
	var islenen := {}
	while not kuyruk.is_empty():
		var i: int = kuyruk.pop_back()
		if islenen.has(i):
			continue
		islenen[i] = true
		var o := ozel[i]
		if o == OZ_YOK:
			continue
		olay.patlayan.append([i, o])
		for c in ozel_alan(i, o):
			if not sil.has(c):
				sil[c] = true
				kuyruk.append(c)
	# G8: patlayan hücrenin komşusundaki mürekkep 1 azalır (1-2 eşleşmeyle temizlenir)
	var azalan := {}
	for i in sil:
		for c in [i - S, i + S, i - 1 if i % S > 0 else -1, i + 1 if i % S < S - 1 else -1]:
			if c >= 0 and c < N and murekkep[c] > 0 and not sil.has(c):
				azalan[c] = true
	for c in azalan:
		murekkep[c] -= 1
		if murekkep[c] <= 0:
			murekkep[c] = 0
			murekkep_sure[c] = 0.0
	for i in sil:
		if renk[i] < 0:
			continue
		murekkep[i] = 0
		murekkep_sure[i] = 0.0
		if kilit[i] == 1:
			kilit[i] = 0
			olay.kilit_kirilan.append(i)
			continue   # zincir kırıldı, taş yerinde kalır
		var r := renk[i]
		olay.hucreler.append([i, r, ozel[i]])
		if r >= 0 and r < RENK:
			olay.sayim[r] += 1
		if dogum.has(i):
			var d: Array = dogum[i]
			renk[i] = PUSULA_RENK if d[1] == OZ_PUSULA else int(d[2])
			ozel[i] = d[1]
			olay.olusan.append([i, d[1]])
		else:
			renk[i] = -1
			ozel[i] = OZ_YOK
	return olay


## Özel taşın patlama alanı.
func ozel_alan(i: int, o: int) -> Array:
	var x := i % S
	var y := i / S
	var a: Array = []
	match o:
		OZ_YATAY:
			for k in S:
				a.append(y * S + k)
		OZ_DIKEY:
			for k in S:
				a.append(k * S + x)
		OZ_VARIL:
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if x + dx >= 0 and x + dx < S and y + dy >= 0 and y + dy < S:
						a.append((y + dy) * S + x + dx)
		OZ_PUSULA:
			# zincirde kendiliğinden patlayan pusula: tahtadaki en çok renk
			var say := [0, 0, 0, 0, 0]
			for k in N:
				if renk[k] >= 0 and renk[k] < RENK:
					say[renk[k]] += 1
			var en := 0
			for r in RENK:
				if say[r] > say[en]:
					en = r
			for k in N:
				if renk[k] == en:
					a.append(k)
	return a


## Taşları aşağı düşürür, üstten yeni taş doldurur. Dönüş: her hücredeki taşın kaç kare düştüğü (canlandırma için).
func _yercekimi() -> PackedFloat32Array:
	var dusme := PackedFloat32Array()
	dusme.resize(N)
	for x in S:
		var yaz := S - 1
		for y in range(S - 1, -1, -1):
			var i := y * S + x
			if renk[i] >= 0:
				if yaz != y:
					var j := yaz * S + x
					renk[j] = renk[i]
					ozel[j] = ozel[i]
					kilit[j] = kilit[i]
					murekkep[j] = murekkep[i]
					murekkep_sure[j] = murekkep_sure[i]
					dusme[j] = float(yaz - y)
					renk[i] = -1
					ozel[i] = OZ_YOK
					kilit[i] = 0
					murekkep[i] = 0
					murekkep_sure[i] = 0.0
				yaz -= 1
		var bos := yaz + 1
		for y in range(yaz, -1, -1):
			var i := y * S + x
			renk[i] = rng.randi_range(0, RENK - 1)
			ozel[i] = OZ_YOK
			kilit[i] = 0
			murekkep[i] = 0
			dusme[i] = float(bos)
	return dusme


## Olası tüm takaslar: [{a, b, puan, renk, buyuk}] — AI ve ipucu için. Tahtayı gerçekten tarar (112 takas).
## gizli: bu hücreler (sis) hesaba katılmaz.
func olasi_hamleler(gizli := {}) -> Array:
	var sonuc: Array = []
	for i in N:
		var x := i % S
		for b in [i + 1, i + S]:
			if (b == i + 1 and x == S - 1) or b >= N:
				continue
			if gizli.has(i) or gizli.has(b):
				continue
			if not takas_edilebilir(i) or not takas_edilebilir(b):
				continue
			var d := hamle_degerlendir(i, b)
			if not d.is_empty():
				sonuc.append(d)
	return sonuc


## Tek takası tahtayı bozmadan değerlendirir. Geçersizse {}.
func hamle_degerlendir(a: int, b: int) -> Dictionary:
	if ozel[a] == OZ_PUSULA or ozel[b] == OZ_PUSULA:
		var diger := b if ozel[a] == OZ_PUSULA else a
		var hedef := renk[diger]
		var adet := 0
		if ozel[diger] == OZ_PUSULA:
			adet = N
		else:
			for k in N:
				if renk[k] == hedef:
					adet += 1
		return {"a": a, "b": b, "puan": adet + 12, "renk": hedef, "buyuk": true, "tur": OZ_PUSULA}
	_degistir(a, b)
	var puan := 0
	var en_renk := -1
	var en_tur := OZ_YOK
	for c in [a, b]:
		var r := renk[c]
		if r < 0 or r >= RENK:
			continue
		var h := _sira_uzunlugu(c, 1, 0)
		var v := _sira_uzunlugu(c, 0, 1)
		if h < 3 and v < 3:
			continue
		var adet := (h if h >= 3 else 0) + (v if v >= 3 else 0)
		puan += adet
		en_renk = r
		var tur := OZ_YOK
		if h >= 5 or v >= 5:
			puan += 10
			tur = OZ_PUSULA
		elif h >= 3 and v >= 3:
			puan += 7
			tur = OZ_VARIL
		elif h == 4 or v == 4:
			puan += 5
			tur = OZ_YATAY if h == 4 else OZ_DIKEY
		if tur > en_tur:
			en_tur = tur
		# sıranın içinde yakalanan özel taşlar
		for d in [[1, 0, h], [0, 1, v]]:
			if int(d[2]) < 3:
				continue
			for k in range(-4, 5):
				var nx: int = c % S + int(d[0]) * k
				var ny: int = c / S + int(d[1]) * k
				if nx < 0 or ny < 0 or nx >= S or ny >= S:
					continue
				var n := ny * S + nx
				if renk[n] == r and ozel[n] != OZ_YOK and n != c:
					puan += 4
	_degistir(a, b)
	if puan <= 0:
		return {}
	return {"a": a, "b": b, "puan": puan, "renk": en_renk, "buyuk": en_tur != OZ_YOK, "tur": en_tur}


## Hamle kalmadıysa kilitsiz taşları karıştırır (özel taşlar korunur). Eşleşmesiz ve hamleli bir dizilim arar.
func karistir() -> void:
	karistirma_sayisi += 1
	var serbest: Array = []
	for i in N:
		if kilit[i] == 0 and ozel[i] == OZ_YOK and renk[i] >= 0:
			serbest.append(i)
	for _deneme in 40:
		var renkler: Array = []
		for i in serbest:
			renkler.append(renk[i])
		for k in range(renkler.size() - 1, 0, -1):
			var j := rng.randi_range(0, k)
			var t = renkler[k]
			renkler[k] = renkler[j]
			renkler[j] = t
		for k in serbest.size():
			renk[serbest[k]] = renkler[k]
		if eslesmeler().is_empty() and not olasi_hamleler().is_empty():
			return
	# Son çare: serbest hücrelere eşleşmesiz yeni renkler
	for _d in 20:
		for i in serbest:
			renk[i] = -1
		for i in serbest:
			renk[i] = _uygun_renk(i % S, i / S)
		if eslesmeler().is_empty() and not olasi_hamleler().is_empty():
			return


## Rakibin sabotajı: kilitsiz, sıradan rastgele n taşı zincirler. Kilitlenen hücreleri döndürür.
func kilitle(n: int) -> Array:
	var aday: Array = []
	for i in N:
		if kilit[i] == 0 and renk[i] >= 0 and ozel[i] != OZ_PUSULA:
			aday.append(i)
	var sonuc: Array = []
	for _k in n:
		if aday.is_empty():
			break
		var j := rng.randi_range(0, aday.size() - 1)
		kilit[aday[j]] = 1
		sonuc.append(aday[j])
		aday.remove_at(j)
	return sonuc


## Denemeler için: tahtayı satır satır verilen renklerle kurar (8 karakterlik dizeler, '.' rastgele değil 0).
func dizilim_kur(satirlar: Array) -> void:
	renk.resize(N)
	ozel.resize(N)
	kilit.resize(N)
	_murekkep_sifirla()
	for y in S:
		var s: String = satirlar[y]
		for x in S:
			var i := y * S + x
			ozel[i] = OZ_YOK
			kilit[i] = 0
			renk[i] = int(s[x])


## G20 Gülle Yağmuru: kilitsiz, sıradan rastgele n taş patlar, yerlerine yukarıdan yenileri düşer.
## Olay adim() biçimindedir (dusme dahil) ama sayım YETENEK SAHİBİNE yazılmaz (rakibin taşları yanar).
func rastgele_patlat(n: int) -> Dictionary:
	var aday: Array = []
	for i in N:
		if renk[i] >= 0 and renk[i] < RENK and kilit[i] == 0 and ozel[i] == OZ_YOK:
			aday.append(i)
	var sil := {}
	for _k in n:
		if aday.is_empty():
			break
		var j := rng.randi_range(0, aday.size() - 1)
		sil[aday[j]] = true
		aday.remove_at(j)
	var olay := _patlat(sil, [])
	olay.pusula = false
	olay.dusme = _yercekimi()
	return olay
