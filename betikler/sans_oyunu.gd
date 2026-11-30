extends Control
## ŞANS OYUNU (G10, 30 Kasım) — meyhane zar oyunu "Gemi, Kaptan, Tayfa" (eski bir denizci oyunu; kurallar özgün anlatım).
## 5 zar, en çok 3 atış. Önce 6 (Gemi), sonra 5 (Kaptan), sonra 4 (Tayfa) SIRAYLA ayrılır; üçü tamamlanınca kalan 2 zar
## KARGO'dur. Atış hakkı kaldıysa oyuncu kargoyu tutabilir ya da yalnız iki kargo zarını yeniden atabilir. Gemisi
## olmayanın kargosu 0'dır. Büyük kargo kazanır, ödeme 1:1. Masa seviyesi (veri/ekonomi.json sans_oyunu.masalar):
##   caylak: eşitlik berabere, NPC basit oynar  |  orta: eşit kargo masanın  |  usta: eşit kargo masanın, NPC eşitte durur.
## NPC İKİNCİ atar ve oyuncunun sonucunu bilir (adil ama akıllı: geçince durur, gerideyse atar). Zar GERÇEKTEN rastgele
## (RandomNumberGenerator.randomize, sonuç önceden belirlenmez). Kolay modda masa bir kademe yumuşar.
## Deneme: el_simule 1000 el → oyuncu kazanma oranı (beraberlikler hariç) hedef %40-50, kolayda ≤ %55.

signal bitti(net: int, eller: int)

const Rpg := preload("res://betikler/durum/rpg.gd")
const SIRA := [6, 5, 4]
const ADLAR := {6: "Gemi", 5: "Kaptan", 4: "Tayfa"}

var oyun: Node
var npc_ad := "Kumarbaz"
var seviye := "orta"
var masa := {}
var bahis := 10
var net := 0
var eller := 0
var asama := "bahis"        # bahis | oyuncu | npc | son
var oyuncu_el := {}
var npc_el := {}
var sonuc := ""
var _rng := RandomNumberGenerator.new()
var _tuslar: Array = []
var _zaman := 0.0
var _anim := 0.0             # zar yuvarlanma süresi
var _npc_sayac := 0.0
var _mesaj := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rng.randomize()


## Masa kurulumu. sev: caylak | orta | usta. kolay modda bir kademe yumuşar.
func ac(o: Node, ad: String, sev: String) -> void:
	oyun = o
	npc_ad = ad
	seviye = etkin_seviye(sev, Rpg.zorluk == "kolay")
	masa = masa_bilgisi(sev)
	bahis = int(masa.get("min", 10))
	asama = "bahis"


static func masa_bilgisi(sev: String) -> Dictionary:
	return Rpg.veri("ekonomi").get("sans_oyunu", {}).get("masalar", {}).get(sev, {"ad": "Masa", "min": 10, "max": 60, "esitlik": "ev"})


static func etkin_seviye(sev: String, kolay: bool) -> String:
	if not kolay:
		return sev
	return {"usta": "orta", "orta": "caylak"}.get(sev, "caylak")


# --- Kurallar (statik: denemeler ve NPC aynı kodu kullanır) ------------------------------------------

static func yeni_el() -> Dictionary:
	return {"zarlar": [0, 0, 0, 0, 0], "tutulan": [], "kargo": -1, "atis": 0, "bitti": false}


## Bir atış: tutulmayan zarlar atılır, sıradaki 6-5-4 ayrılır; üçü tamamsa kargo hesaplanır.
## Kargo varken atış yalnız iki kargo zarını yeniler.
static func at(el: Dictionary, rng: RandomNumberGenerator) -> void:
	if el.bitti or int(el.atis) >= 3:
		return
	el.atis = int(el.atis) + 1
	var tut: Array = el.tutulan
	var serbest: Array = []
	for i in 5 - tut.size():
		serbest.append(rng.randi_range(1, 6))
	if tut.size() < 3:
		for need in SIRA:
			if tut.has(need):
				continue
			if serbest.has(need):
				serbest.erase(need)
				tut.append(need)
			else:
				break
	el.zarlar = tut + serbest
	if tut.size() == 3:
		el.kargo = int(serbest[0]) + int(serbest[1])
	if int(el.atis) >= 3:
		el.bitti = true


static func puan(el: Dictionary) -> int:
	return maxi(0, int(el.kargo))


## Oyuncu için akıllı strateji (deneme simülasyonu): 2 atış kaldıysa 8+, 1 kaldıysa 7+ kargoyu tut.
static func oyuncu_dur_mu(el: Dictionary) -> bool:
	if int(el.kargo) < 0:
		return false
	var kalan := 3 - int(el.atis)
	return int(el.kargo) >= (8 if kalan >= 2 else 7)


## NPC kararı (ikinci atar, oyuncunun puanını bilir).
static func npc_dur_mu(el: Dictionary, hedef: int, sev: String) -> bool:
	if int(el.kargo) < 0:
		return false
	var k := int(el.kargo)
	match sev:
		"caylak":
			return k >= 7
		"usta":
			return k >= hedef   # eşitlik masanın → eşitte de durur
		_:
			return k > hedef or (k == hedef and 3 - int(el.atis) == 0)


## Sonuç: kazandi | kaybetti | berabere (oyuncu açısından).
static func karsilastir(o: int, n: int, esitlik: String) -> String:
	if o > n:
		return "kazandi"
	if o < n:
		return "kaybetti"
	if o == 0 or esitlik == "berabere":
		return "berabere"
	return "kaybetti"


## Tek el (oyuncu akıllı stratejiyle) — denemeler için.
static func el_oyna(rng: RandomNumberGenerator, sev: String, esitlik: String) -> String:
	var o := yeni_el()
	while not o.bitti:
		at(o, rng)
		if oyuncu_dur_mu(o):
			break
	var n := yeni_el()
	while not n.bitti:
		at(n, rng)
		if npc_dur_mu(n, puan(o), sev):
			break
	return karsilastir(puan(o), puan(n), esitlik)


## n el simülasyonu. Dönüş: {kazandi, kaybetti, berabere, oran (beraberlik hariç)}
static func el_simule(n: int, sev: String, kolay := false, tohum := -1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	if tohum >= 0:
		rng.seed = tohum
	else:
		rng.randomize()
	var s := etkin_seviye(sev, kolay)
	var esitlik := str(masa_bilgisi(s).get("esitlik", "ev"))
	var r := {"kazandi": 0, "kaybetti": 0, "berabere": 0}
	for i in n:
		r[el_oyna(rng, s, esitlik)] += 1
	r["oran"] = float(r.kazandi) / maxf(1.0, float(r.kazandi + r.kaybetti))
	return r


# --- Oynanış --------------------------------------------------------------------------------------

func _process(d: float) -> void:
	_zaman += d
	_anim = maxf(0.0, _anim - d)
	if asama == "npc" and _anim <= 0.0:
		_npc_sayac -= d
		if _npc_sayac <= 0.0:
			_npc_adim()
	queue_redraw()


func eylem(e: String) -> void:
	if _anim > 0.0:
		return
	match e:
		"eksi":
			bahis = maxi(int(masa.min), bahis - _adim_bahis())
		"arti":
			bahis = mini(mini(int(masa.max), int(oyun.altin) if oyun != null else int(masa.max)), bahis + _adim_bahis())
		"at":
			if asama == "bahis":
				if oyun != null and int(oyun.altin) < bahis:
					_mesaj = "Kesende yeterli altın yok!"
					return
				if oyun != null:
					oyun.altin -= bahis   # bahis masaya konur
				oyuncu_el = yeni_el()
				npc_el = yeni_el()
				asama = "oyuncu"
				_mesaj = ""
			if asama == "oyuncu":
				at(oyuncu_el, _rng)
				_anim = 0.55
				_ses("zar")
				if oyuncu_el.bitti:
					_npc_basla()
		"dur":
			if asama == "oyuncu" and int(oyuncu_el.kargo) >= 0:
				oyuncu_el.bitti = true
				_npc_basla()
		"tekrar":
			if asama == "son":
				asama = "bahis"
				bahis = clampi(bahis, int(masa.min), int(masa.max))
				oyuncu_el = {}
				npc_el = {}
		"kalk":
			if asama == "bahis" or asama == "son":
				bitti.emit(net, eller)
				queue_free()


func _adim_bahis() -> int:
	return 5 if int(masa.max) <= 60 else 25


func _npc_basla() -> void:
	asama = "npc"
	_npc_sayac = 0.9


func _npc_adim() -> void:
	if npc_el.bitti or npc_dur_mu(npc_el, puan(oyuncu_el), seviye) and int(npc_el.atis) > 0:
		_bitir()
		return
	at(npc_el, _rng)
	_anim = 0.55
	_npc_sayac = 0.8
	_ses("zar")


func _bitir() -> void:
	asama = "son"
	eller += 1
	sonuc = karsilastir(puan(oyuncu_el), puan(npc_el), str(masa.get("esitlik", "ev")))
	if oyun != null:
		if sonuc == "kazandi":
			oyun.altin += bahis * 2
			net += bahis
		elif sonuc == "berabere":
			oyun.altin += bahis
		else:
			net -= bahis
	_ses("altin" if sonuc == "kazandi" else "tik")


func _ses(ad: String) -> void:
	var s := get_tree().get_first_node_in_group("ses") if is_inside_tree() else null
	if s != null:
		s.cal(ad, -6.0)


# --- Çizim (fare + dokunmatik) ---------------------------------------------------------------------

func _gui_input(e: InputEvent) -> void:
	var p := Vector2.INF
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		p = e.position
	elif e is InputEventScreenTouch and e.pressed:
		p = e.position
	if p == Vector2.INF:
		return
	accept_event()
	for t in _tuslar:
		if (t[0] as Rect2).has_point(p):
			eylem(str(t[1]))
			return


func _draw() -> void:
	_tuslar.clear()
	var g := size
	var f := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, g), Color(0, 0, 0, 0.5))
	var m := Rect2(g.x / 2.0 - 520, 50, 1040, 620)
	draw_rect(m.grow(14), Color(0.32, 0.18, 0.08))
	draw_rect(m.grow(6), Color(0.55, 0.34, 0.14))
	draw_rect(m, Color(0.1, 0.36, 0.2))
	for i in 9:
		draw_line(m.position + Vector2(0, 60 + i * 64), m.position + Vector2(m.size.x, 60 + i * 64), Color(1, 1, 1, 0.025), 2.0)
	_yazi(Vector2(m.position.x + 30, m.position.y + 44), "%s — %s" % [str(masa.get("ad", "Masa")), npc_ad], 28, Color(1, 0.88, 0.45))
	_yazi(Vector2(m.end.x - 260, m.position.y + 44), "Kese: %d altın" % (int(oyun.altin) if oyun != null else 0), 22, Color(1, 0.9, 0.5))
	_yazi(Vector2(m.position.x + 30, m.position.y + 78), "Gemi (6) → Kaptan (5) → Tayfa (4) sırayla; kalan iki zar KARGO. Büyük kargo kazanır. 3 atış hakkın var.", 17, Color(0.9, 0.95, 0.85))
	var bilgi := "Eşitlikte bahis geri" if str(masa.get("esitlik", "")) == "berabere" else "Eşit kargo masanındır"
	_yazi(Vector2(m.position.x + 30, m.position.y + 102), "Bahis %d-%d altın · %s · Kazanırsan bahsin kadar alırsın" % [int(masa.get("min", 0)), int(masa.get("max", 0)), bilgi], 16, Color(0.8, 0.88, 0.78))
	# Oyuncu ve NPC zarları
	_el_ciz(Vector2(m.position.x + 60, m.position.y + 150), "Sen", oyuncu_el, asama == "oyuncu")
	_el_ciz(Vector2(m.position.x + 60, m.position.y + 320), npc_ad, npc_el, asama == "npc")
	# Alt: bahis ve tuşlar
	var y := m.end.y - 90
	if asama == "bahis":
		_tus(Rect2(m.position.x + 40, y, 60, 56), "−", "eksi", Color(0.4, 0.2, 0.12))
		_yazi(Vector2(m.position.x + 118, y + 38), "Bahis: %d" % bahis, 26, Color(1, 0.92, 0.6))
		_tus(Rect2(m.position.x + 290, y, 60, 56), "+", "arti", Color(0.2, 0.4, 0.15))
		_tus(Rect2(m.end.x - 430, y, 200, 56), "Zar At!", "at", Color(0.6, 0.35, 0.1))
		_tus(Rect2(m.end.x - 210, y, 170, 56), "Masadan Kalk", "kalk", Color(0.3, 0.22, 0.18))
	elif asama == "oyuncu":
		var kalan := 3 - int(oyuncu_el.atis)
		_yazi(Vector2(m.position.x + 40, y + 38), "Bahis %d · Kalan atış: %d" % [bahis, kalan], 22, Color(1, 0.92, 0.6))
		_tus(Rect2(m.end.x - 430, y, 200, 56), "Kargoyu At" if int(oyuncu_el.kargo) >= 0 else "Zar At!", "at", Color(0.6, 0.35, 0.1))
		if int(oyuncu_el.kargo) >= 0:
			_tus(Rect2(m.end.x - 210, y, 170, 56), "Dur (%d)" % int(oyuncu_el.kargo), "dur", Color(0.2, 0.42, 0.2))
	elif asama == "npc":
		_yazi(Vector2(m.position.x + 40, y + 38), "%s düşünüyor..." % npc_ad, 24, Color(1, 0.92, 0.6))
	else:
		var r: String = {"kazandi": "KAZANDIN! +%d altın" % bahis, "kaybetti": "Kaybettin. -%d altın" % bahis, "berabere": "Berabere — bahis geri"}.get(sonuc, "")
		_yazi(Vector2(m.position.x + 40, y + 38), r, 28, Color(1, 0.85, 0.3) if sonuc == "kazandi" else Color(1, 0.6, 0.5))
		_tus(Rect2(m.end.x - 430, y, 200, 56), "Bir El Daha", "tekrar", Color(0.6, 0.35, 0.1))
		_tus(Rect2(m.end.x - 210, y, 170, 56), "Masadan Kalk", "kalk", Color(0.3, 0.22, 0.18))
	if _mesaj != "":
		_yazi(Vector2(m.position.x + 420, y - 14), _mesaj, 18, Color(1, 0.6, 0.5))
	_yazi(Vector2(m.end.x - 260, m.position.y + 140), "Bu oturum: %s%d" % ["+" if net >= 0 else "", net], 18, Color(0.9, 0.95, 0.85))


func _el_ciz(o: Vector2, ad: String, el: Dictionary, sirada: bool) -> void:
	_yazi(o + Vector2(0, -4), ad + ("  ◀" if sirada else ""), 22, Color(1, 1, 0.9))
	if el.is_empty():
		_yazi(o + Vector2(0, 60), "—", 22, Color(1, 1, 1, 0.5))
		return
	var tut: Array = el.tutulan
	for i in 5:
		var r := Rect2(o + Vector2(i * 96, 14), Vector2(80, 80))
		var deger: int = int(el.zarlar[i]) if i < (el.zarlar as Array).size() else 0
		var tutuldu := i < tut.size()
		if _anim > 0.0 and sirada and not tutuldu:
			deger = 1 + int(_zaman * 23.0 + i * 3) % 6
			r.position += Vector2(sin(_zaman * 40.0 + i) * 4.0, cos(_zaman * 35.0 + i) * 4.0)
		_zar_ciz(r, deger, tutuldu)
		if tutuldu:
			_yazi(r.position + Vector2(8, 100), str(ADLAR.get(int(tut[i]), "")), 16, Color(1, 0.85, 0.35))
	var dur := "Gemi yok" if int(el.kargo) < 0 else "Kargo: %d" % int(el.kargo)
	_yazi(o + Vector2(500, 64), "%s · atış %d/3" % [dur, int(el.atis)], 22, Color(1, 0.92, 0.6))


func _zar_ciz(r: Rect2, deger: int, tutuldu: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.98, 0.96, 0.9) if deger > 0 else Color(1, 1, 1, 0.15)
	sb.set_corner_radius_all(14)
	sb.border_color = Color(1, 0.8, 0.2) if tutuldu else Color(0.3, 0.2, 0.12)
	sb.set_border_width_all(5 if tutuldu else 2)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	draw_style_box(sb, r)
	if deger <= 0:
		return
	var c := r.get_center()
	var a := r.size.x * 0.26
	var noktalar := {1: [Vector2.ZERO], 2: [Vector2(-1, -1), Vector2(1, 1)], 3: [Vector2(-1, -1), Vector2.ZERO, Vector2(1, 1)],
		4: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)], 5: [Vector2(-1, -1), Vector2(1, -1), Vector2.ZERO, Vector2(-1, 1), Vector2(1, 1)],
		6: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)]}
	for n in noktalar.get(deger, []):
		draw_circle(c + n * a, r.size.x * 0.085, Color(0.7, 0.1, 0.1) if deger == 1 else Color(0.12, 0.1, 0.1))


func _tus(r: Rect2, metin: String, e: String, renk: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = renk
	sb.set_corner_radius_all(12)
	sb.border_color = Color(0.95, 0.8, 0.45)
	sb.set_border_width_all(3)
	draw_style_box(sb, r)
	var f := ThemeDB.fallback_font
	var w := f.get_string_size(metin, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(f, r.get_center() + Vector2(-w / 2.0, 8), metin, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.97, 0.88))
	_tuslar.append([r, e])


func _yazi(p: Vector2, s: String, boy: int, renk: Color) -> void:
	var f := ThemeDB.fallback_font
	draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, boy, 5, Color(0.05, 0.08, 0.04, 0.85))
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, boy, renk)
