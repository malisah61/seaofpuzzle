extends Control
## DÜKKÂN EKRANI (G3) — limanda NPC'den açılır (Silahçı, Terzi, Gemi Donatıcısı...). Sekmeler: Silah & Zırh, Kıyafet,
## Gemi (sınıf + yükseltme), Gemi Eşyası, Tayfa. Eşyayı kime alacağını seç (Kaptan ya da mürettebat), kart üstündeki
## tuşla al/kuşan. Sağda önizleme: kıyafetli karakter (composite katmanlar) ya da katmanlı gemi + savaşa yansıyan statlar.
## Satın alma oyun.dukkan_al() ile yapılır (altın düşer, stat değişir, kayda yazılır). Fare ve dokunmatik çalışır.
## G18 (30 Kasım): GENEL "her şeyi satan" menü YOK. Satıcıdan açılınca (oyun.dukkan_satici) yalnız O satıcının stoğu
## görünür (başlıkta adı, tek sekme, kartta stok adedi; tükenen "Tükendi"); satıcısız açılış (liman tayfa salonu)
## yalnız istenen tek sekmeyi gösterir.

## G22: tam ekran ve opak — açıkken arkadaki dünya çizilmez (oyun.gd _ortu_guncelle; görüntü değişmez)
var tam_ekran_opak := true

signal kapandi

const Dukkan := preload("res://betikler/dukkan.gd")
const KG := preload("res://betikler/karakter_gorunum.gd")
const Karakter := preload("res://betikler/karakter.gd")
const GemiGorunum := preload("res://betikler/gemi_gorunum.gd")
const Rpg := preload("res://betikler/durum/rpg.gd")
const Satici := preload("res://betikler/satici.gd")
const Ticaret := preload("res://betikler/ticaret.gd")
const SEKMELER := [["silah", "Silah & Zırh"], ["kiyafet", "Kıyafet"], ["gemi", "Gemi"], ["gemi_esya", "Gemi Eşyası"], ["tayfa", "Tayfa"]]
const YAZI := Color(1.0, 0.95, 0.84)
const SOLUK := Color(0.85, 0.78, 0.65)

var oyun: Node
var sekme := "silah"
var baslik := "Dükkân"
var hedef := 0                 # 0 = kaptan, 1.. = ayaktaki mürettebat
var _tuslar: Array = []        # [Rect2, eylem, veri]
var _zaman := 0.0
var _mesaj := ""
var _mesaj_sure := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func ac(o: Node, ilk_sekme := "silah", ad := "Dükkân") -> void:
	oyun = o
	sekme = ilk_sekme
	baslik = ad


func _process(d: float) -> void:
	_zaman += d
	_mesaj_sure = maxf(0.0, _mesaj_sure - d)
	queue_redraw()


func hedef_uye() -> Dictionary:
	var l := _hedefler()
	return l[clampi(hedef, 0, l.size() - 1)]


func _hedefler() -> Array:
	var l: Array = [oyun.kaptan()]
	for u in oyun.kadro():
		if Rpg.ayakta(u):
			l.append(u)
	return l


func satici() -> Dictionary:
	return oyun.dukkan_satici if oyun != null and "dukkan_satici" in oyun else {}


## Satıcı stoğunda kaptan/mürettebat eşyası var mı (hedef seçimi ve karakter önizlemesi için)?
func esya_var() -> bool:
	if satici().is_empty():
		return sekme in ["silah", "kiyafet"]
	for st in Satici.satirlar(satici()):
		if st.tur == "esya":
			return true
	return false


## G18: satıcının kendi stoğundan satırlar.
func _satici_satirlari() -> Array:
	var l: Array = []
	var g: Dictionary = oyun.durum.gemi
	var k := satici()
	var u := hedef_uye()
	var dolu: int = oyun.kadro().filter(func(v): return str(v.durum) != "olu").size()
	for st in Satici.satirlar(k):
		var tur := str(st.tur)
		var id := str(st.id)
		var adet := int(st.adet)
		var f: int = oyun.satici_fiyat(str(st.k))
		var s := {"tur": tur, "id": id, "fiyat": f, "durum": "al", "adet": adet, "bonus": ""}
		match tur:
			"esya":
				var e := Dukkan.esya(id)
				s.ad = "%s (%s)" % [e.get("ad", id), Dukkan.yuva_adi(str(e.get("yuva", "")))]
				s.bonus = Dukkan.bonus_yazi(e.get("bonus", {}))
				s.seviye = int(e.get("seviye", 1))
				s.yuva = e.get("yuva", "")
				if str(u.get("kusanilan", {}).get(str(e.get("yuva", "")), "")) == id:
					s.durum = "takili"
				elif (oyun.durum.sandik as Array).has(id):
					s.durum = "sandik"
			"gemi_esya":
				var e := Dukkan.gemi_esyasi(id)
				s.ad = str(e.get("ad", id))
				s.bonus = Dukkan.bonus_yazi(e.get("bonus", {}))
				if Dukkan.engel("gemi_esya", id, g) == "takılı":
					s.durum = "takili"
			"yukseltme":
				var y := Dukkan.yukseltme(id)
				var sv := int(g.get(id, 0))
				s.ad = "%s (sv %d)" % [y.get("ad", id), sv]
				if id == "top_sayi":
					s.ad = "%s (%d/%d)" % [y.ad, sv, int(Dukkan.sinif(str(g.sinif)).top_yuva)]
				elif id == "top_kalite":
					s.ad = "%s: %s" % [y.ad, str((y.adlar as Array)[clampi(sv - 1, 0, 2)])]
				s.bonus = Dukkan.bonus_yazi(y.get("seviye_bonus", {})) + " / seviye"
				var en := Dukkan.engel("yukseltme", id, g)
				if en != "":
					s.durum = "engel"
					s.engel = en
			"sinif":
				var ss := Dukkan.sonraki_sinif(str(g.sinif))
				if ss.is_empty():
					s.ad = "Yeni gemi: —"
					s.durum = "engel"
					s.engel = "en büyük sınıf"
				else:
					s.ad = "Yeni gemi: %s" % ss.ad
					s.bonus = "Top yuvası %d · Kadro %d · Ambar %d · Gövde %d" % [int(ss.top_yuva), int(ss.kadro), int(ss.ambar), int(ss.govde_max)]
			"murettebat":
				s.ad = Rpg.sinif_adi(id)
				s.bonus = str(Rpg.veri("murettebat").get("siniflar", {}).get(id, {}).get("aciklama", ""))
				var en := Dukkan.engel("murettebat", id, g, {}, dolu)
				if en != "":
					s.durum = "engel"
					s.engel = en
			"hizmet":
				var h := Satici.hizmet(id)
				s.ad = str(h.get("ad", id))
				s.bonus = str(h.get("aciklama", ""))
				if id == "fidye":
					s.bonus = "%d rehine · %s" % [(oyun.durum.rehineler as Array).size(), s.bonus]
			"mal":
				var m := Ticaret.mal(id)
				var var_olan := int(oyun.durum.kargo.get(id, 0))
				s.ad = "%s (ambarda %d)" % [m.get("ad", id), var_olan]
				s.bonus = "Ambar %d/%d" % [Ticaret.dolu(oyun.durum.kargo), Ticaret.kapasite(g)]
		if adet == 0 and s.durum == "al":
			s.durum = "engel"
			s.engel = "Tükendi"
		l.append(s)
		if tur == "mal" and int(oyun.durum.kargo.get(id, 0)) > 0:
			l.append({"tur": "mal_sat", "id": id, "ad": "Sat: %s" % Ticaret.mal(id).get("ad", id), "bonus": "Ambarda %d" % int(oyun.durum.kargo.get(id, 0)),
				"fiyat": oyun.satici_fiyat("mal_sat:" + id), "durum": "sat", "adet": -1})
	return l


## Sekmedeki satırlar: [{tur, id, ad, bonus, fiyat, durum: al|takili|sandik|engel, engel}]
func satirlar() -> Array:
	if not satici().is_empty():
		return _satici_satirlari()
	var l: Array = []
	var g: Dictionary = oyun.durum.gemi
	match sekme:
		"silah", "kiyafet":
			var yuvalar := ["silah", "zirh"] if sekme == "silah" else ["sapka", "ceket", "tilsim"]
			var u := hedef_uye()
			for e in Dukkan.esyalar(yuvalar):
				if int(e.fiyat) <= 0:
					continue
				var dur := "al"
				if str(u.get("kusanilan", {}).get(str(e.yuva), "")) == str(e.id):
					dur = "takili"
				elif (oyun.durum.sandik as Array).has(e.id):
					dur = "sandik"
				l.append({"tur": "esya", "id": e.id, "ad": "%s (%s)" % [e.ad, Dukkan.yuva_adi(str(e.yuva))], "bonus": Dukkan.bonus_yazi(e.bonus), "fiyat": int(e.fiyat), "durum": dur, "seviye": int(e.seviye), "yuva": e.yuva})
		"gemi":
			var ss := Dukkan.sonraki_sinif(str(g.sinif))
			if not ss.is_empty():
				l.append({"tur": "sinif", "id": "", "ad": "Yeni gemi: %s" % ss.ad, "bonus": "Top yuvası %d · Kadro %d · Ambar %d · Gövde %d" % [int(ss.top_yuva), int(ss.kadro), int(ss.ambar), int(ss.govde_max)],
					"fiyat": Dukkan.fiyat("sinif", "", g), "durum": "al"})
			for y in Dukkan.gemi_verisi().get("yukseltmeler", []):
				var sv := int(g.get(y.id, 0))
				var en := Dukkan.engel("yukseltme", str(y.id), g)
				var ad := "%s (sv %d)" % [y.ad, sv]
				if y.id == "top_sayi":
					ad = "%s (%d/%d)" % [y.ad, sv, int(Dukkan.sinif(str(g.sinif)).top_yuva)]
				elif y.id == "top_kalite":
					ad = "%s: %s" % [y.ad, str((y.adlar as Array)[clampi(sv - 1, 0, 2)])]
				l.append({"tur": "yukseltme", "id": y.id, "ad": ad, "bonus": Dukkan.bonus_yazi(y.seviye_bonus) + " / seviye", "fiyat": Dukkan.fiyat("yukseltme", str(y.id), g),
					"durum": "al" if en == "" else "engel", "engel": en})
		"gemi_esya":
			for e in Dukkan.gemi_verisi().get("esyalar", []):
				var en := Dukkan.engel("gemi_esya", str(e.id), g)
				l.append({"tur": "gemi_esya", "id": e.id, "ad": e.ad, "bonus": Dukkan.bonus_yazi(e.bonus), "fiyat": int(e.fiyat), "durum": "takili" if en == "takılı" else "al"})
		"tayfa":
			var dolu: int = oyun.kadro().filter(func(u): return str(u.durum) != "olu").size()
			for s in Dukkan.KIRALAMA:
				if not (oyun.dukkan_alim as Array).is_empty() and not s in oyun.dukkan_alim:
					continue   # Aşama C: başka limanda yalnız limanın yetiştirdiği sınıflar
				var en := Dukkan.engel("murettebat", s, g, {}, dolu)
				l.append({"tur": "murettebat", "id": s, "ad": Rpg.sinif_adi(s), "bonus": str(Rpg.veri("murettebat").get("siniflar", {}).get(s, {}).get("aciklama", "")),
					"fiyat": Dukkan.fiyat("murettebat", s, g), "durum": "al" if en == "" else "engel", "engel": en})
	return l


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		for t in _tuslar:
			if (t[0] as Rect2).has_point(e.position):
				tikla(str(t[1]), t[2])
				return


func tikla(eylem: String, veri) -> void:
	match eylem:
		"kapat":
			kapandi.emit()
		"sekme":
			sekme = str(veri)
		"onceki":
			hedef = posmod(hedef - 1, _hedefler().size())
		"sonraki":
			hedef = posmod(hedef + 1, _hedefler().size())
		"al":
			var s: Dictionary = veri
			_mesaj = oyun.dukkan_al(str(s.tur), str(s.id), hedef_uye() if s.tur == "esya" else {})
			_mesaj_sure = 2.5


func _draw() -> void:
	_tuslar.clear()
	var f := ThemeDB.fallback_font
	var g := size
	draw_rect(Rect2(Vector2.ZERO, g), Color(0.12, 0.08, 0.05, 1.0))
	var tahta := 0.0
	while tahta < g.y:
		draw_line(Vector2(0, tahta), Vector2(g.x, tahta), Color(0.2, 0.13, 0.08), 2.0)
		tahta += 40.0
	_yazi(Vector2(28, 46), baslik, 28, Color(1, 0.85, 0.45))
	draw_circle(Vector2(g.x - 360, 38), 11, Color(1, 0.8, 0.25))
	_yazi(Vector2(g.x - 342, 46), "%d altın" % int(oyun.altin), 24, Color(1, 0.88, 0.45))
	_tus(Rect2(g.x - 170, 14, 150, 50), "Kapat", Color(0.45, 0.2, 0.12), "kapat", null)
	# Tek sekme (G18): satıcının kendi bölümü ya da istenen tek bölüm — genel menü yok
	var x := 24.0
	var sekme_ad := ""
	if not satici().is_empty():
		sekme_ad = Satici.sekme_adi(str(satici().tur))
	else:
		for s in SEKMELER:
			if s[0] == sekme:
				sekme_ad = s[1]
	var w0 := f.get_string_size(sekme_ad, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 34
	_tus(Rect2(x, 74, w0, 44), sekme_ad, Color(0.55, 0.36, 0.16), "sekme", sekme)
	if not satici().is_empty():
		_yazi(Vector2(x + w0 + 16, 104), "%s yalnız kendi malını satar · stok %d günde bir yenilenir" % [Satici.tur_adi(str(satici().tur)), int(Satici.veri().get("yenile_gun", 3))], 15, SOLUK)
	# Hedef seçimi (eşya satırlarında)
	var liste_ust := 132.0
	if esya_var():
		var u := hedef_uye()
		_tus(Rect2(24, 128, 54, 44), "◀", Color(0.3, 0.2, 0.12), "onceki", null)
		_yazi(Vector2(92, 158), ("Kime: %s (%s)" % [str(u.get("ad", "")), Rpg.sinif_adi(str(u.get("sinif", "tayfa")))]) if hedef > 0 else "Kime: Kaptan (sen)", 20, YAZI)
		_tus(Rect2(420, 128, 54, 44), "▶", Color(0.3, 0.2, 0.12), "sonraki", null)
		liste_ust = 184.0
	# Kartlar (2 sütun)
	var l := satirlar()
	var kw := 322.0
	var kh := minf(86.0, (g.y - liste_ust - 20.0) / ceil(l.size() / 2.0) - 8.0)
	for i in l.size():
		var s: Dictionary = l[i]
		var r := Rect2(24 + (i % 2) * (kw + 12), liste_ust + (i / 2) * (kh + 8), kw, kh)
		draw_rect(r, Color(0.22, 0.14, 0.08, 0.95))
		draw_rect(r, Color(0.6, 0.42, 0.22), false, 1.5)
		_ikon(Rect2(r.position + Vector2(6, 6), Vector2(kh - 12, kh - 12)), s)
		var tx := r.position.x + kh + 2
		_yazi_sinirli(Vector2(tx, r.position.y + 22), str(s.ad), 16, YAZI, r.end.x - tx - 6)
		_yazi_sinirli(Vector2(tx, r.position.y + 42), str(s.bonus), 13, SOLUK, r.end.x - tx - 6)
		if int(s.get("adet", -1)) >= 0 and str(s.tur) != "mal_sat":
			_yazi(Vector2(tx, r.end.y - 10), "Stok: %d" % int(s.adet), 13, Color(0.75, 0.95, 0.7) if int(s.adet) > 0 else Color(1, 0.55, 0.45))
		var br := Rect2(r.end.x - 118, r.end.y - 34, 112, 30)
		match str(s.durum):
			"takili":
				_yazi(br.position + Vector2(14, 21), "Takılı ✓", 16, Color(0.6, 1, 0.6))
			"sandik":
				_tus(br, "Kuşan", Color(0.2, 0.4, 0.5), "al", s)
			"engel":
				_yazi(br.position + Vector2(0, 21), str(s.get("engel", "")), 14, Color(1, 0.55, 0.45) if str(s.get("engel", "")) == "Tükendi" else SOLUK)
			"sat":
				_tus(br, "Sat +%d" % int(s.fiyat), Color(0.45, 0.35, 0.12), "al", s)
			_:
				var fy := int(int(s.fiyat) * oyun.dukkan_indirimi())
				var yeter: bool = int(oyun.altin) >= fy
				var etiket := ("Al %d" % fy) + (" (%%10 dost)" if fy < int(s.fiyat) else "")
				if str(s.tur) == "hizmet" and str(s.id) == "fidye":
					etiket = "Sat +%d" % int(s.fiyat)
					yeter = true
				_tus(br, etiket, Color(0.2, 0.42, 0.2) if yeter else Color(0.3, 0.25, 0.22), "al", s)
	# Önizleme paneli
	var pr := Rect2(g.x - 560, 132, 536, g.y - 156)
	draw_rect(pr, Color(0.08, 0.05, 0.03, 0.85))
	draw_rect(pr, Color(0.6, 0.42, 0.22), false, 2.0)
	if esya_var():
		_karakter_onizleme(pr)
	else:
		_gemi_onizleme(pr)
	if _mesaj_sure > 0.0:
		var w := f.get_string_size(_mesaj, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 40
		var mr := Rect2((g.x - w) / 2.0, g.y - 64, w, 44)
		draw_rect(mr, Color(0.1, 0.06, 0.03, 0.95 * minf(1.0, _mesaj_sure)))
		_yazi(mr.position + Vector2(20, 30), _mesaj, 22, Color(1, 0.9, 0.5, minf(1.0, _mesaj_sure)))


func _karakter_onizleme(pr: Rect2) -> void:
	var u := hedef_uye()
	var kaptan_mi := hedef == 0
	draw_circle(pr.position + Vector2(150, 300), 120, Color(0.2, 0.14, 0.08))
	KG.ciz(self, u, pr.position + Vector2(150, 380), Vector2(0.35, 1), 0.0, false, 4.2, _zaman, "", kaptan_mi)   # G12: tek görünüm kaynağı
	KG.kaydet("dukkan", u, kaptan_mi)
	var x := pr.position.x + 290
	var y := pr.position.y + 40
	_yazi(Vector2(x, y), "Kuşanılanlar", 20, Color(1, 0.85, 0.45))
	y += 30
	for yv in ["silah", "zirh", "sapka", "ceket", "tilsim"]:
		var e := Dukkan.esya(str(u.get("kusanilan", {}).get(yv, "")))
		_yazi_sinirli(Vector2(x, y), "%s: %s" % [Dukkan.yuva_adi(yv), str(e.get("ad", "—"))], 15, YAZI, pr.end.x - x - 10)
		y += 24
	y += 14
	_yazi(Vector2(x, y), "Savaşa etkisi", 20, Color(1, 0.85, 0.45))
	y += 30
	if kaptan_mi:
		var tb := Dukkan.taraf_bonusu(u, oyun.kadro(), oyun.durum.gemi, "bordalama")
		var c := Rpg.carpanlar(oyun.kadro().filter(func(v): return Rpg.ayakta(v)), tb)
		for satir in ["Saldırı çarpanı A ×%.2f" % c.A, "Savunma çarpanı D ×%.2f" % c.D, "Can %d" % int(u.can_max), "Başlangıç kalkanı %d" % int(tb.kalkan)]:
			_yazi(Vector2(x, y), satir, 16, YAZI)
			y += 23
		var rb: Dictionary = tb.renk
		var rs: Array = []
		for r in Dukkan.RENKLER:
			if float(rb.get(r, 0.0)) > 0.001:
				rs.append("%s +%%%d" % [{"kirmizi": "Kırmızı", "mavi": "Mavi", "yesil": "Yeşil", "sari": "Sarı", "mor": "Mor"}[r], int(round(float(rb[r]) * 100))])
		if rs.is_empty():
			rs.append("—")
		_yazi(Vector2(x, y), "Taş bonusları:", 15, Color(1, 0.85, 0.5))
		for i in range(0, rs.size(), 2):
			y += 21
			_yazi(Vector2(x + 10, y), ", ".join(rs.slice(i, i + 2)), 15, Color(1, 0.85, 0.5))
	else:
		for satir in ["Saldırı %d" % int(Rpg.stat(u, "saldiri")), "Savunma %d" % int(Rpg.stat(u, "savunma")), "Hız %d" % int(Rpg.stat(u, "hiz")), "Can %d / %d" % [int(u.can), int(u.can_max)], "Sadakat %d" % int(u.get("sadakat", 50))]:
			_yazi(Vector2(x, y), satir, 16, YAZI)
			y += 23


func _gemi_onizleme(pr: Rect2) -> void:
	var g: Dictionary = oyun.durum.gemi
	var s := Dukkan.sinif(str(g.sinif))
	var boy := GemiGorunum.boyut(g)
	var olc := minf(2.0, 360.0 / boy.x)
	GemiGorunum.ciz(self, g, pr.position + Vector2(pr.size.x / 2.0, 125), 0.0, olc, _zaman)
	GemiGorunum.yan_ciz(self, g, pr.position + Vector2(pr.size.x / 2.0, 375), olc * 0.55, 1.0, _zaman)
	var y := pr.position.y + 420
	var x := pr.position.x + 24
	_yazi(Vector2(x, y), "%s · Gövde sv %d · Yelken sv %d" % [s.ad, int(g.govde), int(g.yelken)], 18, Color(1, 0.85, 0.45))
	y += 26
	_yazi_sinirli(Vector2(x, y), "Top %d/%d · Ambar %d · Kadro %d · Seyir ×%.2f · Gövde %d" % [int(g.top_sayi), int(s.top_yuva), Dukkan.gemi_ambar(g), Dukkan.gemi_kadro(g), Dukkan.gemi_harita_hiz(g), int(Dukkan.gemi_govde_max(g))], 15, YAZI, pr.size.x - 40)
	var gb := Dukkan.gemi_bonusu(g)
	var savas_b := {}
	for k in gb:
		if not k in ["harita_hiz", "govde_max", "ambar"]:
			savas_b[k] = gb[k]
	var parcalar: Array = Dukkan.bonus_yazi(savas_b).split(" · ") if not savas_b.is_empty() else []
	parcalar.append("top saldırısı +%%%d" % int(2 * int(g.top_sayi)))
	y += 26
	_yazi(Vector2(x, y), "Savaşa (yalnız gemideyken):", 15, Color(1, 0.85, 0.5))
	for i in range(0, parcalar.size(), 4):
		y += 20
		_yazi_sinirli(Vector2(x + 10, y), " · ".join(parcalar.slice(i, i + 4)), 14, Color(1, 0.85, 0.5), pr.size.x - 50)
	y += 24
	var es: Array = g.get("esyalar", [])
	_yazi_sinirli(Vector2(x, y), "Eşyalar: " + (", ".join(es.map(func(id): return Dukkan.gemi_esyasi(str(id)).get("ad", id))) if not es.is_empty() else "—"), 14, YAZI, pr.size.x - 40)


## Kart ikonu: Sprite Atölye ikonu (varliklar/uretilen/esya/<id>.png) yoksa kod çizimi.
func _ikon(r: Rect2, s: Dictionary) -> void:
	draw_rect(r, Color(0.32, 0.22, 0.13))
	var u := V_ikon(str(s.id))
	if u != null:
		draw_texture_rect(u, r, false)
		return
	var m := r.get_center()
	var k := r.size.x / 2.0
	match str(s.tur):
		"esya":
			match str(s.get("yuva", "")):
				"silah":
					draw_line(m + Vector2(-0.6, 0.6) * k, m + Vector2(0.65, -0.65) * k, Color(0.85, 0.88, 0.95), k * 0.16)
					draw_line(m + Vector2(-0.55, 0.15) * k, m + Vector2(-0.15, 0.55) * k, Color(0.85, 0.65, 0.2), k * 0.14)
				"zirh":
					draw_colored_polygon(PackedVector2Array([m + Vector2(-0.6, -0.6) * k, m + Vector2(0.6, -0.6) * k, m + Vector2(0.5, 0.6) * k, m + Vector2(-0.5, 0.6) * k]), Color(0.65, 0.66, 0.72))
				"sapka", "ceket":
					Karakter.ciz(self, "", m + Vector2(0, 0.72 * k), Vector2(0, 1), 0.0, false, k / 33.0, 0.0, "", "korsan", 0.0, Dukkan.giyim({"kusanilan": {str(s.yuva): s.id}}))
				_:
					draw_circle(m, k * 0.5, Color(1, 0.8, 0.3))
					draw_circle(m, k * 0.3, Color(0.9, 0.65, 0.15))
			for i in int(s.get("seviye", 1)):
				draw_circle(r.position + Vector2(8 + i * 10, r.size.y - 7), 3.5, Color(1, 0.85, 0.3))
		"sinif", "yukseltme", "gemi_esya":
			var g: Dictionary = (oyun.durum.gemi as Dictionary).duplicate(true)
			if s.tur == "gemi_esya":
				g.esyalar = [s.id]
			if s.tur == "sinif":
				Dukkan.uygula("sinif", "", g)
			GemiGorunum.ciz(self, g, m, -PI / 4.0, r.size.x * 0.9 / GemiGorunum.boyut(g).x, _zaman)
		"hizmet":
			# G18: hizmet ikonu (şişe / çekiç / kupa / rehin zinciri)
			match str(s.id):
				"onarim":
					draw_line(m + Vector2(-0.5, 0.5) * k, m + Vector2(0.35, -0.35) * k, Color(0.55, 0.35, 0.15), k * 0.16)
					draw_rect(Rect2(m + Vector2(0.1, -0.7) * k, Vector2(0.6, 0.4) * k), Color(0.6, 0.6, 0.66))
				"ziyafet", "soylenti":
					draw_rect(Rect2(m + Vector2(-0.4, -0.4) * k, Vector2(0.8, 0.9) * k), Color(0.75, 0.5, 0.2))
					draw_rect(Rect2(m + Vector2(-0.4, -0.55) * k, Vector2(0.8, 0.2) * k), Color(1, 0.97, 0.9))
				"fidye", "rehin_al":
					for i in 3:
						draw_arc(m + Vector2(-0.45 + i * 0.45, 0) * k, k * 0.22, 0, TAU, 16, Color(0.7, 0.7, 0.75), k * 0.08)
				_:
					draw_circle(m + Vector2(0, 0.2) * k, k * 0.45, Color(0.85, 0.2, 0.3) if s.id != "moral_iksiri" else Color(0.3, 0.5, 0.95))
					draw_rect(Rect2(m + Vector2(-0.12, -0.7) * k, Vector2(0.24, 0.5) * k), Color(0.85, 0.9, 0.95))
		"mal", "mal_sat":
			draw_rect(Rect2(m - Vector2(0.6, 0.5) * k, Vector2(1.2, 1.0) * k), Color(0.6, 0.4, 0.2))
			draw_line(m + Vector2(-0.6, 0) * k, m + Vector2(0.6, 0) * k, Color(0.35, 0.22, 0.1), k * 0.08)
			draw_line(m + Vector2(0, -0.5) * k, m + Vector2(0, 0.5) * k, Color(0.35, 0.22, 0.1), k * 0.08)
		"murettebat":
			Karakter.ciz(self, "", m + Vector2(0, k * 0.9), Vector2(0.3, 1), 0.0, false, k / 26.0, _zaman, "", str(s.id) if Karakter.PALETLER.has(str(s.id)) else "korsan")


static func V_ikon(id: String) -> Texture2D:
	return preload("res://betikler/varlik.gd").uretilen("esya/%s.png" % id)


func _tus(r: Rect2, metin: String, renk: Color, eylem: String, veri) -> void:
	draw_rect(r, renk)
	draw_rect(r, Color(0.95, 0.78, 0.45), false, 2.0)
	var f := ThemeDB.fallback_font
	var boy := 18 if r.size.y < 40 else 20
	var w := f.get_string_size(metin, HORIZONTAL_ALIGNMENT_LEFT, -1, boy).x
	_yazi(r.position + Vector2((r.size.x - w) / 2.0, r.size.y / 2.0 + boy * 0.36), metin, boy, YAZI)
	_tuslar.append([r, eylem, veri])


func _yazi(p: Vector2, s: String, boy: int, renk: Color) -> void:
	var f := ThemeDB.fallback_font
	draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, boy, 4, Color(0.05, 0.03, 0.02, renk.a))
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, boy, renk)


func _yazi_sinirli(p: Vector2, s: String, boy: int, renk: Color, w: float) -> void:
	var f := ThemeDB.fallback_font
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, w, boy, renk)
