extends RefCounted
## G19 — GEMİ İÇİ YOL BULMA (30 Kasım öğleden sonra geri bildirimi: "oyuncu ve mürettebat geminin içinde yürüyebilsin").
## Gemi koordinatı (u: kıçtan pruvaya 0..L, v: iskele -W/2 .. sancak +W/2) küçük bir ızgaraya bölünür (hücre 20 birim →
## kalyonda bile ~51x17 hücre). Her kat (0 üst güverte, 1 alt kat) için ayrı AStarGrid2D bir kez kurulur; yol yalnız
## yeni hedefte hesaplanır (telefon dostu). Engeller: direk, top, dümen, sandık, hazine, kafes, yatak, masa, fıçı ve alt
## kattaki bölme duvarları (ortada kapı aralığı). İki katı merdiven (ambar kapağı) bağlar; iki katta da aynı uv'dedir.

const C := 20.0   # hücre boyu (gemi birimi)

var L := 680.0
var W := 240.0
var yari: Callable          # u → güvertenin o noktadaki yarı genişliği
var merdiven := Vector2.ZERO
var izgara: Array = []      # [AStarGrid2D üst, AStarGrid2D alt]
var engeller: Array = [[], []]   # her kat: [{"m": Vector2, "r": float}]
var duvarlar: Array = [[], []]   # her kat: [{"u": float, "kapi": float}] (u'da enine duvar, |v| < kapi açık)
var sutun := 0
var satir := 0


func kur(uzunluk: float, genislik: float, yari_f: Callable, engel_ust: Array, engel_alt: Array, duvar_alt: Array, merdiven_uv: Vector2) -> void:
	L = uzunluk
	W = genislik
	yari = yari_f
	merdiven = merdiven_uv
	engeller = [engel_ust, engel_alt]
	duvarlar = [[], duvar_alt]
	sutun = int(ceil(L / C))
	satir = int(ceil(W / C))
	izgara.clear()
	for kat in 2:
		var a := AStarGrid2D.new()
		a.region = Rect2i(0, 0, sutun, satir)
		a.cell_size = Vector2.ONE
		a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		a.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		a.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		a.update()
		for x in sutun:
			for y in satir:
				a.set_point_solid(Vector2i(x, y), not _bos_mu(kat, merkez(Vector2i(x, y))))
		# merdiven iki katta da açık
		a.set_point_solid(hucre(merdiven), false)
		izgara.append(a)


func hucre(uv: Vector2) -> Vector2i:
	return Vector2i(clampi(int(uv.x / C), 0, sutun - 1), clampi(int((uv.y + W * 0.5) / C), 0, satir - 1))


func merkez(h: Vector2i) -> Vector2:
	return Vector2((h.x + 0.5) * C, -W * 0.5 + (h.y + 0.5) * C)


func _bos_mu(kat: int, uv: Vector2) -> bool:
	if uv.x < C * 0.5 or uv.x > L - C * 0.5:
		return false
	if absf(uv.y) > float(yari.call(uv.x)) - 14.0:
		return false
	for e in engeller[kat]:
		if uv.distance_to(e.m) < float(e.r):
			return false
	for d in duvarlar[kat]:
		if absf(uv.x - float(d.u)) < C * 0.6 and absf(uv.y) > float(d.kapi):
			return false
	return true


## Hücre yürünebilir mi (ızgarada).
func gecilir(kat: int, uv: Vector2) -> bool:
	if izgara.is_empty():
		return false
	var h := hucre(uv)
	return not (izgara[kat] as AStarGrid2D).is_point_solid(h)


## Ulaşılamaz (engel/küpeşte dışı) hedef için en yakın yürünebilir hücre (genişleyen halka araması).
func en_yakin(kat: int, h: Vector2i) -> Vector2i:
	var a: AStarGrid2D = izgara[kat]
	if a.is_in_boundsv(h) and not a.is_point_solid(h):
		return h
	for r in range(1, maxi(sutun, satir)):
		var en := Vector2i(-1, -1)
		var en_d := INF
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var q := h + Vector2i(dx, dy)
				if a.is_in_boundsv(q) and not a.is_point_solid(q):
					var d := Vector2(dx, dy).length()
					if d < en_d:
						en_d = d
						en = q
		if en.x >= 0:
			return en
	return h


## a → b yolu (uv noktaları). Hedef engeldeyse en yakın yürünebilir hücreye gider. Boş dizi = zaten orada.
func yol(kat: int, a: Vector2, b: Vector2) -> PackedVector2Array:
	var g: AStarGrid2D = izgara[kat]
	var ha := en_yakin(kat, hucre(a))
	var hb_ham := hucre(b)
	var hb := en_yakin(kat, hb_ham)
	var sonuc := PackedVector2Array()
	if ha == hb:
		sonuc.append(b if hb == hb_ham and _bos_mu(kat, b) else merkez(hb))
		return sonuc
	var ids := g.get_id_path(ha, hb)
	for i in range(1, ids.size()):
		sonuc.append(merkez(ids[i]))
	if sonuc.size() > 0 and hb == hb_ham and _bos_mu(kat, b):
		sonuc[sonuc.size() - 1] = b
	return sonuc


## Yol uzunluğu (gemi birimi) — denemeler için.
static func uzunluk(bas: Vector2, y: PackedVector2Array) -> float:
	var t := 0.0
	var p := bas
	for q in y:
		t += p.distance_to(q)
		p = q
	return t


## Yol bir engelin içinden geçiyor mu (her parça 5 birimde örneklenir) — denemeler için.
func engelden_geciyor_mu(kat: int, bas: Vector2, y: PackedVector2Array) -> bool:
	var p := bas
	for q in y:
		var n := int(ceil(p.distance_to(q) / 5.0))
		for i in range(1, n + 1):
			var s := p.lerp(q, float(i) / n)
			for e in engeller[kat]:
				if s.distance_to(e.m) < float(e.r) - 6.0:
					return true
		p = q
	return false
