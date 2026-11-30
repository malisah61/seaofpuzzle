extends CanvasLayer
## KONUŞMA SİSTEMİ — veri/diyaloglar.json'dan dallanan konuşmalar.
## Dinamikler: NPC'nin dostluğu (0-100) selamı ve seçenekleri değiştirir; seçimler dostluğu artırıp azaltır,
## görev başlatır, altın/jeton verir ya da mini oyun (eşleştirme / tetris) açar. Önemli replikler Speko ile
## Türkçe seslendirildi (varliklar/ses/konusma). Metin daktilo gibi akar; dokununca tamamlanır.

signal etki_istendi(etki: String, npc: String)
signal oyun_istendi(npc: String, oyun: Dictionary)
signal kapandi(npc: String)

const V := preload("res://betikler/varlik.gd")
const Karakter := preload("res://betikler/karakter.gd")
const HIZ := 45.0              # harf / saniye

var oyun: Node
var veri := {}
var acik := false
var npc := ""
var dugum := {}
var dugum_ad := ""
var degiskenler := {}
var _metin := ""
var _gorunen := 0.0
var _secenekler: Array = []
var _panel: Control
var _zaman := 0.0


class KonusmaPaneli extends Control:
	var d: Node

	func _draw() -> void:
		d.ciz(self)

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			d.tikla(e.position)


func _ready() -> void:
	layer = 15
	var f := FileAccess.open("res://veri/diyaloglar.json", FileAccess.READ)
	if f != null:
		var j = JSON.parse_string(f.get_as_text())
		if j is Dictionary:
			veri = j
	birlestir(veri, _json_oku("res://veri/npc_konusma.json"))
	_panel = KonusmaPaneli.new()
	_panel.d = self
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.visible = false
	add_child(_panel)


static func _json_oku(yol: String) -> Dictionary:
	var f := FileAccess.open(yol, FileAccess.READ)
	if f == null:
		return {}
	var j = JSON.parse_string(f.get_as_text())
	return j if j is Dictionary else {}


## G14: veri/npc_konusma.json'u diyaloglar.json'un üstüne ekler (yeni NPC'ler tam kayıt; var olanlara
## dugumler eklenir, secenek_ekle seçenekleri vedadan önce, giris_ekle girişlerin başına, ortam_ekle sona).
static func birlestir(v: Dictionary, ek: Dictionary) -> void:
	for id in ek:
		if str(id).begins_with("_"):
			if not v.has(id):
				v[id] = ek[id]
			continue
		var e: Dictionary = ek[id]
		if not v.has(id):
			v[id] = e.duplicate(true)
			continue
		var n: Dictionary = v[id]
		for dk in e.get("dugumler", {}):
			n.dugumler[dk] = e.dugumler[dk]
		for dk in e.get("secenek_ekle", {}):
			if not n.dugumler.has(dk):
				continue
			var l: Array = n.dugumler[dk].get("secenekler", [])
			var yer := maxi(0, l.size() - 1)
			for s in e.secenek_ekle[dk]:
				l.insert(yer, s)
				yer += 1
			n.dugumler[dk]["secenekler"] = l
		if e.has("giris_ekle"):
			n["giris"] = (e.giris_ekle as Array) + (n.get("giris", []) as Array)
		if e.has("ortam_ekle"):
			n["ortam"] = (n.get("ortam", []) as Array) + (e.ortam_ekle as Array)
		for k in ["ad", "kisa", "kiyafet"]:
			if e.has(k):
				n[k] = e[k]


func npc_adi(id: String) -> String:
	if not veri.has(id):
		return id
	return _yerlestir(str(veri[id].get("ad", id)))


func ortam_sozu(id: String) -> String:
	if not veri.has(id):
		return ""
	var l: Array = veri[id].get("ortam", [])
	return "" if l.is_empty() else str(l[randi() % l.size()])


## Konuşmayı açar. baslangic boşsa "giris" koşullarından ilk uyan seçilir.
func ac(id: String, baslangic := "", degisken := {}) -> void:
	if not veri.has(id):
		return
	npc = id
	degiskenler = degisken
	acik = true
	_panel.visible = true
	if baslangic == "":
		baslangic = "son"
		for g in veri[id].get("giris", []):
			if _kosul_tamam(str(g.get("kosul", ""))):
				baslangic = str(g.git)
				break
	_git(baslangic)


func kapat() -> void:
	if not acik:
		return
	acik = false
	_panel.visible = false
	var eski := npc
	npc = ""
	kapandi.emit(eski)


func _git(ad: String) -> void:
	if ad == "son" or not veri[npc].dugumler.has(ad):
		kapat()
		return
	dugum_ad = ad
	dugum = veri[npc].dugumler[ad]
	if dugum.has("oyun"):
		var o: Dictionary = dugum.oyun
		var id := npc
		acik = false
		_panel.visible = false
		npc = ""
		oyun_istendi.emit(id, o)
		return
	for e in dugum.get("etki", []):
		etki_istendi.emit(str(e), npc)
	_metin = _yerlestir(str(dugum.get("metin", "")))
	_gorunen = 0.0
	_secenekler.clear()
	for s in dugum.get("secenekler", []):
		if _kosul_tamam(str(s.get("kosul", ""))):
			_secenekler.append(s)
	if dugum.has("ses"):
		var ses := get_tree().get_first_node_in_group("ses")
		if ses != null and ses.has_method("konus"):
			ses.konus(str(dugum.ses))
	if dugum.has("duygu") and oyun != null:
		oyun.npc_duygu(npc, str(dugum.duygu))


func _yerlestir(m: String) -> String:
	for k in degiskenler:
		m = m.replace("{" + str(k) + "}", str(degiskenler[k]))
	return m


## Koşul dili: "dostluk>=40", "dostluk<15", "altin>=10", "gorev:kara_marti=aktif"
func _kosul_tamam(k: String) -> bool:
	if k == "" or oyun == null:
		return true
	if k.find("&") >= 0:
		for parca in k.split("&"):
			if not _kosul_tamam(parca.strip_edges()):
				return false
		return true
	if k.begins_with("gorev:"):
		var p := k.substr(6).split("=")
		return oyun.gorev_durumu(p[0]) == p[1]
	for op in [">=", "<=", ">", "<"]:
		var i := k.find(op)
		if i > 0:
			var ad := k.substr(0, i)
			var deger := float(k.substr(i + op.length()))
			var v := 0.0
			if ad == "dostluk":
				v = oyun.dostluk(npc)
			elif ad == "altin":
				v = oyun.altin
			elif oyun.has_method("kosul_degeri"):
				v = oyun.kosul_degeri(ad)
			match op:
				">=":
					return v >= deger
				"<=":
					return v <= deger
				">":
					return v > deger
				"<":
					return v < deger
	return true


func secenek_sec(i: int) -> void:
	if i < 0 or i >= _secenekler.size():
		return
	var s: Dictionary = _secenekler[i]
	var ses := get_tree().get_first_node_in_group("ses")
	if ses != null:
		ses.cal("tik", -6.0)
	for e in s.get("etki", []):
		etki_istendi.emit(str(e), npc)
	if not acik:
		return   # etki konuşmayı kapattıysa (savaş başladı gibi)
	_git(str(s.get("git", "son")))


func _process(delta: float) -> void:
	if not acik:
		return
	_zaman += delta
	_gorunen = minf(float(_metin.length()), _gorunen + delta * HIZ)
	_panel.queue_redraw()


func _cerceve(ekran: Vector2) -> Rect2:
	return Rect2(16, ekran.y - 262, ekran.x - 32, 248)


func _secenek_rect(ekran: Vector2, i: int) -> Rect2:
	var r := _cerceve(ekran)
	var n := maxi(1, _secenekler.size())
	var h := minf(46.0, (r.size.y - 24.0) / n - 6.0)
	return Rect2(r.end.x - 480, r.position.y + 14 + i * (h + 6), 466, h)


func tikla(p: Vector2) -> void:
	var ekran := _panel.get_viewport_rect().size
	if _gorunen < _metin.length():
		_gorunen = _metin.length()   # önce metni tamamla
		return
	if dugum.has("git_otomatik"):
		_git(str(dugum.git_otomatik))
		return
	if _secenekler.is_empty():
		kapat()
		return
	for i in _secenekler.size():
		if _secenek_rect(ekran, i).has_point(p):
			secenek_sec(i)
			return


func ciz(c: Control) -> void:
	var ekran := c.get_viewport_rect().size
	c.size = ekran
	c.draw_rect(Rect2(Vector2.ZERO, ekran), Color(0, 0, 0, 0.25))
	var r := _cerceve(ekran)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.17, 0.11, 0.07, 0.96)
	sb.border_color = Color(0.85, 0.65, 0.35)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.shadow_size = 10
	sb.shadow_color = Color(0, 0, 0, 0.4)
	c.draw_style_box(sb, r)
	# Portre: parçalı karakter büyütülmüş
	var pr := Rect2(r.position + Vector2(16, 16), Vector2(150, 150))
	c.draw_rect(pr, Color(0.32, 0.5, 0.62))
	c.draw_rect(Rect2(pr.position + Vector2(0, 110), Vector2(150, 40)), Color(0.42, 0.62, 0.35))
	var pid := "dusman" if npc == "korsan" else npc
	if npc != "canavar":
		Karakter.ciz(c, pid, pr.position + Vector2(75, 146), Vector2.DOWN, 0.0, false, 2.5, _zaman)
	else:
		c.draw_circle(pr.get_center(), 50, Color(0.2, 0.6, 0.5))
		c.draw_circle(pr.get_center() + Vector2(-18, -8), 10, Color(1, 0.95, 0.6))
		c.draw_circle(pr.get_center() + Vector2(18, -8), 10, Color(1, 0.95, 0.6))
	c.draw_rect(pr, Color(0.85, 0.65, 0.35), false, 3.0)
	var font := ThemeDB.fallback_font
	c.draw_string(font, r.position + Vector2(182, 44), npc_adi(npc), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 0.85, 0.4))
	# Dostluk göstergesi (konuşma dinamiği)
	if oyun != null and not (npc in ["korsan", "canavar"]):
		var d: float = oyun.dostluk(npc)
		var dr := Rect2(r.position + Vector2(16, 178), Vector2(150, 12))
		c.draw_rect(dr, Color(0, 0, 0, 0.5))
		c.draw_rect(Rect2(dr.position, Vector2(dr.size.x * d / 100.0, dr.size.y)), Color(0.95, 0.4, 0.5).lerp(Color(0.5, 0.9, 0.4), d / 100.0))
		c.draw_string(font, dr.position + Vector2(0, 34), "Dostluk " + _dostluk_adi(d), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.85, 0.78, 0.65))
	# Metin (daktilo)
	var metin := _metin.substr(0, int(_gorunen))
	var gen := r.size.x - 182 - (500 if not _secenekler.is_empty() else 30)
	c.draw_multiline_string(font, r.position + Vector2(182, 84), metin, HORIZONTAL_ALIGNMENT_LEFT, gen, 21, -1, Color(1, 0.95, 0.84))
	if _gorunen >= _metin.length():
		if _secenekler.is_empty() or dugum.has("git_otomatik"):
			var a := 0.5 + 0.5 * sin(_zaman * 5.0)
			c.draw_string(font, r.end - Vector2(150, 18), "Devam >", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.85, 0.4, a))
		else:
			for i in _secenekler.size():
				var sr := _secenek_rect(ekran, i)
				var bs := StyleBoxFlat.new()
				bs.bg_color = Color(0.32, 0.21, 0.12)
				bs.border_color = Color(0.85, 0.65, 0.35)
				bs.set_border_width_all(2)
				bs.set_corner_radius_all(10)
				c.draw_style_box(bs, sr)
				var ms := _yerlestir(str(_secenekler[i].metin))
				c.draw_string(font, sr.position + Vector2(14, sr.size.y / 2.0 + 7), str(i + 1) + ". " + ms, HORIZONTAL_ALIGNMENT_LEFT, sr.size.x - 20, 18, Color(1, 0.95, 0.84))


func _dostluk_adi(d: float) -> String:
	if d < 15:
		return "· küs"
	if d < 40:
		return "· mesafeli"
	if d < 60:
		return "· tanıdık"
	if d < 85:
		return "· dost"
	return "· can dostu"
