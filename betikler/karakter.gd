extends RefCounted
## PARÇALI (COMPOSITE) KARAKTER — korsan ve NPC'ler tek bir çizim şablonundan, palete göre renklendirilir.
## Katman sırası: gölge → bacak/pantolon → gövde/gömlek → kemer → kollar → baş/ten → saç/sakal → şapka → eldeki alet.
## Böylece yüzlerce farklı kıyafet, saç ve şapka ek dosya olmadan çalışma anında üretilir.
## Sprite Atölye'den (malisah61/sprite-atolye) 8 yönlü sprite sayfası geldiyse (varliklar/uretilen/karakterler/<id>_sprite_sheet.png
## + .json) o kullanılır; yoksa bu kod çizimi devreye girer.

const PALETLER := {
	"korsan": {"ten": Color(0.96, 0.78, 0.6), "sac": Color(0.25, 0.15, 0.08), "gomlek": Color(0.95, 0.95, 0.9), "yelek": Color(0.6, 0.15, 0.12),
		"pantolon": Color(0.2, 0.25, 0.45), "sapka": Color(0.12, 0.1, 0.1), "sapka_tur": "uckose", "sakal": true, "alet": "kilic"},
	# G12: oyuncu kaptanının tek görünüm paleti (karakter_gorunum.gd); kıyafetler bunun üstüne kuşanılır
	"kaptan_oyuncu": {"ten": Color(0.96, 0.78, 0.6), "sac": Color(0.25, 0.15, 0.08), "gomlek": Color(0.95, 0.95, 0.9), "yelek": Color(0.6, 0.15, 0.12),
		"pantolon": Color(0.2, 0.25, 0.45), "sapka": Color(0.12, 0.1, 0.1), "sapka_tur": "uckose", "sakal": true, "alet": "kilic"},
	"hatice": {"ten": Color(0.92, 0.72, 0.55), "sac": Color(0.45, 0.2, 0.08), "gomlek": Color(0.95, 0.88, 0.7), "yelek": Color(0.2, 0.5, 0.3),
		"pantolon": Color(0.55, 0.25, 0.2), "sapka": Color(0.9, 0.3, 0.3), "sapka_tur": "bandana", "sakal": false, "alet": "kupa", "etek": true},
	"riza": {"ten": Color(0.85, 0.62, 0.45), "sac": Color(0.75, 0.75, 0.75), "gomlek": Color(0.55, 0.45, 0.3), "yelek": Color(0.4, 0.28, 0.15),
		"pantolon": Color(0.3, 0.25, 0.2), "sapka": Color(0.75, 0.75, 0.75), "sapka_tur": "yok", "sakal": true, "alet": "cekic"},
	"kaptan": {"ten": Color(0.9, 0.7, 0.55), "sac": Color(0.9, 0.9, 0.88), "gomlek": Color(0.95, 0.95, 0.95), "yelek": Color(0.15, 0.2, 0.45),
		"pantolon": Color(0.15, 0.15, 0.2), "sapka": Color(0.15, 0.2, 0.45), "sapka_tur": "kaptan", "sakal": true, "alet": "durbun"},
	"falci": {"ten": Color(0.8, 0.6, 0.45), "sac": Color(0.15, 0.1, 0.1), "gomlek": Color(0.5, 0.25, 0.6), "yelek": Color(0.85, 0.7, 0.2),
		"pantolon": Color(0.45, 0.2, 0.5), "sapka": Color(0.85, 0.7, 0.2), "sapka_tur": "bandana", "sakal": false, "alet": "kure", "etek": true},
	"selim": {"ten": Color(0.88, 0.68, 0.5), "sac": Color(0.1, 0.08, 0.05), "gomlek": Color(0.95, 0.8, 0.3), "yelek": Color(0.6, 0.35, 0.15),
		"pantolon": Color(0.35, 0.3, 0.25), "sapka": Color(0.95, 0.95, 0.9), "sapka_tur": "fes", "sakal": true, "alet": "kese"},
	"efe": {"ten": Color(0.95, 0.78, 0.62), "sac": Color(0.55, 0.3, 0.1), "gomlek": Color(0.4, 0.65, 0.9), "yelek": Color(0.4, 0.65, 0.9),
		"pantolon": Color(0.6, 0.45, 0.25), "sapka": Color(0.55, 0.3, 0.1), "sapka_tur": "yok", "sakal": false, "alet": "tahta_kilic", "cocuk": true},
	"komutan": {"ten": Color(0.85, 0.65, 0.5), "sac": Color(0.3, 0.2, 0.1), "gomlek": Color(0.7, 0.7, 0.75), "yelek": Color(0.55, 0.12, 0.12),
		"pantolon": Color(0.25, 0.25, 0.3), "sapka": Color(0.6, 0.62, 0.68), "sapka_tur": "migfer", "sakal": true, "alet": "mizrak"},
	"dusman": {"ten": Color(0.9, 0.7, 0.55), "sac": Color(0.1, 0.1, 0.1), "gomlek": Color(0.2, 0.2, 0.22), "yelek": Color(0.45, 0.1, 0.1),
		"pantolon": Color(0.15, 0.15, 0.15), "sapka": Color(0.08, 0.08, 0.08), "sapka_tur": "uckose", "sakal": true, "alet": "kilic"},
	# G5: 5 yeni NPC (composite karakter: farklı kıyafet/renk/alet)
	"ferhat": {"ten": Color(0.72, 0.5, 0.36), "sac": Color(0.08, 0.06, 0.05), "gomlek": Color(0.35, 0.3, 0.28), "yelek": Color(0.25, 0.16, 0.1),
		"pantolon": Color(0.2, 0.18, 0.16), "sapka": Color(0.55, 0.18, 0.1), "sapka_tur": "bandana", "sakal": true, "alet": "cekic"},
	"yusuf": {"ten": Color(0.86, 0.66, 0.5), "sac": Color(0.85, 0.85, 0.82), "gomlek": Color(0.92, 0.9, 0.82), "yelek": Color(0.12, 0.3, 0.5),
		"pantolon": Color(0.85, 0.82, 0.72), "sapka": Color(0.12, 0.3, 0.5), "sapka_tur": "kaptan", "sakal": true, "alet": "durbun"},
	"nuri": {"ten": Color(0.9, 0.72, 0.56), "sac": Color(0.4, 0.25, 0.1), "gomlek": Color(0.6, 0.55, 0.3), "yelek": Color(0.35, 0.4, 0.2),
		"pantolon": Color(0.4, 0.3, 0.2), "sapka": Color(0.45, 0.35, 0.2), "sapka_tur": "fes", "sakal": false, "alet": "kese"},
	"nazli": {"ten": Color(0.95, 0.78, 0.64), "sac": Color(0.12, 0.08, 0.06), "gomlek": Color(0.95, 0.6, 0.7), "yelek": Color(0.55, 0.15, 0.45),
		"pantolon": Color(0.4, 0.2, 0.55), "sapka": Color(0.95, 0.85, 0.3), "sapka_tur": "bandana", "sakal": false, "alet": "kupa", "etek": true},
	"sevda": {"ten": Color(0.88, 0.7, 0.56), "sac": Color(0.5, 0.28, 0.12), "gomlek": Color(0.94, 0.94, 0.96), "yelek": Color(0.2, 0.22, 0.28),
		"pantolon": Color(0.2, 0.22, 0.28), "sapka": Color(0.2, 0.22, 0.28), "sapka_tur": "yok", "sakal": false, "alet": "durbun", "etek": true},
	"piri": {"ten": Color(0.86, 0.68, 0.52), "sac": Color(0.95, 0.95, 0.95), "gomlek": Color(0.85, 0.8, 0.65), "yelek": Color(0.4, 0.3, 0.55),
		"pantolon": Color(0.35, 0.28, 0.22), "sapka": Color(0.9, 0.88, 0.8), "sapka_tur": "fes", "sakal": true, "alet": "durbun"},
	"leyla": {"ten": Color(0.9, 0.72, 0.58), "sac": Color(0.2, 0.1, 0.05), "gomlek": Color(0.92, 0.95, 0.88), "yelek": Color(0.25, 0.6, 0.35),
		"pantolon": Color(0.3, 0.5, 0.35), "sapka": Color(0.25, 0.6, 0.35), "sapka_tur": "bandana", "sakal": false, "alet": "kupa", "etek": true},
	"hizir": {"ten": Color(0.75, 0.55, 0.4), "sac": Color(0.2, 0.15, 0.1), "gomlek": Color(0.9, 0.85, 0.75), "yelek": Color(0.6, 0.3, 0.1),
		"pantolon": Color(0.25, 0.3, 0.45), "sapka": Color(0.15, 0.15, 0.15), "sapka_tur": "uckose", "sakal": true, "alet": "kese"},
	"kemal": {"ten": Color(0.82, 0.6, 0.44), "sac": Color(0.5, 0.5, 0.5), "gomlek": Color(0.35, 0.5, 0.7), "yelek": Color(0.85, 0.7, 0.3),
		"pantolon": Color(0.3, 0.3, 0.35), "sapka": Color(0.85, 0.7, 0.3), "sapka_tur": "kaptan", "sakal": true, "alet": "mizrak"},
	"zeki": {"ten": Color(0.92, 0.74, 0.58), "sac": Color(0.1, 0.08, 0.06), "gomlek": Color(0.95, 0.95, 0.95), "yelek": Color(0.1, 0.1, 0.12),
		"pantolon": Color(0.12, 0.12, 0.15), "sapka": Color(0.12, 0.12, 0.15), "sapka_tur": "uckose", "sakal": false, "alet": "kese"},
	# Match-3 savaşı mürettebat sınıfları (Sprite Atölye chibi sayfaları gelene kadar kod çizimi)
	"topcu": {"ten": Color(0.85, 0.63, 0.48), "sac": Color(0.1, 0.1, 0.1), "gomlek": Color(0.92, 0.9, 0.85), "yelek": Color(0.55, 0.12, 0.12),
		"pantolon": Color(0.23, 0.23, 0.28), "sapka": Color(0.13, 0.13, 0.13), "sapka_tur": "bandana", "sakal": true, "alet": "cekic"},
	"dumenci": {"ten": Color(0.95, 0.78, 0.63), "sac": Color(0.78, 0.63, 0.31), "gomlek": Color(0.9, 0.88, 0.78), "yelek": Color(0.11, 0.44, 0.66),
		"pantolon": Color(0.9, 0.88, 0.78), "sapka": Color(0.23, 0.16, 0.1), "sapka_tur": "uckose", "sakal": false, "alet": "durbun"},
	"cerrah": {"ten": Color(0.94, 0.78, 0.66), "sac": Color(0.42, 0.29, 0.16), "gomlek": Color(0.95, 0.95, 0.92), "yelek": Color(0.18, 0.54, 0.29),
		"pantolon": Color(0.18, 0.35, 0.23), "sapka": Color(0.95, 0.95, 0.92), "sapka_tur": "yok", "sakal": false, "alet": "kupa"},
	"casus": {"ten": Color(0.88, 0.69, 0.56), "sac": Color(0.1, 0.08, 0.12), "gomlek": Color(0.29, 0.16, 0.42), "yelek": Color(0.16, 0.1, 0.23),
		"pantolon": Color(0.16, 0.16, 0.2), "sapka": Color(0.29, 0.16, 0.42), "sapka_tur": "bandana", "sakal": false, "alet": "kilic"},
	"kilic_ustasi": {"ten": Color(0.85, 0.66, 0.5), "sac": Color(0.16, 0.1, 0.06), "gomlek": Color(0.48, 0.48, 0.53), "yelek": Color(0.6, 0.6, 0.66),
		"pantolon": Color(0.23, 0.16, 0.1), "sapka": Color(0.72, 0.72, 0.78), "sapka_tur": "migfer", "sakal": true, "alet": "kilic"},
	"dusman_tayfa": {"ten": Color(0.8, 0.6, 0.45), "sac": Color(0.1, 0.1, 0.1), "gomlek": Color(0.3, 0.3, 0.32), "yelek": Color(0.5, 0.1, 0.1),
		"pantolon": Color(0.2, 0.18, 0.15), "sapka": Color(0.6, 0.12, 0.12), "sapka_tur": "bandana", "sakal": true, "alet": "kilic"},
}

## G14: veri/npc_konusma.json'daki yeni NPC'lerin "kiyafet" paletleri (çalışma anında eklenir; PALETLER ile aynı biçim).
static var ek_paletler := {}
static var _ek_yuklendi := false


static func palet_al(ad: String) -> Dictionary:
	if PALETLER.has(ad):
		return PALETLER[ad]
	if not _ek_yuklendi:
		_ek_yuklendi = true
		var f := FileAccess.open("res://veri/npc_konusma.json", FileAccess.READ)
		if f != null:
			var j = JSON.parse_string(f.get_as_text())
			if j is Dictionary:
				for id in j:
					if j[id] is Dictionary and j[id].has("kiyafet"):
						var pal := {}
						for k in j[id].kiyafet:
							var v = j[id].kiyafet[k]
							pal[k] = Color(float(v[0]), float(v[1]), float(v[2])) if v is Array else v
						ek_paletler[id] = pal
	return ek_paletler.get(ad, PALETLER["korsan"])


static func palet_var(ad: String) -> bool:
	return palet_al(ad) != PALETLER["korsan"] or ad == "korsan"


static var _sayfalar := {}   # id -> {doku, bilgi} ya da null
static var _sayfa_bekleyen := {}   # G22: arka planda yüklenen sayfalar (id -> {png, bilgi})
const SAYFA_KLASOR := "res://varliklar/uretilen/karakterler/"


## G22: sprite sayfalarını ARKA PLANDA yükler (PNG çözme 8-16 ms/sayfa; ilk çizimde ana iş parçacığında yapılınca
## kasabaya inişte 40 ms, savaş açılışında 70+ ms takılma yapıyordu). ids boşsa klasördeki tüm sayfalar.
static func sayfalari_on_yukle(ids: Array = []) -> int:
	if ids.is_empty():
		var da := DirAccess.open(SAYFA_KLASOR)
		if da != null:
			for f in da.get_files():
				var ad := f.trim_suffix(".remap").trim_suffix(".import")
				if ad.ends_with("_sprite_sheet.png"):
					var id := ad.trim_suffix("_sprite_sheet.png")
					if not ids.has(id):
						ids.append(id)
	var n := 0
	for id in ids:
		if _sayfalar.has(id) or _sayfa_bekleyen.has(id):
			continue
		var png: String = SAYFA_KLASOR + str(id) + "_sprite_sheet.png"
		var js: String = SAYFA_KLASOR + str(id) + "_sprite_sheet.json"
		if not ResourceLoader.exists(png) or not FileAccess.file_exists(js):
			continue
		var bilgi = JSON.parse_string(FileAccess.get_file_as_string(js))
		if not (bilgi is Dictionary and bilgi.has("anims")):
			_sayfalar[id] = null
			continue
		if ResourceLoader.load_threaded_request(png) == OK:
			_sayfa_bekleyen[id] = {"png": png, "bilgi": bilgi}
			n += 1
	return n


## Bekleyen arka plan yüklemelerinden bitenleri önbelleğe alır (her karede çağrılabilir, ucuz).
static func sayfa_yuklemelerini_topla() -> void:
	for id in _sayfa_bekleyen.keys():
		var b: Dictionary = _sayfa_bekleyen[id]
		if ResourceLoader.load_threaded_get_status(b.png) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_sayfa_al(id)


static func _sayfa_al(id: String) -> Variant:
	var b: Dictionary = _sayfa_bekleyen[id]
	_sayfa_bekleyen.erase(id)
	var d = ResourceLoader.load_threaded_get(b.png)   # bitmemişse yalnız kalan süre kadar bekler
	_sayfalar[id] = {"doku": d, "bilgi": b.bilgi} if d != null else null
	return _sayfalar[id]


## Atölye sprite sayfası var mı? (varliklar/uretilen/karakterler/<id>_sprite_sheet.png ve .json)
static func sayfa(id: String) -> Variant:
	if _sayfalar.has(id):
		return _sayfalar[id]
	if _sayfa_bekleyen.has(id):
		return _sayfa_al(id)
	var png := SAYFA_KLASOR + "%s_sprite_sheet.png" % id
	var js := SAYFA_KLASOR + "%s_sprite_sheet.json" % id
	var sonuc = null
	if ResourceLoader.exists(png) and FileAccess.file_exists(js):
		var bilgi = JSON.parse_string(FileAccess.get_file_as_string(js))
		if bilgi is Dictionary and bilgi.has("anims"):
			sonuc = {"doku": load(png), "bilgi": bilgi}
	_sayfalar[id] = sonuc
	return sonuc


## Karakteri çizer. yon: bakış yönü (birim vektör), adim: yürüme fazı (radyan), yuruyor: animasyon açık mı.
## olcek 1 ≈ 48 px boy. ci: çizimi yapan CanvasItem (_draw içinden çağrılır).
## anim: sayfada varsa bu animasyon (attack, hit, death, cheer...); zaman o animasyonun başından beri geçen süre.
## palet: id'nin sayfası yoksa bu palet adıyla kod çizimi. ton: 0-1 renk tonu kayması (aynı paletten farklı korsanlar).
## giyim: kuşanılan eşyaların kıyafet katmanları (dukkan.gd giyim → sapka_tur, sapka, yelek, gomlek, alet...), G3.
static func ciz(ci: CanvasItem, id: String, p: Vector2, yon: Vector2, adim: float, yuruyor: bool, olcek := 1.0, zaman := 0.0, anim := "", palet := "", ton := 0.0, giyim := {}) -> void:
	var s = sayfa(id)
	if s != null:
		_sayfa_ciz(ci, s, p, yon, yuruyor, olcek, zaman, anim)
		return
	var pal: Dictionary = palet_al(palet if palet != "" else id)
	if ton > 0.001:
		pal = tonla(pal, ton)
	if not giyim.is_empty():
		pal = pal.duplicate()
		for k in giyim:
			pal[k] = giyim[k]
	var k := olcek * (0.8 if pal.get("cocuk", false) else 1.0)
	var on := yon.y >= -0.3            # yüz kameraya dönük mü (aşağı/yana)
	var yan := signf(yon.x) if absf(yon.x) > 0.45 else 0.0
	var salla := sin(adim) if yuruyor else 0.0
	var zipla := absf(sin(adim)) * 2.0 * k if yuruyor else sin(zaman * 2.0) * 0.6 * k
	var o := p + Vector2(0, -zipla)
	# Gölge
	ci.draw_set_transform(p + Vector2(0, 1), 0, Vector2(1.0, 0.4))
	ci.draw_circle(Vector2.ZERO, 13.0 * k, Color(0, 0, 0, 0.28))
	ci.draw_set_transform(Vector2.ZERO)
	# PUZZLE PIRATES ORANLARI (kullanıcı isteği, 29 Kasım): tombul gövde, kısa kalın bacak, büyük baş (hk = baş ölçeği)
	# Bacaklar (kısa ve kalın; yürürken sırayla öne/arkaya)
	var pant: Color = pal.pantolon
	for b in [-1.0, 1.0]:
		var oyna: float = salla * b * 3.5 * k
		var bx: float = b * 5.0 * k
		if yan != 0.0:
			bx = b * 2.5 * k + oyna * 0.8 * yan
		var ust := o + Vector2(bx, -11.0 * k)
		var alt := o + Vector2(bx, -2.5 * k + (oyna if yan == 0.0 else 0.0) * 0.35)
		ci.draw_line(ust, alt, pant, 7.5 * k)
		ci.draw_set_transform(alt + Vector2(yan * 1.5 * k, 1.0 * k), 0, Vector2(1.35, 0.8))
		ci.draw_circle(Vector2.ZERO, 3.8 * k, Color(0.18, 0.12, 0.08))
		ci.draw_set_transform(Vector2.ZERO)
	# Gövde: tombul fıçı (etek varsa geniş etek) + yelek + kemer
	var govde := Rect2(o + Vector2(-12, -27) * k, Vector2(24, 18) * k)
	if pal.get("etek", false):
		ci.draw_colored_polygon(PackedVector2Array([o + Vector2(-11, -20) * k, o + Vector2(11, -20) * k, o + Vector2(15, -6) * k, o + Vector2(0, -4) * k, o + Vector2(-15, -6) * k]), pal.pantolon)
	_yuvarlak_dikdortgen(ci, govde, 8.0 * k, pal.gomlek)
	ci.draw_circle(o + Vector2(0, -17) * k, 11.0 * k, pal.gomlek)                 # göbek
	if on:
		ci.draw_colored_polygon(PackedVector2Array([o + Vector2(-12, -24) * k, o + Vector2(-5, -26) * k, o + Vector2(-4, -11) * k, o + Vector2(-11, -11) * k]), pal.yelek)
		ci.draw_colored_polygon(PackedVector2Array([o + Vector2(12, -24) * k, o + Vector2(5, -26) * k, o + Vector2(4, -11) * k, o + Vector2(11, -11) * k]), pal.yelek)
	else:
		_yuvarlak_dikdortgen(ci, Rect2(govde.position + Vector2(1, 1) * k, govde.size - Vector2(2, 2) * k), 7.0 * k, pal.yelek)
	ci.draw_rect(Rect2(o + Vector2(-12, -13) * k, Vector2(24, 3.5) * k), Color(0.25, 0.15, 0.08))
	ci.draw_rect(Rect2(o + Vector2(-2.5, -13.5) * k, Vector2(5, 4.5) * k), Color(0.95, 0.8, 0.3))
	# Kollar (kısa, tombul, yumru eller)
	for b in [-1.0, 1.0]:
		var omuz := o + Vector2(b * 12.0, -23.0) * k
		var el := omuz + Vector2(b * 3.0, 9.0 - salla * b * 2.5) * k
		ci.draw_line(omuz, el, pal.gomlek.darkened(0.08), 6.5 * k)
		ci.draw_circle(el, 3.6 * k, pal.ten)
		if b > 0.0:
			_alet_ciz(ci, str(pal.get("alet", "")), el, k, yan)
	var hk := k * 1.5
	# Baş
	var bas := o + Vector2(0, -38.0 * k)
	ci.draw_circle(bas, 10.0 * hk, pal.ten)
	# Saç ve yüz
	if on:
		ci.draw_arc(bas, 9.5 * hk, PI * 1.05, PI * 1.95, 10, pal.sac, 4.0 * hk)
		var gx := yan * 3.0 * hk
		for b in [-1.0, 1.0]:
			if yan != 0.0 and b == -yan:
				continue
			ci.draw_circle(bas + Vector2(gx + b * 3.6 * hk, 0.5 * hk), 2.1 * hk, Color(1, 1, 1))
			ci.draw_circle(bas + Vector2(gx + b * 3.6 * hk + yan * 0.5 * hk, 0.8 * hk), 1.3 * hk, Color(0.1, 0.07, 0.05))
			ci.draw_circle(bas + Vector2(gx + b * 5.2 * hk, 3.6 * hk), 1.5 * hk, Color(1, 0.5, 0.45, 0.35))
		if pal.get("sakal", false):
			ci.draw_arc(bas + Vector2(gx, 2.0 * hk), 7.0 * hk, 0.15 * PI, 0.85 * PI, 10, pal.sac, 4.0 * hk)
		else:
			ci.draw_arc(bas + Vector2(gx, 3.0 * hk), 3.0 * hk, 0.2 * PI, 0.8 * PI, 6, Color(0.6, 0.25, 0.2), 1.4 * hk)
		if pal.get("sakal", false) and id == "korsan":
			# Göz bandı
			ci.draw_line(bas + Vector2(-9, -5) * hk, bas + Vector2(9, 3) * hk, Color(0.1, 0.08, 0.06), 1.5 * hk)
			ci.draw_circle(bas + Vector2(gx + 3.6 * hk, 0.5 * hk), 2.6 * hk, Color(0.1, 0.08, 0.06))
	else:
		ci.draw_circle(bas + Vector2(0, -1 * hk), 9.0 * hk, pal.sac)
	# Şapka
	var sp: Color = pal.sapka
	match str(pal.get("sapka_tur", "yok")):
		"uckose":
			ci.draw_colored_polygon(PackedVector2Array([bas + Vector2(-15, -4) * hk, bas + Vector2(0, -13) * hk, bas + Vector2(15, -4) * hk, bas + Vector2(0, -9) * hk]), sp)
			ci.draw_circle(bas + Vector2(0, -10) * hk, 7.5 * hk, sp)
			ci.draw_line(bas + Vector2(-14, -4) * hk, bas + Vector2(14, -4) * hk, Color(0.9, 0.75, 0.3), 1.5 * hk)
			if on:
				ci.draw_circle(bas + Vector2(0, -11) * hk, 2.2 * hk, Color(0.95, 0.95, 0.9))
		"bandana":
			ci.draw_arc(bas + Vector2(0, -1) * hk, 9.5 * hk, PI * 1.0, PI * 2.0, 12, sp, 6.0 * hk)
			ci.draw_circle(bas + Vector2(-9, -3) * hk, 2.5 * hk, sp)
		"kaptan":
			ci.draw_rect(Rect2(bas + Vector2(-11, -12) * hk, Vector2(22, 7) * hk), sp)
			ci.draw_rect(Rect2(bas + Vector2(-12, -6) * hk, Vector2(24, 2.5) * hk), Color(0.1, 0.1, 0.1))
			ci.draw_circle(bas + Vector2(0, -9) * hk, 2.2 * hk, Color(0.95, 0.8, 0.3))
		"fes":
			ci.draw_colored_polygon(PackedVector2Array([bas + Vector2(-7, -6) * hk, bas + Vector2(7, -6) * hk, bas + Vector2(5, -16) * hk, bas + Vector2(-5, -16) * hk]), Color(0.75, 0.12, 0.12))
			ci.draw_line(bas + Vector2(0, -16) * hk, bas + Vector2(4, -10) * hk, Color(0.1, 0.1, 0.1), 1.5 * hk)
		"tuylu":
			ci.draw_colored_polygon(PackedVector2Array([bas + Vector2(-16, -4) * hk, bas + Vector2(0, -12) * hk, bas + Vector2(16, -4) * hk, bas + Vector2(0, -8) * hk]), sp)
			ci.draw_circle(bas + Vector2(0, -10) * hk, 7.5 * hk, sp)
			ci.draw_line(bas + Vector2(-15, -4) * hk, bas + Vector2(15, -4) * hk, Color(0.95, 0.8, 0.3), 2.0 * hk)
			for i in 3:
				ci.draw_line(bas + Vector2(2 + i * 2, -12) * hk, bas + Vector2(-10 + i * 3, -26 + i * 2) * hk, Color(0.98, 0.95, 0.9), 2.5 * hk)
		"migfer":
			ci.draw_arc(bas + Vector2(0, -1) * hk, 10.0 * hk, PI, TAU, 12, sp, 7.0 * hk)
			ci.draw_line(bas + Vector2(0, -15) * hk, bas + Vector2(0, -6) * hk, Color(0.8, 0.2, 0.2), 3.0 * hk)


static func _yuvarlak_dikdortgen(ci: CanvasItem, r: Rect2, yaricap: float, renk: Color) -> void:
	ci.draw_rect(Rect2(r.position + Vector2(yaricap, 0), r.size - Vector2(yaricap * 2.0, 0)), renk)
	ci.draw_rect(Rect2(r.position + Vector2(0, yaricap), r.size - Vector2(0, yaricap * 2.0)), renk)
	for c in [r.position + Vector2(yaricap, yaricap), Vector2(r.end.x - yaricap, r.position.y + yaricap),
			Vector2(r.position.x + yaricap, r.end.y - yaricap), r.end - Vector2(yaricap, yaricap)]:
		ci.draw_circle(c, yaricap, renk)


static func _alet_ciz(ci: CanvasItem, alet: String, el: Vector2, k: float, yan: float) -> void:
	var d := 1.0 if yan >= 0.0 else -1.0
	match alet:
		"kilic", "tahta_kilic":
			var renk := Color(0.85, 0.88, 0.92) if alet == "kilic" else Color(0.65, 0.45, 0.25)
			ci.draw_line(el, el + Vector2(3 * d, 14) * k, renk, 2.5 * k)
			ci.draw_line(el + Vector2(-3, 1) * k, el + Vector2(4, 1) * k, Color(0.8, 0.65, 0.2), 2.0 * k)
		"tabanca":
			ci.draw_rect(Rect2(el + Vector2(-1.5, 0) * k, Vector2(3, 5) * k), Color(0.4, 0.25, 0.12))
			ci.draw_line(el + Vector2(0, 1) * k, el + Vector2(9 * d, 2) * k, Color(0.3, 0.3, 0.34), 2.5 * k)
		"cekic":
			ci.draw_line(el, el + Vector2(2 * d, 10) * k, Color(0.5, 0.32, 0.15), 2.0 * k)
			ci.draw_rect(Rect2(el + Vector2(-3, 9) * k, Vector2(8, 4) * k), Color(0.45, 0.45, 0.5))
		"kupa":
			ci.draw_rect(Rect2(el + Vector2(-2, 0) * k, Vector2(6, 7) * k), Color(0.75, 0.55, 0.25))
			ci.draw_rect(Rect2(el + Vector2(-2, 0) * k, Vector2(6, 2) * k), Color(1, 1, 0.95))
		"durbun":
			ci.draw_line(el, el + Vector2(8 * d, 4) * k, Color(0.7, 0.55, 0.25), 3.0 * k)
		"kure":
			ci.draw_circle(el + Vector2(0, 4) * k, 4.5 * k, Color(0.6, 0.85, 1.0, 0.85))
			ci.draw_circle(el + Vector2(-1.5, 2.5) * k, 1.4 * k, Color(1, 1, 1, 0.8))
		"kese":
			ci.draw_circle(el + Vector2(0, 4) * k, 4.0 * k, Color(0.6, 0.45, 0.25))
			ci.draw_circle(el + Vector2(0, 1) * k, 1.6 * k, Color(0.95, 0.8, 0.3))
		"mizrak":
			ci.draw_line(el + Vector2(0, 8) * k, el + Vector2(0, -30) * k, Color(0.55, 0.38, 0.2), 2.0 * k)
			ci.draw_colored_polygon(PackedVector2Array([el + Vector2(0, -36) * k, el + Vector2(3, -29) * k, el + Vector2(-3, -29) * k]), Color(0.8, 0.82, 0.88))


## Atölye sayfasından çizim: 8 yön (0 = doğu, saat yönünde 45°), "walk" / "idle" animasyonu.
static func _sayfa_ciz(ci: CanvasItem, s: Dictionary, p: Vector2, yon: Vector2, yuruyor: bool, olcek: float, zaman: float, anim := "") -> void:
	var b: Dictionary = s.bilgi
	var anims: Dictionary = b.anims
	var ad := "walk" if yuruyor and anims.has("walk") else ("idle" if anims.has("idle") else str(anims.keys()[0]))
	if anim != "" and anims.has(anim):
		ad = anim
	var a: Dictionary = anims[ad]
	var dirs := int(b.get("directions", 8))
	var d := posmod(int(round(yon.angle() / (TAU / dirs))), dirs)
	var slot := int(a.slot) + d
	var spr := int(b.get("slots_per_row", 1))
	var slot_genis := int(b.get("slot", a.frames))
	var kare := int(zaman * float(a.get("fps", 10)))
	if a.get("loop", true) or ad in ["idle", "walk", "run"]:
		kare = kare % maxi(1, int(a.frames))
	else:
		kare = mini(kare, int(a.frames) - 1)   # tek seferlik animasyon son karede kalır (ölüm)
	var F := float(b.get("frame", 128))
	var src := Rect2(((slot % spr) * slot_genis + kare) * F, (slot / spr) * F, F, F)
	var pivot: Array = b.get("pivot", [F / 2.0, F * 0.85])
	var boy := 70.0 * olcek
	var oran := boy / F
	var hedef := Rect2(p - Vector2(float(pivot[0]), float(pivot[1])) * oran, Vector2(F, F) * oran)
	ci.draw_texture_rect_region(s.doku, hedef, src)


## Yatan figür (yaralı yatakta, ölü/baygın savaş panelinde). draw_set_transform'a dayanmaz (ciz() dönüşümü sıfırlar).
static func yatik_ciz(ci: CanvasItem, p: Vector2, palet: String, olcek := 1.0, olu := false, giyim := {}) -> void:
	var pal: Dictionary = palet_al(palet)
	if not giyim.is_empty():
		pal = pal.duplicate()
		for g in giyim:
			pal[g] = giyim[g]
	var k := olcek
	var soluk := Color(0.6, 0.6, 0.6) if olu else Color(1, 1, 1)
	ci.draw_set_transform(p + Vector2(0, -2) * k, 0, Vector2(1.0, 0.35))
	ci.draw_circle(Vector2.ZERO, 22.0 * k, Color(0, 0, 0, 0.25))
	ci.draw_set_transform(Vector2.ZERO)
	ci.draw_line(p + Vector2(-2, -6) * k, p + Vector2(18, -6) * k, pal.pantolon * soluk, 6.0 * k)
	ci.draw_rect(Rect2(p + Vector2(-16, -12) * k, Vector2(16, 12) * k), pal.gomlek * soluk)
	ci.draw_rect(Rect2(p + Vector2(-14, -11) * k, Vector2(5, 10) * k), pal.yelek * soluk)
	ci.draw_circle(p + Vector2(-22, -7) * k, 7.5 * k, pal.ten * soluk)
	if olu:
		ci.draw_line(p + Vector2(-25, -10) * k, p + Vector2(-19, -4) * k, Color(0.15, 0.1, 0.1), 1.6 * k)
		ci.draw_line(p + Vector2(-25, -4) * k, p + Vector2(-19, -10) * k, Color(0.15, 0.1, 0.1), 1.6 * k)


## Paletin kıyafet renklerini ton kadar kaydırır (ten ve saç korunur). Önbellekli.
static var _tonlu := {}


static func tonla(pal: Dictionary, ton: float) -> Dictionary:
	var anahtar := str(pal.get("yelek", Color.WHITE)) + str(snappedf(ton, 0.05))
	if _tonlu.has(anahtar):
		return _tonlu[anahtar]
	var y := pal.duplicate()
	for k in ["yelek", "pantolon", "sapka"]:
		if y.has(k):
			var c: Color = y[k]
			c.h = fposmod(c.h + ton * 0.35 - 0.175, 1.0)
			y[k] = c
	_tonlu[anahtar] = y
	return y
