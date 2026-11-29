extends Node2D
## KASABA — kara katmanı: zemin (yol, meydan), binalar, ağaçlar, NPC'ler ve karadaki korsan.
## İki katman: zemin bir kez çizilir (Zemin alt düğümü), nesneler her karede Y'ye göre sıralanıp çizilir
## (derinlik: karakter binanın önünden ve arkasından doğru geçer). Ekrandan uzaktayken hiç çizilmez.
## Görseller Kenney Medieval RTS (CC0); Sprite Atölye çıktısı (varliklar/uretilen/kasaba/<ad>.png) varsa o kullanılır.

const V := preload("res://betikler/varlik.gd")
const Karakter := preload("res://betikler/karakter.gd")
const K := 64.0
const KONUSMA_MESAFE := 80.0

var veri: Dictionary
var ada: Dictionary              # deniz.gd'deki ada kaydı (rect, iskele)
var oyun: Node
var binalar: Array = []          # {doku, p, boy, engel: Rect2, ad, zemin}
var agaclar: Array = []          # {doku, p, boy, r}
var npcler: Array = []           # {id, p, ev, hedef, yon, adim, bekle, yuruyor, balon, balon_sure, duygu, duygu_sure, soguma}
var koylular: Array = []         # {doku, p, ev, hedef, bekle, adim, balon, balon_sure}
var oyuncu = null                # karadaki korsan {p, yon, adim, yuruyor} ya da null
var cikis_noktasi := Vector2.ZERO
var _rng := RandomNumberGenerator.new()
var _zaman := 0.0
var _zemin: Node2D

const KOYLU_SOZLERI := ["Merhaba kaptan!", "Güzel bir gün!", "Balık bol bugün.", "Korsanlardan korkarım...", "Limana hoş geldin!", "Ah, deniz kokusu!"]


class Zemin extends Node2D:
	var k: Node2D

	func _draw() -> void:
		k.zemin_ciz(self)


func kur(v: Dictionary, a: Dictionary, o: Node) -> void:
	veri = v
	ada = a
	oyun = o
	_rng.seed = int(v.get("tohum", 1))
	var r: Rect2 = a.rect
	var kose := r.position
	cikis_noktasi = Vector2(r.end.x - 50.0, a.iskele.y + K * 0.5)
	for b in v.binalar:
		var yol := "kasaba/%s.png" % b.gorsel
		var atolye: Texture2D = V.uretilen("kasaba/%s.png" % str(b.get("atolye", "_"))) if b.has("atolye") else null
		var doku: Texture2D = atolye if atolye != null else V.doku(yol)
		var boy := 128.0 * float(b.get("olcek", 1.0))
		var p := kose + Vector2(float(b.x), float(b.y)) * K
		var zemin := bool(b.get("zemin", false))
		var engel := Rect2(p.x - boy * 0.4, p.y - boy * 0.55, boy * 0.8, boy * 0.5) if not zemin else Rect2()
		binalar.append({"doku": doku, "p": p, "boy": boy, "engel": engel, "ad": str(b.get("ad", "")), "zemin": zemin})
	for n in v.npcler:
		var p := kose + Vector2(float(n.x), float(n.y)) * K
		npcler.append({"id": str(n.id), "p": p, "ev": p, "hedef": p, "yon": Vector2.DOWN, "adim": 0.0, "bekle": _rng.randf_range(1, 4),
			"yuruyor": false, "balon": "", "balon_sure": 0.0, "duygu": "", "duygu_sure": 0.0, "soguma": 0.0})
	# Ağaçlar ve kayalar: yollardan, binalardan ve NPC'lerden uzak rastgele noktalar
	var cevre := ["cevre_01", "cevre_02", "cevre_03", "cevre_21", "cevre_01", "cevre_12", "cevre_19", "cevre_07"]
	var deneme := 0
	while agaclar.size() < 16 and deneme < 400:
		deneme += 1
		var p := kose + Vector2(_rng.randf_range(0.9, r.size.x / K - 0.9), _rng.randf_range(1.2, r.size.y / K - 0.6)) * K
		if _yol_ustu(p, 0.7) or not _bos(p, 55.0):
			continue
		var g: String = cevre[_rng.randi() % cevre.size()]
		var buyuk := g in ["cevre_01", "cevre_02", "cevre_03", "cevre_21"]
		agaclar.append({"doku": V.doku("kasaba/%s.png" % g), "p": p, "boy": 104.0 if buyuk else 72.0, "r": 12.0 if buyuk else 9.0})
	for i in int(v.get("koylu", 4)):
		for d2 in 50:
			var p := kose + Vector2(_rng.randf_range(1.5, r.size.x / K - 1.5), _rng.randf_range(2.0, r.size.y / K - 1.0)) * K
			if yuruyebilir(p):
				koylular.append({"doku": V.doku("kasaba/koylu_%02d.png" % (1 + _rng.randi() % 24)), "p": p, "ev": p, "hedef": p,
					"bekle": _rng.randf_range(0.5, 3.0), "adim": 0.0, "balon": "", "balon_sure": 0.0, "yon": 1.0})
				break
	_zemin = Zemin.new()
	_zemin.k = self
	_zemin.show_behind_parent = true
	add_child(_zemin)


func _yol_ustu(p: Vector2, pay: float) -> bool:
	var kose: Vector2 = (ada.rect as Rect2).position
	for y in veri.yollar:
		var r := Rect2(kose + Vector2(y[0], y[1]) * K, Vector2(y[2], y[3]) * K).grow(pay * K * 0.5)
		if r.has_point(p):
			return true
	var m: Array = veri.meydan
	return Rect2(kose + Vector2(m[0], m[1]) * K, Vector2(m[2], m[3]) * K).grow(pay * K * 0.3).has_point(p)


func _bos(p: Vector2, pay: float) -> bool:
	for b in binalar:
		if not b.zemin and (b.engel as Rect2).grow(pay).has_point(p):
			return false
		if b.zemin and Rect2(b.p - Vector2(b.boy, b.boy) * 0.5, Vector2(b.boy, b.boy)).has_point(p):
			return false
	for n in npcler:
		if p.distance_to(n.ev) < pay + 20.0:
			return false
	for a in agaclar:
		if p.distance_to(a.p) < pay:
			return false
	return true


## Karadaki bir nokta yürünebilir mi? (ada içi, bina ve ağaç dışı)
func yuruyebilir(p: Vector2) -> bool:
	if not (ada.rect as Rect2).grow(-30.0).has_point(p):
		return false
	for b in binalar:
		if not b.zemin and (b.engel as Rect2).has_point(p):
			return false
	for a in agaclar:
		if p.distance_to(a.p) < a.r + 6.0:
			return false
	return true


## Korsanı kaydırarak hareket ettirir (engelde kayarak ilerler).
func hareket_et(o: Dictionary, istek: Vector2) -> void:
	var y: Vector2 = o.p + istek
	if yuruyebilir(y):
		o.p = y
	elif yuruyebilir(o.p + Vector2(istek.x, 0)):
		o.p += Vector2(istek.x, 0)
	elif yuruyebilir(o.p + Vector2(0, istek.y)):
		o.p += Vector2(0, istek.y)


func en_yakin_npc(p: Vector2) -> Dictionary:
	var en := {}
	var en_m := KONUSMA_MESAFE
	for n in npcler:
		var m: float = p.distance_to(n.p)
		if m < en_m:
			en_m = m
			en = n
	return en


func duygu_goster(id: String, duygu: String) -> void:
	for n in npcler:
		if n.id == id:
			n.duygu = duygu
			n.duygu_sure = 2.5


func yakin_mi(p: Vector2, pay := 1250.0) -> bool:
	return (ada.rect as Rect2).grow(pay).has_point(p)


func _process(delta: float) -> void:
	_zaman += delta
	var kamera_p: Vector2 = oyun.kamera_noktasi() if oyun != null else Vector2.ZERO
	var gorunur := yakin_mi(kamera_p)
	visible = gorunur
	if not gorunur:
		return   # telefon performansı: uzaktaki kasaba hiç işlenmez
	var oy_p: Vector2 = oyuncu.p if oyuncu != null else Vector2(-99999, -99999)
	for n in npcler:
		n.soguma = maxf(0.0, n.soguma - delta)
		n.balon_sure = maxf(0.0, n.balon_sure - delta)
		n.duygu_sure = maxf(0.0, n.duygu_sure - delta)
		var oyuncu_yakin: bool = n.p.distance_to(oy_p) < 130.0
		if oyuncu_yakin:
			n.yuruyor = false
			n.yon = (oy_p - n.p).normalized()
			if n.soguma <= 0.0:
				n.soguma = 9.0
				n.balon = oyun.npc_ortam_sozu(n.id) if oyun != null else ""
				n.balon_sure = 3.0
			continue
		n.bekle -= delta
		if n.bekle <= 0.0 and not n.yuruyor:
			n.hedef = n.ev + Vector2(_rng.randf_range(-60, 60), _rng.randf_range(-30, 40))
			n.yuruyor = true
		if n.yuruyor:
			var f: Vector2 = n.hedef - n.p
			if f.length() < 4.0 or not yuruyebilir(n.p + f.normalized() * 4.0):
				n.yuruyor = false
				n.bekle = _rng.randf_range(2.0, 5.0)
			else:
				n.yon = f.normalized()
				n.p += n.yon * 40.0 * delta
				n.adim += delta * 9.0
	for k in koylular:
		k.balon_sure = maxf(0.0, k.balon_sure - delta)
		k.bekle -= delta
		var f: Vector2 = k.hedef - k.p
		if f.length() < 4.0:
			if k.bekle <= 0.0:
				k.hedef = k.ev + Vector2(_rng.randf_range(-140, 140), _rng.randf_range(-90, 90))
				k.bekle = _rng.randf_range(2.0, 6.0)
				if k.p.distance_to(oy_p) < 150.0 and _rng.randf() < 0.5:
					k.balon = KOYLU_SOZLERI[_rng.randi() % KOYLU_SOZLERI.size()]
					k.balon_sure = 2.5
		else:
			var adim: Vector2 = f.normalized() * 30.0 * delta
			if yuruyebilir(k.p + adim):
				k.p += adim
				k.adim += delta * 10.0
				k.yon = signf(f.x) if absf(f.x) > 1.0 else k.yon
			else:
				k.hedef = k.p
	queue_redraw()


# --- Çizim -----------------------------------------------------------------------

func zemin_ciz(ci: CanvasItem) -> void:
	var kose: Vector2 = (ada.rect as Rect2).position
	var kum: Texture2D = V.doku("kasaba/zemin_01.png")
	var tas: Texture2D = V.doku("kasaba/zemin_15.png")
	for y in veri.yollar:
		for j in int(y[3]):
			for i in int(y[2]):
				ci.draw_texture_rect(kum, Rect2(kose + Vector2(y[0] + i, y[1] + j) * K, Vector2(K, K)), false, Color(1, 1, 1, 0.92))
	var m: Array = veri.meydan
	for j in int(m[3]):
		for i in int(m[2]):
			ci.draw_texture_rect(tas, Rect2(kose + Vector2(m[0] + i, m[1] + j) * K, Vector2(K, K)), false)
	for b in binalar:
		if b.zemin:
			ci.draw_texture_rect(b.doku, Rect2(b.p - Vector2(b.boy, b.boy) * 0.5, Vector2(b.boy, b.boy)), false)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	# Y'ye göre sıralı nesneler: [y, tür, veri]
	var liste: Array = []
	for b in binalar:
		if not b.zemin:
			liste.append([b.p.y - b.boy * 0.12, 0, b])
	for a in agaclar:
		liste.append([a.p.y, 1, a])
	for n in npcler:
		liste.append([n.p.y, 2, n])
	for k in koylular:
		liste.append([k.p.y, 3, k])
	if oyuncu != null:
		liste.append([oyuncu.p.y, 4, oyuncu])
	liste.sort_custom(func(x, y): return x[0] < y[0])
	for e in liste:
		var d: Dictionary = e[2]
		match e[1]:
			0:
				var t: Texture2D = d.doku
				var oran := float(t.get_height()) / float(t.get_width())   # atölye görselleri kare olmayabilir
				draw_texture_rect(t, Rect2(d.p - Vector2(d.boy * 0.5, d.boy * oran * 0.92), Vector2(d.boy, d.boy * oran)), false)
			1:
				var t: Texture2D = d.doku
				var s := 1.0 + sin(_zaman * 1.3 + d.p.x) * 0.015
				draw_texture_rect(t, Rect2(d.p - Vector2(d.boy * 0.5 * s, d.boy * 0.85), Vector2(d.boy * s, d.boy)), false)
			2:
				# chibi sayfası (büyük kafalı, tombul) kod çizimiyle aynı boyda görünsün
				Karakter.ciz(self, d.id, d.p, d.yon, d.adim, d.yuruyor, 1.55 if Karakter.sayfa(d.id) != null else 1.0, _zaman)
			3:
				var t: Texture2D = d.doku
				var zipla := absf(sin(d.adim)) * 2.0
				draw_set_transform(d.p + Vector2(0, -zipla), 0, Vector2(d.yon * 0.62, 0.62))
				draw_texture(t, Vector2(-64, -100))
				draw_set_transform(Vector2.ZERO)
			4:
				Karakter.ciz(self, "korsan", d.p, d.yon, d.adim, d.yuruyor, 1.1, _zaman)
	# Bina tabelaları
	for b in binalar:
		if b.ad == "":
			continue
		var s := font.get_string_size(b.ad, HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
		var tp: Vector2 = b.p + Vector2(-s.x / 2.0, -b.boy * 0.95)
		draw_rect(Rect2(tp + Vector2(-8, -18), Vector2(s.x + 16, 25)), Color(0.35, 0.22, 0.1, 0.92))
		draw_rect(Rect2(tp + Vector2(-8, -18), Vector2(s.x + 16, 25)), Color(0.85, 0.65, 0.35), false, 2.0)
		draw_string(font, tp, b.ad, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.95, 0.84))
	# NPC adları, görev işaretleri, duygu ve konuşma balonları
	for n in npcler:
		var ad: String = oyun.npc_adi(n.id) if oyun != null else n.id
		var s := font.get_string_size(ad, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
		var yp: Vector2 = n.p + Vector2(-s.x / 2.0, -60)
		draw_string_outline(font, yp, ad, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(0.1, 0.06, 0.03, 0.9))
		draw_string(font, yp, ad, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 0.92, 0.6))
		if oyun != null and oyun.npc_isaretli(n.id):
			var z := sin(_zaman * 5.0) * 4.0
			draw_string_outline(font, n.p + Vector2(-6, -76 + z), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 6, Color(0.2, 0.1, 0))
			draw_string(font, n.p + Vector2(-6, -76 + z), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 0.85, 0.2))
		if n.duygu_sure > 0.0 and n.duygu != "":
			var t: Texture2D = V.doku("duygu/%s.png" % n.duygu)
			var o := 1.0 + 0.15 * sin(_zaman * 8.0)
			draw_texture_rect(t, Rect2(n.p + Vector2(10, -96) - Vector2(4, 4) * o, t.get_size() * 1.2 * o), false)
		if n.balon_sure > 0.0 and n.balon != "":
			_balon_ciz(n.p + Vector2(0, -70), n.balon, n.balon_sure)
	for k in koylular:
		if k.balon_sure > 0.0:
			_balon_ciz(k.p + Vector2(0, -60), k.balon, k.balon_sure)
	# Kıyıya dönüş noktası (gemiye binilecek yer)
	if oyuncu != null:
		var a := 0.4 + 0.3 * sin(_zaman * 4.0)
		draw_arc(cikis_noktasi, 26, 0, TAU, 24, Color(1, 0.9, 0.4, a), 3.0)


func _balon_ciz(p: Vector2, metin: String, sure: float) -> void:
	var font := ThemeDB.fallback_font
	var a := clampf(sure / 0.4, 0.0, 1.0)
	var s := font.get_string_size(metin, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
	var r := Rect2(p - Vector2(s.x / 2.0 + 10, 30), Vector2(s.x + 20, 28))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 0.97, 0.95 * a)
	sb.set_corner_radius_all(10)
	sb.border_color = Color(0.3, 0.2, 0.1, a)
	sb.set_border_width_all(2)
	draw_style_box(sb, r)
	draw_colored_polygon(PackedVector2Array([p + Vector2(-6, -3), p + Vector2(6, -3), p + Vector2(0, 7)]), Color(1, 1, 0.97, 0.95 * a))
	draw_string(font, r.position + Vector2(10, 20), metin, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.2, 0.12, 0.05, a))
