extends Node2D
## LİMANLAR VE DENİZ FETHİ (Aşama C) — `veri/limanlar.json` + haritadaki küçük liman adaları.
## Her limanın sahibi var: oyuncu | tarafsiz | kale | korsan (AI korsan kimliği). Sahibi her oyun gününde (dunya_sim.gun_bitti)
## vergiyi alır: oyuncunun limanında vergi liman KASASINA birikir (en çok 10 günlük), limana uğrayınca toplanır; AI korsanın
## limanı vergiyi doğrudan korsanın altınına ekler. Garnizon gücü (1-5) kuşatma savaşının düşman gücüdür.
## Kuşatma: limanın garnizonuyla gemideyken eş zamanlı Match-3 BORDALAMA (G4: kuşatma hep gemiden yapılır). Kazanan limanı alır.
## AI korsanlar da kuşatır (ekranda oynanmaz, dunya_sim.guc_puani ile hızlı sonuç): saldırgan ya da ünlü korsan, limanın
## hakimiyet yarıçapındaysa ve gücü yetiyorsa saldırır; bir korsan en çok 1 liman tutar; batan korsanın limanları tarafsız kalır.
## Haritada her limanın üstünde sahibinin bayrağı (oyuncu altın, korsan kendi bayrak rengi, tarafsız beyaz, kale kırmızı)
## ve sahipli limanlarda hakimiyet halkası çizilir; mini harita da aynı renkleri kullanır. Kayıt: kaydet()/yukle().

signal degisti(liman: Dictionary)

const Rpg := preload("res://betikler/durum/rpg.gd")
const V := preload("res://betikler/varlik.gd")
const K := 64.0
const KASA_GUN := 10                 # kasa en çok bu kadar günlük vergi biriktirir
const MAKS_GARNIZON := 5
const KORSAN_MAKS_LIMAN := 1
const AYAKLANMA := 0.04             # korsan limanında günlük ayaklanma şansı (korsan uzaktaysa)
const KORUMA_GUN := 4                # el değiştiren liman bu kadar gün yeniden kuşatılmaz
const SAHIP_ADLARI := {"oyuncu": "Senin", "tarafsiz": "Tarafsız", "kale": "Kale Muhafızları", "korsan": "Korsan"}

var deniz: Node2D
var sim: Node
var liste: Array = []                 # liman kayıtları
var kolay := true
var istatistik := {"ai_kusatma": 0, "ai_ele_gecirme": 0, "oyuncu_kaybetti": 0, "vergi_oyuncu": 0, "vergi_ai": 0}
var _rng := RandomNumberGenerator.new()


func kur(d: Node2D, s: Node, tohum := 71) -> void:
	deniz = d
	sim = s
	_rng.seed = tohum
	z_index = 6
	var veri: Array = Rpg.veri("limanlar").get("limanlar", [])
	var kucuk_no := 0
	for a in deniz.adalar:
		if not a.liman:
			continue
		var l := {}
		if a.kasaba != null:
			for v in veri:
				if str(v.ad) == str(a.ad):
					l = (v as Dictionary).duplicate(true)
		if l.is_empty():
			# Küçük ada limanı: kasabasız, yalnız denizden yanaşılır.
			# G15: büyük dünyada köy/şehir/kale adaları da liman; adları adanın kendisi (ör. "Yunus Köyü", "Amiral Kalesi")
			kucuk_no += 1
			var tur := str(a.get("tur", "koy"))
			var ad := "%s Limanı" % a.ad if int(a.get("no", 0)) < 32 else str(a.ad)
			for ek in ["İskelesi", "Koyu İskelesi", "Barınağı"]:
				if liste.filter(func(x): return str(x.ad) == ad).is_empty():
					break
				ad = "%s %s" % [a.ad, ek]   # ada adları tekrar edebilir; liman adları tekil olsun
			l = {"id": "ada_%d" % kucuk_no, "ad": ad, "sahip": "tarafsiz", "vergi": 12 + (kucuk_no * 7) % 10,
				"tamir_fiyat": 1, "alim": [["tayfa", "topcu"], ["tayfa", "dumenci"], ["tayfa", "cerrah"]][kucuk_no % 3],
				"garnizon": {"guc": 1 + kucuk_no % 2, "kadro": "tayfa"}, "hakimiyet_yaricap": 700, "fidye_carpani": 0.9}
			# G15: yerleşim türüne göre vergi/garnizon (şehir zengin, kale ağır garnizonlu ve kale muhafızlarının)
			if tur == "sehir":
				l.vergi = 26 + (kucuk_no * 5) % 12
				l.garnizon = {"guc": 2, "kadro": "kilic_ustasi"}
				l.hakimiyet_yaricap = 950
				l.fidye_carpani = 1.1
				l.tamir_fiyat = 1
			elif tur == "kale":
				l.sahip = "kale"
				l.vergi = 32 + (kucuk_no * 3) % 14
				l.garnizon = {"guc": 3, "kadro": "kilic_ustasi"}
				l.hakimiyet_yaricap = 1100
				l.fidye_carpani = 1.3
				l.tamir_fiyat = 2
			l.bolge = str(a.get("bolge", "tropik"))
		l.kasaba = a.kasaba != null
		l.merkez = (a.rect as Rect2).get_center()
		l.rect = a.rect
		l.iskele = a.iskele
		l.yanasma = (a.iskele as Vector2) + Vector2(3.0 * K + 60.0, 32.0)
		l.garnizon_taban = int((l.garnizon as Dictionary).get("guc", 1))
		l.garnizon_guc = l.garnizon_taban
		l.kale = str(l.sahip) == "kale"
		l.korsan_id = ""
		l.korsan_ad = ""
		l.kasa = 0
		l.degisim_gun = -99
		liste.append(l)
	if sim != null and sim.has_signal("gun_bitti"):
		sim.gun_bitti.connect(gun_isle)
	queue_redraw()


## Sis açıldıkça yeni limanlar görünsün: saniyede bir yeniden çizim (10 liman, telefon için ucuz).
var _cizim_sayac := 0.0
func _process(d: float) -> void:
	_cizim_sayac += d
	if _cizim_sayac >= 1.0:
		_cizim_sayac = 0.0
		queue_redraw()


func bul(id: String) -> Dictionary:
	for l in liste:
		if str(l.id) == id:
			return l
	return {}


## Adı (kasaba adı) ile liman — kasabadan açılan liman ekranı ve fidye çarpanı için.
func ada_gore(ad: String) -> Dictionary:
	for l in liste:
		if str(l.ad) == ad:
			return l
	return {}


## Gemi bu limanın yanaşma noktasına (ya da limanın kıyısına) yakın mı?
func yakin_liman(p: Vector2, mesafe := 300.0) -> Dictionary:
	for l in liste:
		if p.distance_to(l.yanasma) < mesafe or (l.rect as Rect2).grow(200.0).has_point(p):
			return l
	return {}


func sahip_adi(l: Dictionary) -> String:
	if str(l.sahip) == "korsan":
		return str(l.korsan_ad)
	return str(SAHIP_ADLARI.get(str(l.sahip), "?"))


func sahip_rengi(l: Dictionary) -> Color:
	match str(l.sahip):
		"oyuncu":
			return Color(1.0, 0.8, 0.2)
		"kale":
			return Color(0.85, 0.2, 0.18)
		"korsan":
			var k := korsan(l)
			if not k.is_empty():
				var b: Array = k.gemi.get("bayrak", [0.1, 0.1, 0.1])
				var c := Color(float(b[0]), float(b[1]), float(b[2]))
				return c.lightened(0.25) if c.get_luminance() < 0.15 else c
			return Color(0.15, 0.15, 0.15)
	return Color(0.95, 0.95, 0.92)


func korsan(l: Dictionary) -> Dictionary:
	if sim == null or str(l.korsan_id) == "":
		return {}
	for k in sim.liste:
		if str(k.id) == str(l.korsan_id):
			return k
	return {}


func oyuncu_limanlari() -> Array:
	return liste.filter(func(l): return str(l.sahip) == "oyuncu")


func gunluk_vergi_oyuncu() -> int:
	var t := 0
	for l in oyuncu_limanlari():
		t += int(l.vergi)
	return t


## Garnizon gücünün dünya simülasyonu birimindeki karşılığı (dunya_sim.guc_puani ile kıyaslanır).
static func garnizon_puani(l: Dictionary) -> float:
	# kale surları ×1,3; oyuncunun limanında halk sadıktır ×1,2 (başlangıç limanı kolay kolay düşmesin)
	return 300.0 * pow(float(l.garnizon_guc), 1.2) * (1.3 if l.get("kale", false) else 1.0) * (1.2 if str(l.get("sahip", "")) == "oyuncu" else 1.0)


## Oyuncunun kuşatma savaşı için düşman kaydı (Match-3 BattleController'a gider; güç = garnizon gücü).
func kusatma_rakibi(l: Dictionary) -> Dictionary:
	# Kısa ad (savaş başlığına sığsın): limanın ilk sözcüğü — "Mercan Garnizonu", "Fırtına Garnizonu"
	var ad := "%s Garnizonu" % str(l.ad).split(" ")[0]
	return {"ad": ad, "guc": clampi(int(l.garnizon_guc) + (1 if l.get("kale", false) else 0), 1, 6), "liman": str(l.id),
		"p": l.yanasma, "bekleme": 0.0, "garnizon": true}


func garnizon_fiyati(l: Dictionary) -> int:
	return 150 * int(l.garnizon_guc)


func tamir_fiyati(l: Dictionary, govde: float) -> int:
	if str(l.sahip) == "oyuncu":
		return 0
	var carpan := 2.0 if str(l.sahip) == "korsan" else 1.0   # korsan limanında usta pahalıdır
	return int(ceil(maxf(0.0, 100.0 - govde) * float(l.tamir_fiyat) * carpan))


## Liman el değiştirir. kim: oyuncu | tarafsiz | korsan (k verilir).
func ele_gecir(l: Dictionary, kim: String, k: Dictionary = {}, sessiz := false) -> void:
	var eski := sahip_adi(l)
	l.sahip = kim
	l.korsan_id = str(k.get("id", "")) if kim == "korsan" else ""
	l.korsan_ad = str(k.get("ad", "")) if kim == "korsan" else ""
	l.kale = false
	l.kasa = 0
	l.degisim_gun = int(sim.gun) if sim != null else 0
	if kim == "oyuncu":
		l.garnizon_guc = maxi(1, int(l.garnizon_taban) - 1)   # kuşatmada garnizon zayıflar; güçlendirmek oyuncuya kalır
	elif kim == "korsan":
		l.garnizon_guc = clampi(int(l.garnizon_taban) + int(k.get("seviye", 1)) / 4, 1, MAKS_GARNIZON)
	else:
		l.garnizon_guc = int(l.garnizon_taban)
	degisti.emit(l)
	queue_redraw()
	if eski != sahip_adi(l) and sim != null and kim == "tarafsiz" and not sessiz:
		sim._haber("%s artık tarafsız (%s düştü)." % [str(l.ad), eski], false)


## Bir oyun günü: vergi, garnizon toparlanması, AI korsanların kuşatmaları.
func gun_isle() -> void:
	var gun := int(sim.gun) if sim != null else 0
	for l in liste:
		match str(l.sahip):
			"oyuncu":
				l.kasa = mini(int(l.kasa) + int(l.vergi), int(l.vergi) * KASA_GUN)
				istatistik.vergi_oyuncu += int(l.vergi)
			"korsan":
				var k := korsan(l)
				if k.is_empty() or not sim.aktif(k):
					ele_gecir(l, "tarafsiz")
				elif _rng.randf() < AYAKLANMA and (k.p as Vector2).distance_to(l.merkez) > float(l.hakimiyet_yaricap):
					# Korsan uzaktayken halk ayaklanabilir (tek korsanın limanları sonsuza dek elinde kalmasın)
					var ad := str(l.korsan_ad)
					ele_gecir(l, "tarafsiz", {}, true)
					sim._haber("%s halkı ayaklandı, %s garnizonunu kovdu!" % [str(l.ad), ek_in(ad)], false)
				else:
					# Garnizon masrafı düşülür: AI vergisinin üçte birini alır (denge: liman tutan korsan hızla şişmesin)
					var pay := int(l.vergi) / 3
					k.altin = int(k.altin) + pay
					k.un = float(k.un) + 0.2
					istatistik.vergi_ai += pay
	if sim == null:
		return
	# AI kuşatmaları (günde en çok bir tane — dünya yavaş ve okunur değişsin)
	var adaylar: Array = []
	for l in liste:
		if gun - int(l.degisim_gun) < KORUMA_GUN:
			continue
		if kolay and l.get("ana", false) and str(l.sahip) == "oyuncu":
			continue   # kolay modda oyuncunun yurdu (Başlangıç Limanı) AI kuşatmasına kapalı
		for k in sim.liste:
			if not sim.aktif(k) or float(k.bekleme) > 0.0 or str(l.korsan_id) == str(k.id):
				continue
			if str(k.get("tur", "korsan")) != "korsan":
				continue   # G17: yalnız korsanlar liman kuşatır
			if (k.p as Vector2).distance_to(l.merkez) > float(l.hakimiyet_yaricap):
				continue
			if liste.filter(func(x): return str(x.korsan_id) == str(k.id)).size() >= KORSAN_MAKS_LIMAN:
				continue
			var saldirgan := str(k.kisilik) == "saldirgan" or int(k.seviye) >= 4
			if not saldirgan:
				continue
			var gk: float = sim.guc_puani(k)
			if gk < garnizon_puani(l) * 0.8:
				continue   # gücü yetmeyen denemez
			adaylar.append([l, k])
	if adaylar.is_empty() or _rng.randf() > (0.35 if kolay else 0.5):
		return
	var sec: Array = adaylar[_rng.randi() % adaylar.size()]
	ai_kusat(sec[0], sec[1])


## AI korsan limanı kuşatır (hızlı sonuç, AI-AI savaşıyla aynı biçim: P = Gk^1,5 / (Gk^1,5 + Gg^1,5)).
func ai_kusat(l: Dictionary, k: Dictionary) -> bool:
	istatistik.ai_kusatma += 1
	var gk := pow(float(sim.guc_puani(k)), 1.5)
	var gg := pow(garnizon_puani(l), 1.5)
	var oyuncunun := str(l.sahip) == "oyuncu"
	if _rng.randf() < gk / maxf(1.0, gk + gg):
		var eski := sahip_adi(l)
		ele_gecir(l, "korsan", k)
		k.un = float(k.un) + 12.0
		k.govde = maxf(10.0, float(k.govde) - 20.0)
		istatistik.ai_ele_gecirme += 1
		if oyuncunun:
			istatistik.oyuncu_kaybetti += 1
			sim._haber("%s senin limanın %s ele geçirdi!" % [str(k.ad), ek_i(str(l.ad))], true)
		else:
			sim._haber("%s, %s ele geçirdi! (önceki: %s)" % [str(k.ad), ek_i(str(l.ad)), eski], true)
		return true
	k.govde = maxf(5.0, float(k.govde) - 35.0)
	k.bekleme = 25.0
	for u in k.kadro:
		if Rpg.ayakta(u) and _rng.randf() < 0.3:
			u.durum = "yarali"
			u.can = float(u.can_max) * 0.3
	l.garnizon_guc = maxi(1, int(l.garnizon_guc) - (1 if _rng.randf() < 0.4 else 0))
	sim._haber("%s garnizonu %s saldırısını püskürttü." % [str(l.ad), ek_in(str(k.ad))], oyuncunun)
	return false


## Türkçe ünlü uyumu: son ünlüye göre ı/i/u/ü.
static func _uyum(ad: String) -> String:
	for i in range(ad.length() - 1, -1, -1):
		var c := ad[i].to_lower()
		if c in ["a", "ı"]:
			return "ı"
		if c in ["e", "i"]:
			return "i"
		if c in ["o", "u"]:
			return "u"
		if c in ["ö", "ü"]:
			return "ü"
	return "i"


## İyelik eki: "Kara Martı" → "Kara Martı'nın", "Tuzlu Diş" → "Tuzlu Diş'in".
static func ek_in(ad: String) -> String:
	var son := ad[ad.length() - 1].to_lower() if ad != "" else "a"
	var v := _uyum(ad)
	return ad + ("'n%sn" % v if son in ["a", "e", "ı", "i", "o", "ö", "u", "ü"] else "'%sn" % v)


## Belirtme eki (liman adları iyelikli biter: "Mercan Kasabası" → "Mercan Kasabası'nı", "Fırtına Kalesi" → "Fırtına Kalesi'ni").
static func ek_i(ad: String) -> String:
	var son := ad[ad.length() - 1].to_lower() if ad != "" else "a"
	var v := _uyum(ad)
	return ad + ("'n%s" % v if son in ["ı", "i", "u", "ü"] else ("'y%s" % v if son in ["a", "e", "o", "ö"] else "'%s" % v))


# --- Kayıt ---------------------------------------------------------------------------------

func kaydet() -> Dictionary:
	var d := {}
	for l in liste:
		d[str(l.id)] = {"sahip": l.sahip, "korsan_id": l.korsan_id, "korsan_ad": l.korsan_ad, "kasa": l.kasa,
			"garnizon_guc": l.garnizon_guc, "degisim_gun": l.degisim_gun, "kale": l.kale}
	return {"limanlar": d, "istatistik": istatistik}


func yukle(v: Dictionary) -> void:
	var d: Dictionary = v.get("limanlar", {})
	for l in liste:
		var s: Dictionary = d.get(str(l.id), {})
		if s.is_empty():
			continue
		for a in ["sahip", "korsan_id", "korsan_ad", "kale"]:
			if s.has(a):
				l[a] = s[a]
		l.kasa = int(s.get("kasa", 0))
		l.garnizon_guc = int(s.get("garnizon_guc", l.garnizon_guc))
		l.degisim_gun = int(s.get("degisim_gun", -99))
	var ist: Dictionary = v.get("istatistik", {})
	for a in ist:
		istatistik[a] = ist[a]
	queue_redraw()


# --- Harita çizimi (yalnız değişince yeniden çizilir; görünmeyen liman Godot tarafından elenir) ----------

func _draw() -> void:
	var f := ThemeDB.fallback_font
	var kule := V.uretilen("liman/kale_kule.png")
	# G15: büyük dünyada yalnız ekran çevresindeki limanlar çizilir
	var kam := get_viewport().get_camera_2d()
	var gorus := Rect2(-1e9, -1e9, 2e9, 2e9)
	if kam != null:
		var ekran := get_viewport_rect().size / kam.zoom
		gorus = Rect2(kam.get_screen_center_position() - ekran / 2.0, ekran).grow(1300.0)
	for l in liste:
		if deniz != null and not deniz.acik_mi(l.merkez):
			continue
		if not gorus.has_point(l.merkez):
			continue
		var renk := sahip_rengi(l)
		var r: Rect2 = l.rect
		# Hakimiyet halkası (sahipli limanlarda)
		if str(l.sahip) in ["oyuncu", "korsan"]:
			draw_arc(l.merkez, float(l.hakimiyet_yaricap) * 0.55, 0, TAU, 64, Color(renk.r, renk.g, renk.b, 0.35), 6.0)
		# Garnizon kulesi + sancak (iskele başında)
		var p: Vector2 = (l.iskele as Vector2) + Vector2(2.4 * K, 0.15 * K)   # iskelenin deniz ucundaki kule (gemi yanaşınca görünür)
		if kule != null:
			draw_texture_rect(kule, Rect2(p - Vector2(46, 74), Vector2(92, 92)), false)
		else:
			draw_circle(p + Vector2(0, 4), 26, Color(0, 0, 0, 0.25))
			draw_rect(Rect2(p - Vector2(20, 26), Vector2(40, 34)), Color(0.62, 0.6, 0.56))
			for i in 3:
				draw_rect(Rect2(p + Vector2(-20 + i * 15, -34), Vector2(10, 9)), Color(0.62, 0.6, 0.56))
			draw_rect(Rect2(p - Vector2(20, 26), Vector2(40, 34)), Color(0.25, 0.22, 0.2), false, 2.0)
			draw_rect(Rect2(p + Vector2(-6, -8), Vector2(12, 16)), Color(0.3, 0.2, 0.12))
		var dp := p + Vector2(0, -76.0 if kule != null else -34.0)   # sancak kulenin tepesinde
		draw_line(dp, dp + Vector2(0, -58), Color(0.35, 0.24, 0.14), 4.0)
		var bayrak := PackedVector2Array([dp + Vector2(2, -58), dp + Vector2(48, -50), dp + Vector2(40, -42), dp + Vector2(48, -34), dp + Vector2(2, -30)])
		draw_colored_polygon(bayrak, renk)
		draw_polyline(PackedVector2Array([bayrak[0], bayrak[1], bayrak[2], bayrak[3], bayrak[4]]), Color(0.1, 0.08, 0.06), 2.0)
		match str(l.sahip):
			"korsan":
				draw_circle(dp + Vector2(20, -45), 6, Color(0.95, 0.95, 0.9))
				draw_line(dp + Vector2(13, -36), dp + Vector2(27, -36), Color(0.95, 0.95, 0.9), 2.5)
			"oyuncu":
				draw_circle(dp + Vector2(20, -44), 7, Color(0.75, 0.45, 0.1))
				draw_circle(dp + Vector2(20, -44), 4, Color(1, 0.95, 0.6))
			"kale":
				draw_rect(Rect2(dp + Vector2(12, -52), Vector2(16, 14)), Color(1, 0.9, 0.85))
		# Garnizon gücü noktaları
		for i in int(l.garnizon_guc):
			draw_circle(p + Vector2(-16 + i * 8, 18), 3.5, Color(1, 0.85, 0.3) if str(l.sahip) == "oyuncu" else Color(0.9, 0.3, 0.25))
		var yazi := sahip_adi(l)
		var w := f.get_string_size(yazi, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		draw_string_outline(f, dp + Vector2(-w / 2.0 + 20, -66), yazi, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, Color(0.05, 0.05, 0.08, 0.9))
		draw_string(f, dp + Vector2(-w / 2.0 + 20, -66), yazi, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, renk.lightened(0.2))


# =====================================================================================
# LİMAN EKRANI — limana yanaşınca HUD "Liman" tuşundan ya da Liman Kâtibi'nden açılır.
# Sol: limanın durumu ve eylemler (vergi topla, garnizonu güçlendir, onarım, tayfa al, kuşat). Sağ: tüm limanlar ve sahipleri.
# =====================================================================================

class LimanEkrani extends Control:

	## G22: tam ekran ve opak — açıkken arkadaki dünya çizilmez
	var tam_ekran_opak := true
	const YAZI := Color(1.0, 0.95, 0.84)
	const SOLUK := Color(0.85, 0.78, 0.65)
	signal kapandi
	var oyun: Node
	var liman: Dictionary
	var _tuslar: Array = []
	var _mesaj := ""
	var _mesaj_sure := 0.0
	var _zaman := 0.0
	var sekme := "limanlar"          # sağ panel: limanlar | ticaret
	const Ticaret := preload("res://betikler/ticaret.gd")

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _process(d: float) -> void:
		_zaman += d
		_mesaj_sure = maxf(0.0, _mesaj_sure - d)
		queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			for t in _tuslar:
				if (t[0] as Rect2).has_point(e.position):
					tikla(str(t[1]))
					return

	func tikla(eylem: String) -> void:
		if eylem == "kapat":
			kapandi.emit()
			return
		if eylem == "ticaret":
			sekme = "limanlar" if sekme == "ticaret" else "ticaret"
			return
		_mesaj = oyun.liman_eylem(liman, eylem)
		_mesaj_sure = 2.5

	## Ekranda görünen eylem tuşları (deneme de bunları kullanır).
	func eylemler() -> Array:
		var l := liman
		var e: Array = []
		var lm = oyun.limanlar
		if str(l.sahip) == "oyuncu":
			e.append(["vergi", "Vergiyi Topla (+%d)" % int(l.kasa), int(l.kasa) > 0])
			if int(l.garnizon_guc) < lm.MAKS_GARNIZON:
				e.append(["garnizon", "Garnizonu Güçlendir (%d altın)" % lm.garnizon_fiyati(l), int(oyun.altin) >= lm.garnizon_fiyati(l)])
		var tf: int = lm.tamir_fiyati(l, oyun.gemi.govde)
		if oyun.gemi.govde < 99.5:
			e.append(["tamir", "Gemiyi Onar (%s)" % ("bedava" if tf == 0 else "%d altın" % tf), int(oyun.altin) >= tf])
		e.append(["ticaret", "Ticaret: Mal Al / Sat" if sekme != "ticaret" else "Limanlar Tablosuna Dön", true])
		e.append(["tayfa", "Tayfa Al (%s)" % ", ".join((l.alim as Array).map(func(s): return Rpg.sinif_adi(str(s)))), true])
		if str(l.sahip) != "oyuncu":
			e.append(["kusat", "Limanı Kuşat! (garnizon gücü %d)" % int(l.garnizon_guc), true])
		return e

	func _draw() -> void:
		_tuslar.clear()
		var g := size
		var l := liman
		var lm = oyun.limanlar
		draw_rect(Rect2(Vector2.ZERO, g), Color(0.1, 0.07, 0.05, 1.0))
		var t := 0.0
		while t < g.y:
			draw_line(Vector2(0, t), Vector2(g.x, t), Color(0.18, 0.12, 0.07), 2.0)
			t += 40.0
		_yazi(Vector2(28, 50), str(l.ad), 30, Color(1, 0.85, 0.45))
		draw_circle(Vector2(g.x - 360, 38), 11, Color(1, 0.8, 0.25))
		_yazi(Vector2(g.x - 342, 46), "%d altın" % int(oyun.altin), 24, Color(1, 0.88, 0.45))
		_tus(Rect2(g.x - 170, 14, 150, 50), "Kapat", Color(0.45, 0.2, 0.12), "kapat")
		# Sol panel: durum
		var sol := Rect2(24, 80, 600, g.y - 104)
		draw_rect(sol, Color(0.08, 0.05, 0.03, 0.85))
		draw_rect(sol, Color(0.6, 0.42, 0.22), false, 2.0)
		var renk: Color = lm.sahip_rengi(l)
		var x := sol.position.x + 20
		var y := sol.position.y + 40
		draw_rect(Rect2(x, y - 24, 40, 28), renk)
		draw_rect(Rect2(x, y - 24, 40, 28), Color(0.1, 0.08, 0.05), false, 2.0)
		_yazi(Vector2(x + 52, y), "Sahibi: %s" % lm.sahip_adi(l), 22, _okunur(renk))
		y += 36
		var satirlar := [
			"Günlük vergi: %d altın%s" % [int(l.vergi), "  ·  Kasa: %d / %d" % [int(l.kasa), int(l.vergi) * lm.KASA_GUN] if str(l.sahip) == "oyuncu" else ""],
			"Garnizon gücü: %d / %d%s" % [int(l.garnizon_guc), lm.MAKS_GARNIZON, "  (kale surları ×1,3)" if l.get("kale", false) else ""],
			"Onarım: gövde puanı başına %d altın%s" % [int(l.tamir_fiyat), " (senin limanın: bedava)" if str(l.sahip) == "oyuncu" else (" (korsan limanı: 2 kat)" if str(l.sahip) == "korsan" else "")],
			"Fidye çarpanı ×%.1f  ·  Hakimiyet %d px" % [float(l.fidye_carpani), int(l.hakimiyet_yaricap)],
		]
		for s in satirlar:
			_yazi_sinirli(Vector2(x, y), s, 18, YAZI, sol.size.x - 40)
			y += 28
		if str(l.sahip) == "korsan":
			var k: Dictionary = lm.korsan(l)
			if not k.is_empty():
				_yazi_sinirli(Vector2(x, y), "%s · Seviye %d · %s" % [str(k.ad), int(k.seviye), str(k.kisilik)], 16, SOLUK, sol.size.x - 40)
				y += 26
		y += 8
		for e in eylemler():
			var r := Rect2(x, y, sol.size.x - 40, 50)
			var acik: bool = e[2]
			var rk := Color(0.2, 0.42, 0.2) if acik else Color(0.3, 0.25, 0.22)
			if e[0] == "kusat":
				rk = Color(0.55, 0.16, 0.12)
			_tus(r, str(e[1]), rk, str(e[0]))
			y += 58
		# Sağ panel: limanlar ve sahipleri (hakimiyet tablosu) ya da ticaret (Aşama C)
		var sag := Rect2(644, 80, g.x - 668, g.y - 104)
		if sekme == "ticaret":
			_ticaret_ciz(sag)
			_mesaj_ciz(g)
			return
		draw_rect(sag, Color(0.08, 0.05, 0.03, 0.85))
		draw_rect(sag, Color(0.6, 0.42, 0.22), false, 2.0)
		_yazi(Vector2(sag.position.x + 16, sag.position.y + 34), "Limanlar ve sahipleri", 21, Color(1, 0.85, 0.45))
		var oy: Array = lm.oyuncu_limanlari()
		_yazi(Vector2(sag.position.x + 16, sag.position.y + 60), "Senin: %d liman · günde %d altın vergi" % [oy.size(), lm.gunluk_vergi_oyuncu()], 15, SOLUK)
		var sy := sag.position.y + 92
		var sh := minf(40.0, (sag.size.y - 104) / maxf(1.0, float(lm.liste.size())))
		for m in lm.liste:
			var mr := Rect2(sag.position.x + 12, sy, sag.size.x - 24, sh - 4)
			draw_rect(mr, Color(0.2, 0.13, 0.08, 0.9) if m != l else Color(0.35, 0.24, 0.12, 0.95))
			draw_rect(Rect2(mr.position + Vector2(6, 6), Vector2(18, mr.size.y - 12)), lm.sahip_rengi(m))
			_yazi_sinirli(mr.position + Vector2(32, mr.size.y * 0.5 + 6), str(m.ad), 15, YAZI, 230)
			_yazi_sinirli(mr.position + Vector2(268, mr.size.y * 0.5 + 6), lm.sahip_adi(m), 15, _okunur(lm.sahip_rengi(m)), mr.size.x - 360)
			_yazi(mr.position + Vector2(mr.size.x - 82, mr.size.y * 0.5 + 6), "+%d/g" % int(m.vergi), 14, SOLUK)
			sy += sh
		_mesaj_ciz(g)

	func _mesaj_ciz(g: Vector2) -> void:
		if _mesaj_sure > 0.0:
			var f := ThemeDB.fallback_font
			var w := f.get_string_size(_mesaj, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 40
			var mr2 := Rect2((g.x - w) / 2.0, g.y - 64, w, 44)
			draw_rect(mr2, Color(0.1, 0.06, 0.03, 0.95 * minf(1.0, _mesaj_sure)))
			_yazi(mr2.position + Vector2(20, 30), _mesaj, 22, Color(1, 0.9, 0.5, minf(1.0, _mesaj_sure)))

	## Ticaret paneli: mallar, alış/satış fiyatı, ambardaki adet, rota ipucu (en iyi satış limanı).
	func _ticaret_ciz(sag: Rect2) -> void:
		draw_rect(sag, Color(0.08, 0.05, 0.03, 0.85))
		draw_rect(sag, Color(0.6, 0.42, 0.22), false, 2.0)
		var lm = oyun.limanlar
		var no: int = lm.liste.find(liman)
		var gun: int = oyun.sim.gun
		var kg: Dictionary = oyun.durum.get("kargo", {})
		var kap: int = Ticaret.kapasite(oyun.durum.gemi)
		_yazi(Vector2(sag.position.x + 16, sag.position.y + 34), "Ticaret — Gün %d" % gun, 21, Color(1, 0.85, 0.45))
		_yazi(Vector2(sag.position.x + 16, sag.position.y + 60), "Ambar: %d / %d birim · Burada ucuz: %s · Burada aranan: %s" % [Ticaret.dolu(kg), kap,
			str(Ticaret.mal(Ticaret.uretim(no)).get("ad", "")), str(Ticaret.mal(Ticaret.talep(no)).get("ad", ""))], 15, SOLUK)
		var y := sag.position.y + 84
		var x := sag.position.x + 12
		var w := sag.size.x - 24
		for m in Ticaret.mallar():
			var id := str(m.id)
			var r := Rect2(x, y, w, 86)
			draw_rect(r, Color(0.2, 0.13, 0.08, 0.9))
			var al := Ticaret.alis(id, no, gun)
			var sat := Ticaret.satis(id, no, gun)
			var renk := Color(0.6, 1, 0.6) if Ticaret.uretim(no) == id else (Color(1, 0.75, 0.4) if Ticaret.talep(no) == id else YAZI)
			_yazi(r.position + Vector2(10, 26), str(m.ad), 20, renk)
			_yazi(r.position + Vector2(130, 26), "Al %d · Sat %d · Ambarda %d" % [al, sat, int(kg.get(id, 0))], 16, YAZI)
			var en: Dictionary = Ticaret.en_iyi_satis(id, lm.liste, gun)
			_yazi_sinirli(r.position + Vector2(10, 52), "En iyi satış:", 13, SOLUK, 200)
			_yazi_sinirli(r.position + Vector2(10, 72), "%s (%d)" % [str(en.ad), int(en.fiyat)], 13, SOLUK, w - 370)
			var bx := r.end.x - 4
			for t in [["sat:%s:0" % id, "Tümünü Sat", Color(0.45, 0.3, 0.1)], ["sat:%s:1" % id, "Sat 1", Color(0.45, 0.3, 0.1)],
					["al:%s:5" % id, "Al 5", Color(0.2, 0.42, 0.2)], ["al:%s:1" % id, "Al 1", Color(0.2, 0.42, 0.2)]]:
				var tw := 126.0 if str(t[1]).length() > 6 else 64.0
				bx -= tw + 6
				_tus(Rect2(bx, r.position.y + 44, tw, 36), str(t[1]), t[2], str(t[0]))
			y += 92

	## Koyu bayrak rengini koyu zeminde okunur yap.
	func _okunur(c: Color) -> Color:
		return c.lightened(0.55) if c.get_luminance() < 0.35 else c.lightened(0.15)

	func _ikon(ad: String) -> Texture2D:
		return preload("res://betikler/varlik.gd").uretilen("liman/%s.png" % ad)

	func _tus(r: Rect2, metin: String, renk: Color, eylem: String) -> void:
		draw_rect(r, renk)
		draw_rect(r, Color(0.95, 0.78, 0.45), false, 2.0)
		var tx := r.position.x + 16
		var ikon_adi: String = {"vergi": "vergi", "garnizon": "garnizon", "tamir": "tamir", "kusat": "kusatma"}.get(eylem, "")
		var ik := _ikon(ikon_adi) if ikon_adi != "" else null
		if ik != null:
			draw_texture_rect(ik, Rect2(r.position + Vector2(6, 3), Vector2(r.size.y - 6, r.size.y - 6)), false)
			tx += r.size.y - 6
		var boy := 18 if r.size.y < 40 else 20
		_yazi(Vector2(tx, r.position.y + r.size.y / 2.0 + boy * 0.36), metin, boy, YAZI)
		_tuslar.append([r, eylem])

	func _yazi(p: Vector2, s: String, boy: int, renk: Color) -> void:
		var f := ThemeDB.fallback_font
		draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, boy, 4, Color(0.05, 0.03, 0.02, renk.a))
		draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, boy, renk)

	func _yazi_sinirli(p: Vector2, s: String, boy: int, renk: Color, w: float) -> void:
		var f := ThemeDB.fallback_font
		draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, w, boy, renk)
