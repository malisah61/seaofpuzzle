extends RefCounted
## HARİTA / ÇİZİM (Map/Renderer) — ortak çizim yardımcıları.
## * Match-3 taşları: Sprite Atölye görseli (varliklar/uretilen/taslar/) > Kenney Puzzle Pack taşı + kod ikonu.
##   Her rengin kendine has bir şekli ve ikonu var (renk körlüğünde de okunur): kılıç, kalkan, iksir, şimşek, kurukafa.
## * İzometrik dönüşümler: iki katmanlı (zemin + nesne) Y-sıralı harita için (aşama C/E).

const V := preload("res://betikler/varlik.gd")
const Cizim_ref := preload("res://betikler/harita/cizim.gd")
const KENNEY := [["Red", "04"], ["Blue", "05"], ["Green", "07"], ["Yellow", "09"], ["Pink", "10"]]
const DOSYA := ["tas_kirmizi", "tas_mavi", "tas_yesil", "tas_sari", "tas_mor"]
const RENKLER := [Color(0.95, 0.28, 0.25), Color(0.28, 0.58, 1.0), Color(0.35, 0.85, 0.4), Color(1.0, 0.84, 0.2), Color(0.75, 0.4, 0.95)]
const ADLAR := ["Kırmızı", "Mavi", "Yeşil", "Sarı", "Mor"]
const ISO_GEN := 128.0
const ISO_YUK := 64.0


static func renk(r: int) -> Color:
	return RENKLER[r] if r >= 0 and r < 5 else Color(1, 0.85, 0.4)


## Tek taş: r renk (0-4, 9 pusula), oz özel tür (0 yok, 1 yatay, 2 dikey, 3 varil, 4 pusula).
static func tas_ciz(ci: CanvasItem, kutu: Rect2, r: int, oz: int, zaman: float, alfa := 1.0) -> void:
	var m := kutu.get_center()
	var b := kutu.size.x
	if oz == 4:
		pusula_ciz(ci, m, b * 0.46, zaman, alfa)
		return
	if oz == 3:
		varil_ciz(ci, m, b * 0.44, r, zaman, alfa)
		return
	if r < 0 or r > 4:
		return
	if _atlas != null and absf(b - ATLAS_BOY) < 0.01:
		# G22: taş + ikonu tek dokudan (atlas) — tahta başına ~200 çizim çağrısı yerine birkaç toplu çağrı
		ci.draw_texture_rect_region(_atlas, Rect2(kutu.position.round(), kutu.size), Rect2(r * (ATLAS_BOY + 4.0) + 2.0, 2.0, ATLAS_BOY, ATLAS_BOY), Color(1, 1, 1, alfa))
	else:
		_tas_taban(ci, kutu, r, alfa)
	if oz == 1 or oz == 2:
		cizgi_ciz(ci, m, b * 0.42, oz == 1, zaman, alfa)


static func _tas_taban(ci: CanvasItem, kutu: Rect2, r: int, alfa: float) -> void:
	var m := kutu.get_center()
	var b := kutu.size.x
	var u: Texture2D = null if r >= _uretilen_tas.size() else _uretilen_tas[r]
	if _uretilen_tas.is_empty():
		for d in DOSYA:
			_uretilen_tas.append(V.uretilen("taslar/%s.png" % d))
		u = _uretilen_tas[r]
	if u != null:
		ci.draw_texture_rect(u, kutu, false, Color(1, 1, 1, alfa))
	else:
		# Kenney'in pembe taşı mora boyanır (mor = hile)
		var ton := Color(0.78, 0.62, 1.0, alfa) if r == 4 else Color(1, 1, 1, alfa)
		ci.draw_texture_rect(V.doku("puzzle/tile%s_%s.png" % KENNEY[r]), kutu, false, ton)
		ikon_ciz(ci, m, b * 0.22, r, alfa)


# --- G22: taş atlası ---------------------------------------------------------------------------
## Savaş tahtasındaki taş boyutu (HC 54 - 6). Atlas bu boyutta, birebir piksel olarak çizilir (ölçekleme yok →
## görüntü aynı). Diğer boyutlar (düşen/solan taş animasyonu, küçük rehber) eski yoldan çizilir.
const ATLAS_BOY := 48.0
static var _atlas: Texture2D = null
static var _uretilen_tas: Array = []


class _AtlasCizer extends Node2D:
	func _draw() -> void:
		for r in 5:
			Cizim_ref._tas_taban(self, Rect2(Vector2(r * (ATLAS_BOY + 4.0) + 2.0, 2.0), Vector2(ATLAS_BOY, ATLAS_BOY)), r, 1.0)


## Atlası ekran dışı bir SubViewport'ta bir kez çizip dokuya çevirir (headless'ta çizim yok → eski yol kalır).
static func atlas_kur(ebeveyn: Node) -> void:
	if _atlas != null or DisplayServer.get_name() == "headless":
		return
	var vp := SubViewport.new()
	vp.size = Vector2i(int(5 * (ATLAS_BOY + 4.0)), int(ATLAS_BOY + 4.0))
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var c := _AtlasCizer.new()
	vp.add_child(c)
	ebeveyn.add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		return
	img.convert(Image.FORMAT_RGBA8)
	# Saydam hedefte karışım rengi alfayla çarpılmış (premultiplied) yazılır: düz alfaya geri çevir
	for y in img.get_height():
		for x in img.get_width():
			var px := img.get_pixel(x, y)
			if px.a > 0.0 and px.a < 1.0:
				img.set_pixel(x, y, Color(px.r / px.a, px.g / px.a, px.b / px.a, px.a))
	_atlas = ImageTexture.create_from_image(img)


## Rengin ikonu (beyaz, koyu kontürlü).
static func ikon_ciz(ci: CanvasItem, m: Vector2, k: float, r: int, alfa := 1.0) -> void:
	var ak := Color(1, 1, 1, 0.92 * alfa)
	var kon := Color(0.1, 0.05, 0.05, 0.55 * alfa)
	match r:
		0:   # kılıç
			for c in [[kon, 0.34], [ak, 0.2]]:
				ci.draw_line(m + Vector2(-0.8, 0.8) * k, m + Vector2(0.8, -0.8) * k, c[0], k * c[1])
				ci.draw_line(m + Vector2(-0.75, 0.25) * k, m + Vector2(-0.25, 0.75) * k, c[0], k * c[1])
		1:   # kalkan
			var p := PackedVector2Array([m + Vector2(-0.7, -0.7) * k, m + Vector2(0.7, -0.7) * k, m + Vector2(0.6, 0.15) * k, m + Vector2(0, 0.85) * k, m + Vector2(-0.6, 0.15) * k])
			ci.draw_colored_polygon(p, kon)
			var ic := PackedVector2Array()
			for v in p:
				ic.append(m + (v - m) * 0.72)
			ci.draw_colored_polygon(ic, ak)
		2:   # iksir / artı
			ci.draw_rect(Rect2(m - Vector2(0.28, 0.8) * k, Vector2(0.56, 1.6) * k), kon)
			ci.draw_rect(Rect2(m - Vector2(0.8, 0.28) * k, Vector2(1.6, 0.56) * k), kon)
			ci.draw_rect(Rect2(m - Vector2(0.18, 0.68) * k, Vector2(0.36, 1.36) * k), ak)
			ci.draw_rect(Rect2(m - Vector2(0.68, 0.18) * k, Vector2(1.36, 0.36) * k), ak)
		3:   # şimşek (barut/enerji)
			var p := PackedVector2Array([m + Vector2(0.15, -0.9) * k, m + Vector2(-0.5, 0.1) * k, m + Vector2(-0.05, 0.1) * k, m + Vector2(-0.2, 0.9) * k, m + Vector2(0.5, -0.15) * k, m + Vector2(0.05, -0.15) * k])
			var dis := PackedVector2Array()
			for v in p:
				dis.append(m + (v - m) * 1.25)
			ci.draw_colored_polygon(dis, kon)
			ci.draw_colored_polygon(p, ak)
		4:   # kurukafa (hile)
			ci.draw_circle(m + Vector2(0, -0.15) * k, 0.72 * k, kon)
			ci.draw_circle(m + Vector2(0, -0.15) * k, 0.58 * k, ak)
			ci.draw_rect(Rect2(m + Vector2(-0.35, 0.25) * k, Vector2(0.7, 0.45) * k), ak)
			ci.draw_circle(m + Vector2(-0.24, -0.15) * k, 0.17 * k, Color(0.3, 0.1, 0.35, alfa))
			ci.draw_circle(m + Vector2(0.24, -0.15) * k, 0.17 * k, Color(0.3, 0.1, 0.35, alfa))


## Çizgili Taş: beyaz şeritler + iki uçta ok.
static func cizgi_ciz(ci: CanvasItem, m: Vector2, k: float, yatay: bool, zaman: float, alfa := 1.0) -> void:
	var ak := Color(1, 1, 1, (0.75 + 0.25 * sin(zaman * 8.0)) * alfa)
	var d := Vector2(1, 0) if yatay else Vector2(0, 1)
	var n := d.orthogonal()
	for s in [-0.35, 0.0, 0.35]:
		ci.draw_line(m + n * s * k - d * k * 0.7, m + n * s * k + d * k * 0.7, Color(0.1, 0.05, 0.1, 0.5 * alfa), 5.0)
		ci.draw_line(m + n * s * k - d * k * 0.7, m + n * s * k + d * k * 0.7, ak, 3.0)
	for y in [-1.0, 1.0]:
		var uc: Vector2 = m + d * k * y
		ci.draw_colored_polygon(PackedVector2Array([uc + d * y * k * 0.25, uc + n * k * 0.22, uc - n * k * 0.22]), ak)


## Barut Fıçısı: ahşap fıçı, metal çemberler, yanan fitil; rengi çember halkasında.
static func varil_ciz(ci: CanvasItem, m: Vector2, k: float, r: int, zaman: float, alfa := 1.0) -> void:
	var u := V.uretilen("taslar/ozel_varil.png")
	ci.draw_circle(m, k * 1.08, Color(renk(r), 0.55 * alfa))
	if u != null:
		ci.draw_texture_rect(u, Rect2(m - Vector2(k, k), Vector2(k, k) * 2.0), false, Color(1, 1, 1, alfa))
	else:
		var g := Rect2(m - Vector2(k * 0.7, k * 0.82), Vector2(k * 1.4, k * 1.64))
		ci.draw_rect(g.grow(2), Color(0.15, 0.08, 0.03, alfa))
		ci.draw_rect(g, Color(0.6, 0.38, 0.18, alfa))
		for i in 3:
			ci.draw_line(Vector2(g.position.x + g.size.x * (0.25 + 0.25 * i), g.position.y), Vector2(g.position.x + g.size.x * (0.25 + 0.25 * i), g.end.y), Color(0.42, 0.25, 0.1, alfa), 2.0)
		for y in [0.18, 0.82]:
			ci.draw_line(Vector2(g.position.x - 2, g.position.y + g.size.y * y), Vector2(g.end.x + 2, g.position.y + g.size.y * y), Color(0.55, 0.55, 0.6, alfa), 4.0)
		ci.draw_circle(m, k * 0.28, Color(0.12, 0.08, 0.05, alfa))
	var kivilcim := m + Vector2(k * 0.45, -k * 1.0)
	ci.draw_line(m + Vector2(k * 0.1, -k * 0.8), kivilcim, Color(0.85, 0.75, 0.5, alfa), 2.0)
	var a := 0.6 + 0.4 * sin(zaman * 14.0)
	ci.draw_circle(kivilcim, 3.0 + 3.0 * a, Color(1, 0.55, 0.15, alfa))
	ci.draw_circle(kivilcim, 2.0 + 1.5 * a, Color(1, 1, 0.7, alfa))


## Lanetli Pusula: altın kadran, dönen ibre, yeşil lanet halesi.
static func pusula_ciz(ci: CanvasItem, m: Vector2, k: float, zaman: float, alfa := 1.0) -> void:
	var hale := 0.5 + 0.5 * sin(zaman * 5.0)
	ci.draw_circle(m, k * (1.05 + 0.08 * hale), Color(0.3, 1.0, 0.5, (0.25 + 0.2 * hale) * alfa))
	var u := V.uretilen("taslar/ozel_pusula.png")
	if u != null:
		ci.draw_texture_rect(u, Rect2(m - Vector2(k, k), Vector2(k, k) * 2.0), false, Color(1, 1, 1, alfa))
		return
	ci.draw_circle(m, k * 0.92, Color(0.35, 0.22, 0.05, alfa))
	ci.draw_circle(m, k * 0.82, Color(0.95, 0.75, 0.25, alfa))
	ci.draw_circle(m, k * 0.66, Color(0.12, 0.2, 0.15, alfa))
	for i in 8:
		var v := Vector2.from_angle(i * TAU / 8.0)
		ci.draw_line(m + v * k * 0.5, m + v * k * 0.64, Color(0.95, 0.85, 0.5, alfa), 2.0)
	var ibre := Vector2.from_angle(zaman * 3.0)
	ci.draw_colored_polygon(PackedVector2Array([m + ibre * k * 0.6, m + ibre.orthogonal() * k * 0.12, m - ibre.orthogonal() * k * 0.12]), Color(0.4, 1.0, 0.55, alfa))
	ci.draw_colored_polygon(PackedVector2Array([m - ibre * k * 0.45, m + ibre.orthogonal() * k * 0.12, m - ibre.orthogonal() * k * 0.12]), Color(0.9, 0.9, 0.9, alfa))
	ci.draw_circle(m, k * 0.1, Color(1, 0.9, 0.5, alfa))


## Zincir kilidi (sabotaj).
static func kilit_ciz(ci: CanvasItem, kutu: Rect2, zaman: float) -> void:
	var c := Color(0.78, 0.78, 0.84)
	var g := kutu.grow(-6)
	ci.draw_line(g.position, g.end, Color(0.2, 0.2, 0.25), 6.0)
	ci.draw_line(Vector2(g.end.x, g.position.y), Vector2(g.position.x, g.end.y), Color(0.2, 0.2, 0.25), 6.0)
	ci.draw_line(g.position, g.end, c, 3.5)
	ci.draw_line(Vector2(g.end.x, g.position.y), Vector2(g.position.x, g.end.y), c, 3.5)
	var m := kutu.get_center() + Vector2(0, 2)
	ci.draw_rect(Rect2(m - Vector2(9, 6), Vector2(18, 14)), Color(0.42, 0.42, 0.5))
	ci.draw_arc(m + Vector2(0, -6), 6, PI, TAU, 10, c, 3.0)
	ci.draw_circle(m + Vector2(0, 1), 2.5, Color(0.1, 0.1, 0.12))


## G8: mürekkepli taş — taşın yeri ve şekli görünür kalır, yalnız rengi "?" ile gizlenir; kenarda mor leke damlaları.
## kalan: temizlemek için gereken komşu eşleşme sayısı (1-2) — nokta olarak gösterilir.
static func murekkep_ciz(ci: CanvasItem, kutu: Rect2, zaman: float, kalan: int, alfa := 1.0) -> void:
	var m := kutu.get_center()
	var r := minf(kutu.size.x, kutu.size.y) * 0.46
	ci.draw_circle(m + Vector2(2, 3), r, Color(0, 0, 0, 0.25 * alfa))
	ci.draw_circle(m, r, Color(0.62, 0.6, 0.66, alfa))
	ci.draw_circle(m + Vector2(-r * 0.25, -r * 0.3), r * 0.45, Color(0.8, 0.78, 0.84, 0.6 * alfa))
	# mürekkep lekesi: taşın üst yarısında düzensiz mor damlalar (taşı örtmez)
	var lk := Color(0.3, 0.12, 0.42, 0.85 * alfa)
	for k in 5:
		var aci := k * 1.26 + 0.4
		ci.draw_circle(m + Vector2(cos(aci), sin(aci) * 0.6 - 0.35) * r * 0.62, r * (0.2 + 0.05 * (k % 2)), lk)
	ci.draw_circle(m + Vector2(r * 0.55, r * (0.25 + 0.1 * sin(zaman * 2.0))), r * 0.12, lk)
	var f := ThemeDB.fallback_font
	var fs := int(r * 1.25)
	var sw := f.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	ci.draw_string_outline(f, m + Vector2(-sw / 2.0, fs * 0.36), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0.12, 0.04, 0.18, alfa))
	ci.draw_string(f, m + Vector2(-sw / 2.0, fs * 0.36), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.95, 1, alfa))
	for k in kalan:
		ci.draw_circle(kutu.position + Vector2(6 + k * 8, kutu.size.y - 6), 3.0, Color(0.85, 0.6, 1, alfa))


# --- İzometrik yardımcılar (aşama C/E: iki katmanlı harita, Y-sıralama) ---------------

## Karo koordinatından (x, y) ekran noktasına (2:1 izometrik).
static func iso(karo: Vector2) -> Vector2:
	return Vector2((karo.x - karo.y) * ISO_GEN * 0.5, (karo.x + karo.y) * ISO_YUK * 0.5)


static func iso_ters(p: Vector2) -> Vector2:
	var a := p.x / (ISO_GEN * 0.5)
	var b := p.y / (ISO_YUK * 0.5)
	return Vector2((a + b) * 0.5, (b - a) * 0.5)


## Nesne katmanı için Y-sıra anahtarı: tabanı aşağıda olan önde çizilir.
static func y_sira(nesneler: Array) -> Array:
	var l := nesneler.duplicate()
	l.sort_custom(func(a, b): return float(a.p.y) < float(b.p.y))
	return l
