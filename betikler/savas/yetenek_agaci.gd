extends Control
## YETENEK AĞACI paneli (G20). Sol: kaptan + mürettebat listesi (seviye, puan). Sağ: seçilenin aktif/pasif yeteneği ve
## 3 dal × 3 kademe; sıradaki kademeye dokununca 1 yetenek puanı harcanır (Yetenekler.puan_harca, kayda yazılır).
## Savaş sonu kartından ("Yetenek Ağacı") ya da oyun menüsünden (oyun.menu_ac("yetenek")) açılır.

signal kapandi

const Yet := preload("res://betikler/savas/yetenekler.gd")
const Rpg := preload("res://betikler/durum/rpg.gd")
const KG := preload("res://betikler/karakter_gorunum.gd")
const V := preload("res://betikler/varlik.gd")
const YAZI := Color(1.0, 0.95, 0.84)
const SOLUK := Color(0.85, 0.78, 0.65)
const KOYU := Color(0.1, 0.06, 0.04)
const BONUS_AD := {"saldiri": "Saldırı", "savunma": "Savunma", "hiz": "Hız", "kirmizi": "Kırmızı", "mavi": "Mavi", "yesil": "Yeşil",
	"sari": "Sarı", "mor": "Mor", "aktif": "Yetenek gücü", "bekleme": "Bekleme", "ek_tas": "Ek taş", "kaptan_sarj": "Kaptan gücü dolumu"}

var uyeler: Array = []
var secili := 0
var _tuslar: Array = []
var _zaman := 0.0
var son_mesaj := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 0
	offset_top = 0
	offset_right = 0
	offset_bottom = 0


func kur(kaptan: Dictionary, kadro: Array) -> void:
	uyeler = [kaptan]
	for u in kadro:
		if str(u.get("durum", "")) != "olu":
			uyeler.append(u)
	for u in uyeler:
		if not u.has("seviye"):
			u.seviye = 1
		Yet.agac_yenile(u)
	queue_redraw()


func _process(delta: float) -> void:
	_zaman += delta
	queue_redraw()


## Bonus sözlüğünü okunur metne çevirir: {"kirmizi": 0.05} → "Kırmızı +%5"
static func bonus_metni(b: Dictionary) -> String:
	var p: Array = []
	for k in b:
		var v := float(b[k])
		var ad: String = BONUS_AD.get(k, k)
		if k in ["saldiri", "savunma", "hiz", "ek_tas"]:
			p.append("%s +%d" % [ad, int(v)])
		elif k == "bekleme":
			p.append("%s -%.1f sn" % [ad, v])
		else:
			p.append("%s +%%%d" % [ad, int(round(v * 100.0))])
	return ", ".join(p)


## Seçili üyenin dalına puan harcar (dokunuş ya da deneme).
func harca(dal_id: String) -> bool:
	if secili < 0 or secili >= uyeler.size():
		return false
	var u: Dictionary = uyeler[secili]
	var e := Yet.harca_engel(u, dal_id)
	if e != "":
		son_mesaj = {"puan yok": "Yetenek puanı yok — savaş kazanıp seviye atla", "dal dolu": "Bu dal tamamlandı"}.get(e, e)
		return false
	Yet.puan_harca(u, dal_id)
	son_mesaj = "%s güçlendi!" % ("Kaptan" if u.get("sinif", "") == "kaptan" else str(u.ad))
	var s := get_tree().get_first_node_in_group("ses") if is_inside_tree() else null
	if s != null:
		s.cal("enerji", -6.0)
	return true


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		for t in _tuslar:
			if (t[0] as Rect2).has_point(event.position):
				var ad: String = t[1]
				if ad == "kapat":
					kapandi.emit()
					queue_free()
				elif ad.begins_with("uye:"):
					secili = int(ad.substr(4))
					son_mesaj = ""
				elif ad.begins_with("dal:"):
					harca(ad.substr(4))
				return


func _metin(p: Vector2, s: String, boy: int, renk := YAZI, kontur := false) -> void:
	var f := ThemeDB.fallback_font
	if kontur:
		draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, boy, 4, Color(0.08, 0.04, 0.02, renk.a))
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, boy, renk)


## Uzun metni genişliğe göre satırlara böler.
func _sarili(p: Vector2, s: String, boy: int, gen: float, renk := SOLUK) -> float:
	var f := ThemeDB.fallback_font
	var satir := ""
	var y := p.y
	for kelime in s.split(" "):
		var dene := kelime if satir == "" else satir + " " + kelime
		if f.get_string_size(dene, HORIZONTAL_ALIGNMENT_LEFT, -1, boy).x > gen and satir != "":
			_metin(Vector2(p.x, y), satir, boy, renk)
			y += boy + 4
			satir = kelime
		else:
			satir = dene
	if satir != "":
		_metin(Vector2(p.x, y), satir, boy, renk)
		y += boy + 4
	return y


func _kutu(r: Rect2, renk: Color, kenar: Color, yaricap := 10) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = renk
	sb.border_color = kenar
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(yaricap)
	draw_style_box(sb, r)


func _draw() -> void:
	_tuslar.clear()
	var g := size if size.x > 100 else Vector2(1280, 720)
	draw_rect(Rect2(Vector2.ZERO, g), Color(0, 0, 0, 0.6))
	var pr := Rect2(g.x / 2.0 - 600, 30, 1200, 660)
	_kutu(pr, Color(0.17, 0.11, 0.07, 0.98), Color(0.9, 0.7, 0.35), 16)
	_metin(pr.position + Vector2(24, 44), "YETENEK AĞACI", 30, Color(1, 0.85, 0.35), true)
	_metin(pr.position + Vector2(300, 42), "Savaş kazandıkça deneyim → seviye → yetenek puanı. Sıradaki kademeye dokun.", 16, SOLUK)
	var kr := Rect2(pr.end.x - 140, pr.position.y + 14, 120, 44)
	_kutu(kr, Color(0.4, 0.2, 0.12), Color(0.95, 0.75, 0.4))
	_metin(kr.position + Vector2(26, 30), "Kapat", 20, YAZI, true)
	_tuslar.append([kr, "kapat"])
	# Sol: üye listesi
	var lh := minf(64.0, 560.0 / maxf(1.0, uyeler.size()))
	for i in uyeler.size():
		var u: Dictionary = uyeler[i]
		var r := Rect2(pr.position.x + 16, pr.position.y + 74 + i * lh, 300, lh - 6)
		_kutu(r, Color(0.32, 0.22, 0.1) if i == secili else Color(0.22, 0.15, 0.09), Color(1, 0.85, 0.4) if i == secili else Color(0.5, 0.35, 0.2), 8)
		var kaptan_mi := str(u.get("sinif", "")) == "kaptan"
		KG.ciz(self, u, Vector2(r.position.x + 26, r.end.y - 4), Vector2(1, 0.5), 0.0, false, clampf(lh / 70.0, 0.5, 0.85), _zaman + i, "", kaptan_mi)
		_metin(Vector2(r.position.x + 56, r.position.y + 22), ("Kaptan" if kaptan_mi else str(u.ad)), 17, YAZI, true)
		_metin(Vector2(r.position.x + 56, r.position.y + 40), "%s · Sv %d" % [Rpg.sinif_adi(str(u.sinif)), int(u.get("seviye", 1))], 13, SOLUK)
		var pn := int(u.get("puan", 0))
		if pn > 0:
			var pa := 0.6 + 0.4 * sin(_zaman * 6.0)
			_metin(Vector2(r.end.x - 70, r.position.y + 22), "%d puan" % pn, 15, Color(1, 0.9, 0.35, pa), true)
		_tuslar.append([r, "uye:%d" % i])
	if secili >= uyeler.size():
		return
	var u: Dictionary = uyeler[secili]
	var sx := pr.position.x + 340
	var sy := pr.position.y + 80
	var sinif := Yet.agac_sinifi(u)
	var sonraki := Yet.seviye_esigi(int(u.get("seviye", 1)) + 1)
	_metin(Vector2(sx, sy + 10), "%s — Seviye %d  (deneyim %d / %d)  ·  Puan: %d" % ["Kaptan" if sinif == "kaptan" else str(u.ad),
		int(u.get("seviye", 1)), int(u.get("deneyim", 0)), sonraki, int(u.get("puan", 0))], 20, Color(1, 0.88, 0.5), true)
	# Aktif + pasif
	var ay := sy + 40
	if sinif == "kaptan":
		var kg_id := Yet.kaptan_gucu_sec(u)
		var kg := Yet.kaptan_gucu(kg_id)
		_metin(Vector2(sx, ay + 14), "Kaptan gücü: %s" % str(kg.get("ad", "")), 17, Color(1, 0.85, 0.3), true)
		ay = _sarili(Vector2(sx + 16, ay + 36), str(kg.get("aciklama", "")), 15, 800.0)
	else:
		var a := Yet.uye_aktif(u)
		_metin(Vector2(sx, ay + 14), "Aktif: %s (bekleme %.0f sn)" % [str(a.get("ad", "")), float(a.get("bekleme", 8))], 17, Color(1, 0.85, 0.3), true)
		ay = _sarili(Vector2(sx + 16, ay + 36), str(a.get("aciklama", "")), 15, 800.0)
		var p := Yet.pasif(str(u.sinif))
		_metin(Vector2(sx, ay + 12), "Pasif: %s" % str(p.get("ad", "")), 17, Color(0.6, 0.85, 1), true)
		ay = _sarili(Vector2(sx + 16, ay + 34), str(p.get("aciklama", "")), 15, 800.0)
	# Dallar
	var ds := Yet.dallar(sinif)
	var dy := maxf(ay + 16, sy + 210)
	var dw := (pr.end.x - sx - 20) / maxf(1.0, ds.size())
	var ag: Dictionary = u.get("agac", {})
	for di in ds.size():
		var d: Dictionary = ds[di]
		var x := sx + di * dw
		var acik := int(ag.get(str(d.id), 0))
		_metin(Vector2(x + 6, dy + 18), str(d.ad), 19, YAZI, true)
		var ks: Array = d.kademeler
		for k in ks.size():
			var r := Rect2(x + 6, dy + 32 + k * 86, dw - 22, 74)
			var durum := "kilitli"
			if k < acik:
				durum = "acik"
			elif k == acik:
				durum = "sirada"
			var arka := Color(0.2, 0.36, 0.2) if durum == "acik" else (Color(0.34, 0.26, 0.1) if durum == "sirada" else Color(0.14, 0.1, 0.07))
			var kenar := Color(0.5, 1, 0.5) if durum == "acik" else (Color(1, 0.85, 0.35) if durum == "sirada" else Color(0.35, 0.28, 0.2))
			if durum == "sirada" and int(u.get("puan", 0)) > 0:
				kenar = Color(1, 0.9, 0.4, 0.6 + 0.4 * sin(_zaman * 6.0))
			_kutu(r, arka, kenar, 8)
			_metin(r.position + Vector2(10, 24), "Kademe %d" % (k + 1), 15, kenar, true)
			_metin(r.position + Vector2(10, 50), bonus_metni(ks[k]), 15, YAZI if durum != "kilitli" else SOLUK)
			if durum == "acik":
				_metin(r.position + Vector2(r.size.x - 34, 24), "✓", 18, Color(0.6, 1, 0.6), true)
			if durum == "sirada":
				_tuslar.append([r, "dal:%s" % str(d.id)])
	if son_mesaj != "":
		_metin(Vector2(sx, pr.end.y - 22), son_mesaj, 18, Color(1, 0.9, 0.45), true)
