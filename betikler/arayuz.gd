extends CanvasLayer
## Ekran arayüzü: gemi göstergeleri, altın, istasyon tuşları, mini harita ve bildirimler.

signal istasyon_secildi(ad: String)
signal eylem_basildi
signal menu_secildi(ad: String)   # "ic" (Gemi İçi) | "korsanlar" (ün tablosu)

const JoystickBetik := preload("res://betikler/joystick.gd")

var oyun: Node2D
var gostergeler: Control
var mini_harita: Control
var pusula: Control
var tuslar: VBoxContainer
var bildirim: Label
var _bildirim_sure := 0.0
var _tus_listesi := {}
var joystick: Control
var eylem: Button               # bağlama göre: Karaya Çık / Gemiye Dön / Konuş
var _kara := false
var ust_tuslar: HBoxContainer
var _ust_tus := {}


class Gostergeler extends Control:
	var oyun: Node2D

	func _process(_d: float) -> void:
		queue_redraw()

	func _cubuk(y: float, ad: String, deger: float, renk: Color) -> void:
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(14, y + 17), ad, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.95, 0.85))
		var r := Rect2(92, y + 2, 200, 18)
		draw_rect(r, Color(0, 0, 0, 0.45))
		draw_rect(Rect2(r.position, Vector2(r.size.x * deger / 100.0, r.size.y)), renk)
		draw_string(font, Vector2(r.end.x - 40, y + 17), str(int(deger)), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.9))

	func _draw() -> void:
		if oyun == null:
			return
		var g: Node2D = oyun.gemi
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.1, 0.07, 0.05, 0.78)
		sb.set_corner_radius_all(12)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		_cubuk(10, "Gövde", g.govde, Color(0.55, 0.85, 0.45))
		_cubuk(36, "Su", g.su, Color(0.3, 0.6, 0.95))
		_cubuk(62, "Rüzgar", g.ruzgar, Color(0.95, 0.9, 0.6))
		var font := ThemeDB.fallback_font
		draw_circle(Vector2(24, 104), 9, Color(1, 0.8, 0.25))
		draw_string(font, Vector2(40, 111), str(oyun.altin) + " altın", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 0.88, 0.45))
		draw_string(font, Vector2(170, 111), "Hız %" + str(int(g.hiz_carpani() * 100)), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.85, 0.85, 0.85))
		# Savaş jetonları: hareket (Yelken) ve gülleler (Top)
		var m: Dictionary = g.mermi
		draw_string(font, Vector2(14, 140), "Hareket %d   Gülle %d/%d/%d  Harpun %d" % [g.hareket, m.demir, m.zincir, m.ates, m.harpun], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.95, 0.9, 0.6))


class MiniHarita extends Control:
	## G15: büyük dünyanın mini haritası. Bölge renkleri (deniz.bolge_doku), keşif sisi (sis.gd dokusu — tek çizim),
	## keşfedilmiş adalar (yerleşimler türüne göre renkli), liman sahipleri, yakındaki gemiler (türüne göre renk), oyuncu.
	const TUR_RENK := {"korsan": Color(0.95, 0.25, 0.2), "tuccar": Color(1.0, 0.85, 0.3), "donanma": Color(0.3, 0.55, 1.0),
		"balikci": Color(0.95, 0.97, 1.0), "kacakci": Color(0.75, 0.4, 0.95)}
	const ADA_RENK := {"issiz": Color(0.85, 0.78, 0.5), "koy": Color(0.95, 0.6, 0.35), "sehir": Color(0.45, 0.85, 0.4),
		"kale": Color(0.75, 0.72, 0.7), "gizli_koy": Color(0.55, 0.45, 0.35)}
	var oyun: Node2D
	var _sayac := 0.0

	func _process(d: float) -> void:
		_sayac += d
		if _sayac > 0.25:
			_sayac = 0.0
			queue_redraw()

	func _draw() -> void:
		if oyun == null:
			return
		var dz: Node2D = oyun.deniz
		var olcek: Vector2 = size / dz.boyut
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.3, 0.58, 0.78, 0.95))
		if dz.get("bolge_doku") != null:
			draw_texture_rect(dz.bolge_doku, Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, 1.6))
		for a in dz.adalar:
			if dz.acik_mi(a.merkez):
				var ar: Rect2 = a.rect
				var renk: Color = ADA_RENK.get(str(a.get("tur", "issiz")), Color(0.85, 0.78, 0.5))
				if a.kasaba != null:
					renk = Color(0.45, 0.85, 0.4)
				var rr := Rect2(ar.position * olcek, ar.size * olcek)
				rr.size = rr.size.max(Vector2(2, 2))
				draw_rect(rr, renk)
		# Aşama C: liman sahipliği (sahibin rengiyle halka)
		if oyun.limanlar != null:
			for l in oyun.limanlar.liste:
				if dz.acik_mi(l.merkez):
					var lp: Vector2 = l.merkez * olcek
					draw_circle(lp, 3.0, oyun.limanlar.sahip_rengi(l))
					draw_arc(lp, 3.0, 0, TAU, 10, Color(0.1, 0.08, 0.05), 1.0)
		# Keşif sisi: sis.gd'nin hücre dokusu (tek çizim, hücre hücre dikdörtgen yok)
		if oyun.sis != null and oyun.sis.texture != null:
			draw_texture_rect(oyun.sis.texture, Rect2(Vector2.ZERO, Vector2(dz.sis_w, dz.sis_h) * dz.HUCRE * olcek), false, Color(1, 1, 1, 1.35))
		if oyun.korsanlar != null:
			for k in oyun.korsanlar.liste:
				if oyun.korsanlar.gorunur_mu(k):
					var t := str(k.get("tur", "korsan"))
					var sv := float(k.get("seviye", 1)) if t == "korsan" else 1.0
					var rr := 2.0 + minf(3.0, sv * 0.4)
					draw_circle(k.p * olcek, rr, TUR_RENK.get(t, Color(0.95, 0.25, 0.2)))
					draw_arc(k.p * olcek, rr, 0, TAU, 8, Color(0.2, 0.05, 0.05), 1.0)
		var g: Node2D = oyun.gemi
		draw_circle(g.position * olcek, 4.5, Color(1, 0.85, 0.3))
		draw_circle(g.position * olcek, 3.0, Color(0.3, 1, 0.4))
		if oyun.karada:
			draw_circle(oyun.korsan_kara.p * olcek, 3.0, Color(1, 1, 0.4))
		if g.hareketli:
			draw_line(g.position * olcek, g.hedef * olcek, Color(1, 1, 1, 0.5), 1.0)
		# Görüş çerçevesi (ekranın dünyadaki karşılığı)
		var ekran: Vector2 = oyun.get_viewport_rect().size
		draw_rect(Rect2((oyun.kamera_noktasi() - ekran / 2.0) * olcek, ekran * olcek), Color(1, 1, 1, 0.6), false, 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.85, 0.65, 0.35), false, 2.0)


class Pusula extends Control:
	## G15: PUSULA — ekran dışındaki en yakın 3 BİLİNEN (keşfedilmiş) yerleşime ekran kenarında yön oku + mesafe.
	var oyun: Node2D
	var _sayac := 0.0
	var hedefler: Array = []      # [{ad, p, d}] deneme/önizleme için

	func _process(d: float) -> void:
		_sayac += d
		if _sayac > 0.1:
			_sayac = 0.0
			queue_redraw()

	func hesapla() -> Array:
		var dz: Node2D = oyun.deniz
		var merkez: Vector2 = oyun.kamera_noktasi()
		var ekran: Vector2 = get_viewport_rect().size
		var gorus := Rect2(merkez - ekran / 2.0, ekran)
		var l: Array = []
		for a in dz.adalar:
			if not bool(a.get("yerlesim", a.liman)):
				continue
			if not dz.acik_mi(a.merkez) or gorus.has_point(a.merkez):
				continue
			l.append({"ad": str(a.ad), "p": a.merkez, "d": (a.merkez as Vector2).distance_to(merkez), "tur": str(a.get("tur", "koy"))})
		l.sort_custom(func(x, y): return float(x.d) < float(y.d))
		return l.slice(0, 3)

	func _draw() -> void:
		if oyun == null or oyun.karada or oyun.savasta:
			hedefler = []
			return
		hedefler = hesapla()
		var f := ThemeDB.fallback_font
		var ekran := size
		var orta := ekran / 2.0
		var merkez: Vector2 = oyun.kamera_noktasi()
		var ic := Rect2(Vector2(300, 200), ekran - Vector2(390, 330))   # sol tuşlar, joystick ve üst çubuk dışında
		for h in hedefler:
			var yon: Vector2 = ((h.p as Vector2) - merkez).normalized()
			# Kenara kadar ışın: iç dikdörtgenle kesişim
			var tx := INF
			var ty := INF
			if absf(yon.x) > 0.001:
				tx = ((ic.end.x if yon.x > 0 else ic.position.x) - orta.x) / yon.x
			if absf(yon.y) > 0.001:
				ty = ((ic.end.y if yon.y > 0 else ic.position.y) - orta.y) / yon.y
			var p := orta + yon * minf(tx, ty)
			var renk := Color(1, 0.88, 0.45) if str(h.tur) != "kale" else Color(1, 0.6, 0.5)
			var uc := p + yon * 22.0
			var dik := yon.orthogonal() * 12.0
			draw_colored_polygon(PackedVector2Array([uc, p - yon * 6.0 + dik, p - yon * 6.0 - dik]), renk)
			draw_polyline(PackedVector2Array([uc, p - yon * 6.0 + dik, p - yon * 6.0 - dik, uc]), Color(0.15, 0.08, 0.02), 2.0)
			var yazi := "%s %.1f km" % [str(h.ad), float(h.d) / 1000.0]
			var gen := f.get_string_size(yazi, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			var yp := p - yon * 34.0 - Vector2(gen / 2.0, -6)
			yp.x = clampf(yp.x, 8.0, ekran.x - gen - 8.0)
			draw_string_outline(f, yp, yazi, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(0.05, 0.08, 0.12, 0.9))
			draw_string(f, yp, yazi, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, renk)


func kur(o: Node2D) -> void:
	oyun = o
	layer = 10
	gostergeler = Gostergeler.new()
	gostergeler.oyun = o
	gostergeler.position = Vector2(16, 16)
	gostergeler.size = Vector2(310, 152)
	gostergeler.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gostergeler)

	tuslar = VBoxContainer.new()
	tuslar.position = Vector2(16, 180)
	tuslar.add_theme_constant_override("separation", 10)
	add_child(tuslar)
	for bilgi in [["yelken", "Yelken"], ["tamir", "Tamir"], ["pompa", "Pompa"], ["top", "Top"]]:
		var b := Button.new()
		b.text = bilgi[1]
		b.custom_minimum_size = Vector2(170, 62)
		b.add_theme_font_size_override("font_size", 24)
		for durum in ["normal", "hover", "pressed", "disabled", "focus"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.32, 0.21, 0.12, 0.92) if durum != "pressed" else Color(0.55, 0.36, 0.18)
			if durum == "disabled":
				sb.bg_color = Color(0.2, 0.17, 0.15, 0.7)
			sb.border_color = Color(0.85, 0.65, 0.35)
			sb.set_border_width_all(2)
			sb.set_corner_radius_all(12)
			b.add_theme_stylebox_override(durum, sb)
		b.add_theme_color_override("font_color", Color(1, 0.95, 0.84))
		b.add_theme_color_override("font_disabled_color", Color(0.6, 0.55, 0.5))
		var ad: String = bilgi[0]
		b.pressed.connect(func(): istasyon_secildi.emit(ad))
		tuslar.add_child(b)
		_tus_listesi[ad] = b

	ust_tuslar = HBoxContainer.new()
	ust_tuslar.add_theme_constant_override("separation", 8)
	add_child(ust_tuslar)
	for bilgi in [["liman", "Liman"], ["ic", "Gemi İçi"], ["yetenek", "Yetenek"], ["korsanlar", "Korsanlar"]]:
		var b := Button.new()
		b.text = bilgi[1]
		b.custom_minimum_size = Vector2(116, 52)
		b.add_theme_font_size_override("font_size", 20)
		for durum in ["normal", "hover", "pressed", "focus"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.18, 0.3, 0.42, 0.92) if durum != "pressed" else Color(0.28, 0.45, 0.6)
			sb.border_color = Color(0.85, 0.75, 0.45)
			sb.set_border_width_all(2)
			sb.set_corner_radius_all(12)
			b.add_theme_stylebox_override(durum, sb)
		b.add_theme_color_override("font_color", Color(1, 0.95, 0.84))
		var ad: String = bilgi[0]
		b.pressed.connect(func(): menu_secildi.emit(ad))
		ust_tuslar.add_child(b)
		_ust_tus[ad] = b
		if ad == "liman":
			b.visible = false   # yalnız limana yanaşınca / liman kasabasındayken görünür (Aşama C)

	pusula = Pusula.new()
	pusula.oyun = o
	pusula.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pusula)

	mini_harita = MiniHarita.new()
	mini_harita.oyun = o
	mini_harita.size = Vector2(212, 159)   # G15: dünya 4:3
	mini_harita.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mini_harita)

	joystick = JoystickBetik.new()
	add_child(joystick)

	eylem = Button.new()
	eylem.custom_minimum_size = Vector2(190, 76)
	eylem.size = Vector2(190, 76)
	eylem.add_theme_font_size_override("font_size", 24)
	for durum in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.2, 0.45, 0.25, 0.95) if durum != "pressed" else Color(0.3, 0.6, 0.3)
		sb.border_color = Color(1, 0.88, 0.45)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(38)
		eylem.add_theme_stylebox_override(durum, sb)
	eylem.add_theme_color_override("font_color", Color(1, 0.97, 0.85))
	eylem.visible = false
	eylem.pressed.connect(func(): eylem_basildi.emit())
	add_child(eylem)

	bildirim = Label.new()
	bildirim.add_theme_font_size_override("font_size", 30)
	bildirim.add_theme_color_override("font_color", Color(1, 0.9, 0.5))
	bildirim.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	bildirim.add_theme_constant_override("outline_size", 8)
	bildirim.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bildirim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bildirim)


## Savaş sırasında deniz göstergeleri gizlenir (savaş tahtası kendi arayüzünü çizer).
func savas_modu(acik: bool) -> void:
	gostergeler.visible = not acik
	tuslar.visible = not acik and not _kara
	mini_harita.visible = not acik
	pusula.visible = not acik
	ust_tuslar.visible = not acik
	bildirim.visible = not acik
	joystick.visible = not acik
	if acik:
		eylem.visible = false


## Karadayken gemi istasyonları gizlenir (korsan yürür).
func kara_modu(acik: bool) -> void:
	_kara = acik
	tuslar.visible = not acik


## "Liman" tuşu yalnız bir limanın yanındayken görünür.
func liman_tusu(acik: bool) -> void:
	var b: Button = _ust_tus.get("liman")
	if b != null and b.visible != acik:
		b.visible = acik
		ust_tuslar.size = Vector2.ZERO   # genişlik yeniden hesaplansın


## Eylem tuşu: boş metin tuşu gizler.
func eylem_ayarla(metin: String) -> void:
	eylem.visible = metin != "" and gostergeler.visible
	if eylem.text != metin:
		eylem.text = metin
		eylem.size = Vector2.ZERO   # yazıya göre yeniden boyutlan


func istasyon_vurgula(ad: String) -> void:
	for k in _tus_listesi:
		var b: Button = _tus_listesi[k]
		b.modulate = Color(1.25, 1.15, 0.8) if k == ad else Color(1, 1, 1)


func bildir(metin: String) -> void:
	bildirim.text = metin
	_bildirim_sure = 2.2


func _process(delta: float) -> void:
	var ekran := get_viewport().get_visible_rect().size
	mini_harita.position = Vector2(ekran.x - mini_harita.size.x - 16, 16)
	pusula.position = Vector2.ZERO
	pusula.size = ekran
	ust_tuslar.position = Vector2(mini_harita.position.x - ust_tuslar.size.x - 12, 16)
	eylem.position = Vector2(ekran.x - eylem.size.x - 30, ekran.y - eylem.size.y - 40)
	var sag_bosluk: float = oyun.panel_genisligi() if oyun != null else 0.0
	bildirim.size = Vector2(ekran.x - sag_bosluk, 40)
	bildirim.position = Vector2(0, 80)   # üst tuşların (16-68) altında: dört tuşla çakışmasın
	if _bildirim_sure > 0.0:
		_bildirim_sure -= delta
		bildirim.modulate.a = clampf(_bildirim_sure, 0.0, 1.0)
	else:
		bildirim.modulate.a = 0.0


## Dokunulan nokta bir arayüz öğesinin üstünde mi?
func ekran_dolu(p: Vector2) -> bool:
	if Rect2(tuslar.position, tuslar.size).has_point(p):
		return true
	if Rect2(mini_harita.position, mini_harita.size).has_point(p):
		return true
	if ust_tuslar.visible and Rect2(ust_tuslar.position, ust_tuslar.size).has_point(p):
		return true
	if eylem.visible and Rect2(eylem.position, eylem.size).has_point(p):
		return true
	if joystick.visible and p.distance_to(joystick.merkez) < 170.0:
		return true
	if Rect2(gostergeler.position, gostergeler.size).has_point(p):
		return true
	return false
