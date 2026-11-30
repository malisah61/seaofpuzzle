extends Node2D
## KASABA — kara katmanı: zemin (yol, meydan), binalar, ağaçlar, NPC'ler ve karadaki korsan.
## İki katman: zemin bir kez çizilir (Zemin alt düğümü), nesneler her karede Y'ye göre sıralanıp çizilir
## (derinlik: karakter binanın önünden ve arkasından doğru geçer). Ekrandan uzaktayken hiç çizilmez.
## Görseller Kenney Medieval RTS (CC0); Sprite Atölye çıktısı (varliklar/uretilen/kasaba/<ad>.png) varsa o kullanılır.

const V := preload("res://betikler/varlik.gd")
const KG := preload("res://betikler/karakter_gorunum.gd")
const Karakter := preload("res://betikler/karakter.gd")
const Satici := preload("res://betikler/satici.gd")
const K := 64.0
const KONUSMA_MESAFE := 80.0

var veri: Dictionary
var ada: Dictionary              # deniz.gd'deki ada kaydı (rect, iskele)
var oyun: Node
var binalar: Array = []          # {doku, p, boy, engel: Rect2, ad, zemin}
var agaclar: Array = []          # {doku, p, boy, r}
var npcler: Array = []           # {id, p, ev, hedef, yon, adim, bekle, yuruyor, balon, balon_sure, duygu, duygu_sure, soguma}
var koylular: Array = []         # G16: halk dizisinin kendisi (eski Kenney köylüleri yerine; deneme sayımı için)
## G16 (30 Kasım): kasaba HALKI — tohumla üretilen köylü, balıkçı, muhafız, çocuk, gezgin, çırak. Her birinin adı,
## kıyafet paleti (tema tonlarıyla), 2-4 replikli konuşması ve GÜNLÜK RUTİNİ var: sabah iş yeri, öğle meydan/pazar,
## ikindi iş yeri, akşam meyhane, gece ev (evdeyken görünmez; muhafızların yarısı gece nöbette).
## {id, rol, ad, p, ev, is_yeri, nobet: [Vector2, Vector2], hedef, yon, adim, yuruyor, bekle, evde, takili, balon, balon_sure, soguma, sayfa, evre}
var halk: Array = []
var tema := {}                   # veri/ada_temalari.json teması (bina tonu, zemin, ağaçlar, roller)
var saat_zorla := -1.0           # önizleme/deneme: sabit saat (0-24); <0 ise dünya saatinden
var _diyalog_kayitli := false
var _bina_ton := Color(1, 1, 1)
var kaptan_veri := {}            # G12: oyuncu kaptanının kaydı (oyun.kaptan()) — görünüm karakter_gorunum.gd'den
var oyuncu = null                # karadaki korsan {p, yon, adim, yuruyor} ya da null
var cikis_noktasi := Vector2.ZERO
var no := -1                     # G13: kasaba sırası (dunya_sim.kasaba_iskeleleri ile aynı)
## G13: karaya inen AI korsanlar: [{k: korsan kaydı, kisiler: [{u, p, yon, adim, yuruyor, kaptan}], duraklar: [Vector2], icerde: bool, bina: ad, balon, balon_sure}]
var ziyaretciler: Array = []
var _bina_kapilari: Array = []   # [[ad, kapı noktası]] (adlı binalar: meyhane, dükkân, tersane...)
const ZIYARETCI_SOZLERI := ["Bu meyhanenin romu iyidir!", "Tayfa, oyalanmayın!", "Gülle fiyatları yine artmış.", "Sen de kimsin, kaptan?", "Rüzgâr dönmeden çıkmalıyız."]
const MEYDAN_SOZLERI := ["Hey sen! Kılıcın paslanmış mı?", "Ünlü kaptan sen misin? Düello?", "Teke tek dövüşecek cesaretin var mı?"]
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
	tema = Satici.tema(str(v.get("tema", "balikci_koyu")))
	var bt: Array = tema.get("bina_ton", [1, 1, 1])
	_bina_ton = Color(float(bt[0]), float(bt[1]), float(bt[2]))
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
	for b in binalar:
		if str(b.ad) != "":
			_bina_kapilari.append([b.ad, (b.p as Vector2) + Vector2(0, 30)])
	for n in v.npcler:
		if n.has("palet") and n.palet is Dictionary:
			Karakter.ek_paletler[str(n.id)] = _palet_cevir(n.palet)   # üretilen kasabanın satıcısı (kasaba_uretici)
		var p := kose + Vector2(float(n.x), float(n.y)) * K
		npcler.append({"id": str(n.id), "p": p, "ev": p, "hedef": p, "yon": Vector2.DOWN, "adim": 0.0, "bekle": _rng.randf_range(1, 4),
			"yuruyor": false, "balon": "", "balon_sure": 0.0, "duygu": "", "duygu_sure": 0.0, "soguma": 0.0})
	# Ağaçlar ve kayalar: yollardan, binalardan ve NPC'lerden uzak rastgele noktalar
	var cevre: Array = tema.get("cevre", ["cevre_01", "cevre_02", "cevre_03", "cevre_21", "cevre_01", "cevre_12", "cevre_19", "cevre_07"])
	var deneme := 0
	while agaclar.size() < 16 and deneme < 400:
		deneme += 1
		var p := kose + Vector2(_rng.randf_range(0.9, r.size.x / K - 0.9), _rng.randf_range(1.2, r.size.y / K - 0.6)) * K
		if _yol_ustu(p, 0.7) or not _bos(p, 55.0):
			continue
		var g: String = cevre[_rng.randi() % cevre.size()]
		var buyuk: bool = g in ["cevre_01", "cevre_02", "cevre_03", "cevre_21"]
		agaclar.append({"doku": V.doku("kasaba/%s.png" % g), "p": p, "boy": 104.0 if buyuk else 72.0, "r": 12.0 if buyuk else 9.0})
	_halk_kur()
	koylular = halk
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
	for h in halk:
		if h.evde:
			continue
		var m: float = p.distance_to(h.p)
		if m < en_m - 10.0:   # adlı NPC'ler (satıcı, görevci) eşit uzaklıkta önceliklidir
			en_m = m + 10.0
			en = h
	return en


## G13: oyuncuya yakın, karada (binada değil) dolaşan korsan kaptanı.
func en_yakin_ziyaretci(p: Vector2) -> Dictionary:
	for z in ziyaretciler:
		if z.icerde or (z.kisiler as Array).is_empty():
			continue
		if p.distance_to(z.kisiler[0].p) < KONUSMA_MESAFE:
			return z.k
	return {}


## G13: dunya_sim'deki demirli korsanlarla eşleşir; her birinin kaptanı ve en çok 2 tayfası iskeleden inip
## iki binaya (meyhane / dükkân / tersane...) uğrar ve gemiye döner. Yol demir süresinden hesaplanır (kayıt gerekmez).
func _ziyaretci_isle(delta: float) -> void:
	var sim: Node = oyun.sim if oyun != null and "sim" in oyun else null
	if sim == null or no < 0:
		ziyaretciler.clear()
		return
	var simdiki: Array = sim.ziyaretciler(no)
	for i in range(ziyaretciler.size() - 1, -1, -1):
		if not simdiki.has(ziyaretciler[i].k):
			ziyaretciler.remove_at(i)
	for k in simdiki:
		var z: Dictionary = {}
		for e in ziyaretciler:
			if e.k == k:
				z = e
		if z.is_empty():
			z = _ziyaretci_kur(k)
			ziyaretciler.append(z)
		var t: float = clampf(float(k.demir.gecen) / maxf(1.0, float(k.demir.sure)), 0.0, 1.0)
		# Zaman çizelgesi: in → 1. bina (içeri gir) → 2. bina → gemiye dön
		var d: Array = z.duraklar
		var yer := Vector2.ZERO
		var yuruyor := true
		z.icerde = false
		z.bina = ""
		if t < 0.12:
			yer = d[0].lerp(d[1], t / 0.12)
		elif t < 0.42:
			yer = d[1]
			yuruyor = false
			z.icerde = t > 0.17 and t < 0.37
			z.bina = str(z.adlar[0])
		elif t < 0.54:
			yer = d[1].lerp(d[2], (t - 0.42) / 0.12)
		elif t < 0.84:
			yer = d[2]
			yuruyor = false
			z.icerde = t > 0.59 and t < 0.79
			z.bina = str(z.adlar[1])
		else:
			yer = d[2].lerp(d[0], (t - 0.84) / 0.16)
		for j in (z.kisiler as Array).size():
			var ki: Dictionary = z.kisiler[j]
			var hedef := yer + Vector2(-26.0 * j, 14.0 * j) + (Vector2(sin(_zaman * 0.8 + j) * 10.0, 0) if not yuruyor else Vector2.ZERO)
			var f: Vector2 = hedef - ki.p
			ki.yuruyor = f.length() > 2.0
			if ki.yuruyor:
				ki.yon = f.normalized()
				ki.adim += delta * 9.0
			ki.p = ki.p.lerp(hedef, clampf(delta * 6.0, 0.0, 1.0))
		z.balon_sure = maxf(0.0, float(z.balon_sure) - delta)
		if oyuncu != null and not z.icerde and z.balon_sure <= 0.0 and (z.kisiler[0].p as Vector2).distance_to(oyuncu.p) < 220.0 and _rng.randf() < delta * 0.5:
			var saldirgan := str(k.get("kisilik", "")) == "saldirgan"
			var l: Array = MEYDAN_SOZLERI if saldirgan else ZIYARETCI_SOZLERI
			z.balon = l[_rng.randi() % l.size()]
			z.balon_sure = 3.0


func _ziyaretci_kur(k: Dictionary) -> Dictionary:
	var kisiler: Array = [{"u": k.kaptan, "p": cikis_noktasi, "yon": Vector2.LEFT, "adim": 0.0, "yuruyor": true, "kaptan": true}]
	var tayfa: Array = (k.get("kadro", []) as Array).filter(func(u): return str(u.get("durum", "")) != "olu")
	for j in mini(2, tayfa.size()):
		kisiler.append({"u": tayfa[j], "p": cikis_noktasi + Vector2(20 + j * 20, 0), "yon": Vector2.LEFT, "adim": 0.0, "yuruyor": true, "kaptan": false})
	var kapilar: Array = _bina_kapilari.duplicate()
	if kapilar.size() < 2:
		kapilar = [["Meydan", cikis_noktasi + Vector2(-300, 0)], ["Çarşı", cikis_noktasi + Vector2(-500, 40)]]
	var a: int = int(k.get("no", 0)) % kapilar.size()
	var b: int = (a + 1 + int(k.get("no", 0)) / 3) % kapilar.size()
	if b == a:
		b = (a + 1) % kapilar.size()
	return {"k": k, "kisiler": kisiler, "duraklar": [cikis_noktasi, kapilar[a][1], kapilar[b][1]], "adlar": [kapilar[a][0], kapilar[b][0]],
		"icerde": false, "bina": "", "balon": "", "balon_sure": 0.0}


func duygu_goster(id: String, duygu: String) -> void:
	for n in npcler:
		if n.id == id:
			n.duygu = duygu
			n.duygu_sure = 2.5


func yakin_mi(p: Vector2, pay := 1250.0) -> bool:
	return (ada.rect as Rect2).grow(pay).has_point(p)


func _process(delta: float) -> void:
	_zaman += delta
	if not _diyalog_kayitli and oyun != null and "diyalog" in oyun and oyun.diyalog != null and not (oyun.diyalog.veri as Dictionary).is_empty():
		diyaloglari_kaydet(oyun.diyalog)
	var kamera_p: Vector2 = oyun.kamera_noktasi() if oyun != null else Vector2.ZERO
	var gorunur := yakin_mi(kamera_p)
	visible = gorunur
	if not gorunur:
		return   # telefon performansı: uzaktaki kasaba hiç işlenmez
	var oy_p: Vector2 = oyuncu.p if oyuncu != null else Vector2(-99999, -99999)
	_ziyaretci_isle(delta)
	_npc_sohbet_isle(delta)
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
	_halk_isle(delta, oy_p)
	queue_redraw()


# --- Çizim -----------------------------------------------------------------------

## G14: aynı kasabadaki iki NPC arada bir kendi aralarında konuşur (veri/npc_konusma.json _npc_sohbetleri;
## {haber} gibi yer tutucular dünya haberleriyle dolar). Oyuncu yakındayken ve kasaba görünürken çalışır.
var _sohbet_sayac := 6.0
var _sohbet: Dictionary = {}       # {a, b, satirlar, sira, sure}


func _npc_sohbet_isle(delta: float) -> void:
	if oyuncu == null or oyun == null:
		return
	if not _sohbet.is_empty():
		_sohbet.sure -= delta
		if _sohbet.sure <= 0.0:
			_sohbet.sira += 1
			if _sohbet.sira >= (_sohbet.satirlar as Array).size():
				_sohbet = {}
				return
			_sohbet.sure = 3.2
			_sohbet_balon()
		return
	_sohbet_sayac -= delta
	if _sohbet_sayac > 0.0:
		return
	_sohbet_sayac = _rng.randf_range(10.0, 18.0)
	var tum: Array = oyun.diyalog.veri.get("_npc_sohbetleri", []) if "diyalog" in oyun and oyun.diyalog != null else []
	var uygun: Array = []
	for c in tum:
		var na := _npc(str(c.a))
		var nb := _npc(str(c.b))
		if not na.is_empty() and not nb.is_empty() and (na.p as Vector2).distance_to(oyuncu.p) < 600.0:
			uygun.append(c)
	if uygun.is_empty():
		return
	var c: Dictionary = uygun[_rng.randi() % uygun.size()]
	_sohbet = {"a": str(c.a), "b": str(c.b), "satirlar": c.satirlar, "sira": 0, "sure": 3.2}
	_sohbet_balon()


func _sohbet_balon() -> void:
	var konusan := _npc(_sohbet.a if _sohbet.sira % 2 == 0 else _sohbet.b)
	if konusan.is_empty():
		return
	var m := str(_sohbet.satirlar[_sohbet.sira])
	var dg: Dictionary = oyun.npc_degiskenleri() if oyun.has_method("npc_degiskenleri") else {}
	for k in dg:
		m = m.replace("{" + str(k) + "}", str(dg[k]))
	if m.length() > 64:
		m = m.substr(0, 62) + "…"
	konusan.balon = m
	konusan.balon_sure = 3.0
	konusan.soguma = 6.0


func _npc(id: String) -> Dictionary:
	for n in npcler:
		if n.id == id:
			return n
	return {}


func zemin_ciz(ci: CanvasItem) -> void:
	var kose: Vector2 = (ada.rect as Rect2).position
	var kum: Texture2D = V.doku("kasaba/%s.png" % str(tema.get("zemin", "zemin_01")))
	var tas: Texture2D = V.doku("kasaba/%s.png" % str(tema.get("meydan_zemin", "zemin_15")))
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
	var kp: Vector2 = oyun.kamera_noktasi() if oyun != null else (ada.rect as Rect2).get_center()
	var gor := Rect2(kp - Vector2(800, 480), Vector2(1600, 960))   # ekran dışı karakterler çizilmez (telefon)
	for b in binalar:
		if not b.zemin:
			liste.append([b.p.y - b.boy * 0.12, 0, b])
	for a in agaclar:
		liste.append([a.p.y, 1, a])
	for n in npcler:
		if gor.has_point(n.p):
			liste.append([n.p.y, 2, n])
	for h in halk:
		if not h.evde and gor.has_point(h.p):
			liste.append([h.p.y, 3, h])
	if oyuncu != null:
		liste.append([oyuncu.p.y, 4, oyuncu])
	for z in ziyaretciler:
		if not z.icerde:
			for ki in z.kisiler:
				liste.append([ki.p.y, 5, ki])
	liste.sort_custom(func(x, y): return x[0] < y[0])
	for e in liste:
		var d: Dictionary = e[2]
		match e[1]:
			0:
				var t: Texture2D = d.doku
				var oran := float(t.get_height()) / float(t.get_width())   # atölye görselleri kare olmayabilir
				draw_texture_rect(t, Rect2(d.p - Vector2(d.boy * 0.5, d.boy * oran * 0.92), Vector2(d.boy, d.boy * oran)), false, _bina_ton)
			1:
				var t: Texture2D = d.doku
				var s := 1.0 + sin(_zaman * 1.3 + d.p.x) * 0.015
				draw_texture_rect(t, Rect2(d.p - Vector2(d.boy * 0.5 * s, d.boy * 0.85), Vector2(d.boy * s, d.boy)), false)
			2:
				# chibi sayfası (büyük kafalı, tombul) kod çizimiyle aynı boyda görünsün
				Karakter.ciz(self, d.id, d.p, d.yon, d.adim, d.yuruyor, 1.55 if Karakter.sayfa(d.id) != null else 1.0, _zaman)
			3:
				# G16: halk (Sprite Atölye köylü sayfası varsa o, yoksa tema paletli kod çizimi)
				var sf: String = d.sayfa
				Karakter.ciz(self, sf, d.p, d.yon, d.adim, d.yuruyor, (1.4 if sf != "" else 0.95), _zaman, "", d.id)
			4:
				# G12: karadaki kaptan da tek görünüm kaynağından (gemideki/savaştaki ile aynı kıyafet)
				KG.ciz(self, kaptan_veri, d.p, d.yon, d.adim, d.yuruyor, 1.1, _zaman, "", true)
				KG.kaydet("kara", kaptan_veri, true)
			5:
				# G13: karaya inen AI korsan (görünüm tek kaynaktan, G12)
				KG.ciz(self, d.u, d.p, d.yon, d.adim, d.yuruyor, 1.0 if d.kaptan else 0.9, _zaman)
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
		if not gor.has_point(n.p):
			continue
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
	var oy_p: Vector2 = oyuncu.p if oyuncu != null else Vector2(-99999, -99999)
	for h in halk:
		if h.evde or not gor.has_point(h.p):
			continue
		if h.p.distance_to(oy_p) < 200.0:   # halkın adı yalnız yakındayken (kalabalıkta yazı kirliliği olmasın)
			var hs := font.get_string_size(h.ad, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
			var hp: Vector2 = h.p + Vector2(-hs.x / 2.0, -54)
			draw_string_outline(font, hp, h.ad, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0.1, 0.06, 0.03, 0.85))
			draw_string(font, hp, h.ad, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.92, 0.95, 1.0))
		if h.balon_sure > 0.0:
			_balon_ciz(h.p + Vector2(0, -60), h.balon, h.balon_sure)
	# G13: korsan kaptanların ad etiketi / "içeride" yazısı ve sözleri
	for z in ziyaretciler:
		var kk: Dictionary = z.k
		var etiket := "%s (Sv %d)" % [kk.ad, int(kk.get("seviye", 1))]
		var ep: Vector2 = z.kisiler[0].p + Vector2(0, -62)
		if z.icerde:
			etiket = "%s — %s içinde" % [kk.ad, z.bina]
			ep = z.duraklar[0 if z.bina == "" else (1 if z.bina == z.adlar[0] else 2)] + Vector2(0, -70)
		var es := font.get_string_size(etiket, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
		draw_string_outline(font, ep - Vector2(es.x / 2.0, 0), etiket, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(0.25, 0.03, 0.03, 0.9))
		draw_string(font, ep - Vector2(es.x / 2.0, 0), etiket, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 0.75, 0.6))
		if not z.icerde and float(z.balon_sure) > 0.0:
			_balon_ciz(z.kisiler[0].p + Vector2(0, -78), str(z.balon), float(z.balon_sure))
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


# --- G16: kasaba halkı ve günlük rutin ------------------------------------------------------

const ROL_HIZ := {"cocuk": 52.0, "muhafiz": 36.0, "gezgin": 30.0}
const SATICI_SOZLERI := {
	"silahci": ["Kılıç, pala, tabanca... Hepsi elimden geçti, hepsi keskin.", "Silah bilmeyen kaptan çabuk batar. Seninki paslanmış mı?"],
	"zirhci": ["Zırhsız denize çıkan ikinci kez çıkamaz! Bir bak.", "Zincir halkaları tek tek ben ördüm."],
	"terzi": ["Kumaşlarım uzak limanlardan geldi. Kaptan dediğin şık olur!", "Şapkasız kaptan, yelkensiz gemi gibidir."],
	"kuyumcu": ["Bu tılsımlar boş süs değil kaptan, şans taşır.", "Mercan da altın da bende; bak, seç."],
	"tersane": ["Gemin inliyor kaptan, duyuyorum. Gel kızağa çekelim.", "Kalafat, gövde, ambar... Tersanede her iş görülür."],
	"top_dokumcu": ["Toplarımın sesi üç ada öteden duyulur!", "Tunç döküm, ejder ağzı... Ateşe hazır."],
	"yelkenci": ["Rüzgârı tutan yelken benden çıkar.", "Sancağın yırtılmış kaptan, yenisi lazım."],
	"eczaci": ["Merhem, iksir, sargı bezi... Yaralı tayfan mı var?", "Deniz insanı hasta eder, ben iyi ederim."],
	"meyhaneci": ["Gel otur kaptan! Tayfa arıyorsan doğru yerdesin.", "Burada her söylenti bir kadeh romla başlar."],
	"rehin_tuccari": ["Esir mi getirdin? Hesabı adil yaparım.", "Fidye işi sabır işidir kaptan."],
	"tuccar": ["Ucuz al, pahalı sat: bütün sır bu!", "Ambarın boş mu? Benim mallarım tam ambarlık."],
}


## Dünya saati (0-24). Gün dunya_sim'den (1 gün = GUN_SN saniye, gün 06:00'da başlar); simülasyon kapalıysa (deneme)
## sabah 10:00 — önizleme saat_zorla ile istediği saati verir.
func saat() -> float:
	if saat_zorla >= 0.0:
		return saat_zorla
	var sim: Node = oyun.sim if oyun != null and "sim" in oyun else null
	if sim != null and bool(sim.etkin):
		return fmod(6.0 + float(sim._sayac) / float(sim.GUN_SN) * 24.0, 24.0)
	return 10.0


## Saate göre rutin evresi: is | meydan | meyhane | ev
static func evre(saat_: float, rol: String, sira: int) -> String:
	if saat_ >= 6.0 and saat_ < 11.0:
		return "is"
	if saat_ >= 11.0 and saat_ < 14.0:
		return "is" if rol == "muhafiz" and sira % 2 == 0 else "meydan"
	if saat_ >= 14.0 and saat_ < 19.0:
		return "is"
	if saat_ >= 19.0 and saat_ < 23.0:
		if rol == "cocuk":
			return "ev"
		return "is" if rol == "muhafiz" else "meyhane"
	return "is" if rol == "muhafiz" and sira % 2 == 0 else "ev"   # gece: muhafızların yarısı nöbette


func _kapi(ad_parca: String) -> Vector2:
	for k in _bina_kapilari:
		if str(k[0]).findn(ad_parca) >= 0:
			return k[1]
	return Vector2.INF


func meydan_merkezi() -> Vector2:
	var kose: Vector2 = (ada.rect as Rect2).position
	var m: Array = veri.meydan
	return kose + Vector2(float(m[0]) + float(m[2]) / 2.0, float(m[1]) + float(m[3]) / 2.0) * K


func _yakin_yurunur(p: Vector2, yaricap: float, rng: RandomNumberGenerator) -> Vector2:
	for i in 24:
		var q := p + Vector2(rng.randf_range(-yaricap, yaricap), rng.randf_range(-yaricap * 0.6, yaricap * 0.6))
		if yuruyebilir(q):
			return q
	return p if yuruyebilir(p) else meydan_merkezi()


func _rastgele_yurunur(rng: RandomNumberGenerator, alt_yari := false) -> Vector2:
	var r: Rect2 = ada.rect
	for i in 60:
		var q := r.position + Vector2(rng.randf_range(1.2 * K, r.size.x - 1.2 * K), rng.randf_range((r.size.y * 0.55 if alt_yari else 1.6 * K), r.size.y - 0.9 * K))
		if yuruyebilir(q):
			return q
	return meydan_merkezi()


func _palet_cevir(p: Dictionary) -> Dictionary:
	var pal := {}
	for k in p:
		var v = p[k]
		pal[k] = Color(float(v[0]), float(v[1]), float(v[2])) if v is Array else v
	return pal


func _renk(rng: RandomNumberGenerator, s: float, v: float, ton: Color, kar: float) -> Color:
	return Color.from_hsv(rng.randf(), s, v).lerp(ton, kar)


func _halk_paleti(rd: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var tenler := [Color(0.96, 0.8, 0.64), Color(0.9, 0.7, 0.54), Color(0.78, 0.57, 0.42), Color(0.62, 0.44, 0.31), Color(0.93, 0.75, 0.6)]
	var saclar := [Color(0.1, 0.08, 0.06), Color(0.35, 0.2, 0.08), Color(0.6, 0.4, 0.2), Color(0.82, 0.82, 0.8), Color(0.55, 0.25, 0.1)]
	var kt: Array = tema.get("kiyafet_ton", [0.5, 0.5, 0.5, 0.2])
	var ton := Color(float(kt[0]), float(kt[1]), float(kt[2]))
	var kar := float(kt[3])
	var etek := rng.randf() < float(rd.get("etek", 0.3))
	var sapkalar: Array = rd.get("sapka", ["yok"])
	var aletler: Array = rd.get("alet", ["yok"])
	return {"ten": tenler[rng.randi() % tenler.size()], "sac": saclar[rng.randi() % saclar.size()], "gomlek": _renk(rng, 0.25, 0.92, ton, kar),
		"yelek": _renk(rng, 0.55, 0.62, ton, kar), "pantolon": _renk(rng, 0.35, 0.4, ton, kar), "sapka": _renk(rng, 0.6, 0.7, ton, kar),
		"sapka_tur": str(sapkalar[rng.randi() % sapkalar.size()]), "sakal": not etek and rng.randf() < 0.4,
		"alet": str(aletler[rng.randi() % aletler.size()]), "etek": etek, "cocuk": bool(rd.get("cocuk", false))}


## Halkı tohumla kurar: sayı = hedef (veri.npc_hedef ya da ada alanından 6-20) − adlı NPC'ler (en az 3).
func _halk_kur() -> void:
	halk.clear()
	var hrng := RandomNumberGenerator.new()
	hrng.seed = int(veri.get("tohum", 1)) * 7919 + 13
	var tv := Satici.tema_verisi()
	var roller: Dictionary = tema.get("roller", {"koylu": 1})
	var b: Array = veri.get("boyut", [12, 9])
	var hedef := int(veri.get("npc_hedef", clampi(int(float(b[0]) * float(b[1]) / 9.0), 6, 20)))
	var sayi := maxi(3, hedef - npcler.size())
	var toplam := 0
	for k in roller:
		toplam += int(roller[k])
	var konut: Array = []
	for bn in binalar:
		if str(bn.ad) == "" and not bn.zemin:
			konut.append((bn.p as Vector2) + Vector2(0, 30))
	var isimler: Array = tv.get("isimler", ["Ali"])
	var nobet_a := _kapi("Kale")
	if nobet_a == Vector2.INF:
		nobet_a = _kapi("Köşk")
	if nobet_a == Vector2.INF:
		nobet_a = meydan_merkezi() + Vector2(-90, 0)
	var adli_kapilar: Array = _bina_kapilari.filter(func(x): return str(x[0]).findn("Meyhane") < 0)
	for i in sayi:
		var zar := hrng.randi() % maxi(1, toplam)
		var rol := "koylu"
		for k in roller:
			zar -= int(roller[k])
			if zar < 0:
				rol = str(k)
				break
		var rd: Dictionary = tv.get("halk_rolleri", {}).get(rol, {})
		var id := "halk_%d_%d" % [int(veri.get("tohum", 1)), i]
		Karakter.ek_paletler[id] = _halk_paleti(rd, hrng)
		var sayfa := ""
		if rd.has("sayfa") and hrng.randf() < float(rd.get("sayfa_olasilik", 0.0)) and Karakter.sayfa(str(rd.sayfa)) != null:
			sayfa = str(rd.sayfa)
		var ev: Vector2 = konut[i % konut.size()] if not konut.is_empty() else _rastgele_yurunur(hrng, true)
		var is_yeri := Vector2.ZERO
		var nobet: Array = []
		match rol:
			"balikci":
				is_yeri = _yakin_yurunur(cikis_noktasi + Vector2(-hrng.randf_range(80, 220), hrng.randf_range(-70, 90)), 40.0, hrng)
			"muhafiz":
				is_yeri = _yakin_yurunur(nobet_a + Vector2(hrng.randf_range(-60, 60), 20), 30.0, hrng)
				nobet = [is_yeri, _yakin_yurunur(meydan_merkezi() + Vector2(hrng.randf_range(-120, 120), hrng.randf_range(-40, 40)), 40.0, hrng)]
			"satici_cirak":
				var kp: Vector2 = adli_kapilar[i % adli_kapilar.size()][1] if not adli_kapilar.is_empty() else meydan_merkezi()
				is_yeri = _yakin_yurunur(kp + Vector2(hrng.randf_range(-50, 50), 22), 30.0, hrng)
			"cocuk":
				is_yeri = _yakin_yurunur(meydan_merkezi(), 70.0, hrng)
			"gezgin":
				is_yeri = _rastgele_yurunur(hrng)
			_:
				is_yeri = _rastgele_yurunur(hrng, true)
		var replikler: Array = []
		for rp in rd.get("replikler", ["Merhaba kaptan!"]):
			replikler.append(str(rp).replace("{kasaba}", str(veri.get("ad", ""))))
		var h := {"id": id, "rol": rol, "ad": "%s %s" % [str(rd.get("ad", "Köylü")), str(isimler[hrng.randi() % isimler.size()])],
			"p": is_yeri, "ev": ev, "is_yeri": is_yeri, "nobet": nobet, "hedef": is_yeri, "yon": Vector2.DOWN, "adim": hrng.randf() * TAU,
			"yuruyor": false, "bekle": hrng.randf_range(0.0, 3.0), "evde": false, "takili": 0.0, "balon": "", "balon_sure": 0.0,
			"soguma": hrng.randf_range(2.0, 8.0), "sayfa": sayfa, "evre": "", "sira": i, "replikler": replikler, "rng": hrng.randi()}
		halk.append(h)
	# Başlangıç yerleri: o anki evreye göre (önizlemede kalabalık doğru yerde görünsün)
	halk_evre_uygula(true)


## Evre değiştiyse (ya da hemen=true) halkı yeni yerine yönlendirir; hemen=true onları doğrudan oraya koyar.
func halk_evre_uygula(hemen := false) -> void:
	var s := saat()
	var meyhane := _kapi("Meyhane")
	if meyhane == Vector2.INF:
		meyhane = meydan_merkezi() + Vector2(0, 40)
	var pazar := _kapi("Pazar")
	for h in halk:
		var ev_ := evre(s, str(h.rol), int(h.sira))
		if ev_ == h.evre and not hemen:
			continue
		h.evre = ev_
		var hr := RandomNumberGenerator.new()
		hr.seed = int(h.rng) + int(s * 10.0)
		var hedef: Vector2
		match ev_:
			"is":
				hedef = h.is_yeri
			"meydan":
				hedef = _yakin_yurunur((pazar if pazar != Vector2.INF and int(h.sira) % 3 == 0 else meydan_merkezi()) + Vector2(0, 30), 90.0, hr)
			"meyhane":
				hedef = _yakin_yurunur(meyhane + Vector2(0, 30), 70.0, hr)
			_:
				hedef = h.ev
		h.hedef = hedef
		h.yuruyor = true
		if hemen:
			h.p = hedef
			h.yuruyor = false
			h.evde = ev_ == "ev"
		elif ev_ != "ev":
			if h.evde:
				h.p = h.ev   # evden çıkar
			h.evde = false


func _halk_isle(delta: float, oy_p: Vector2) -> void:
	halk_evre_uygula()
	for h in halk:
		if h.evde:
			continue
		h.balon_sure = maxf(0.0, float(h.balon_sure) - delta)
		h.soguma = maxf(0.0, float(h.soguma) - delta)
		if (h.p as Vector2).distance_to(oy_p) < 110.0:
			h.yuruyor = false
			h.yon = (oy_p - h.p).normalized()
			if h.soguma <= 0.0:
				h.soguma = 10.0
				var l: Array = h.replikler
				h.balon = str(l[_rng.randi() % l.size()]) if not l.is_empty() else ""
				if h.balon.length() > 60:
					h.balon = h.balon.substr(0, 58) + "…"
				h.balon_sure = 3.0
			continue
		var f: Vector2 = h.hedef - h.p
		if f.length() < 5.0:
			if h.evre == "ev":
				h.evde = true   # eve girdi: görünmez
				continue
			h.yuruyor = false
			h.bekle -= delta
			if h.bekle <= 0.0:
				# yerinde küçük gezinti; muhafız iki nöbet noktası arasında, gezgin geniş dolaşır
				var hr := RandomNumberGenerator.new()
				hr.seed = int(h.rng) + int(_zaman * 7.0)
				if h.evre == "is" and h.rol == "muhafiz" and (h.nobet as Array).size() == 2:
					h.hedef = h.nobet[1] if (h.p as Vector2).distance_to(h.nobet[0]) < 60.0 else h.nobet[0]
				elif h.evre == "is":
					h.hedef = _yakin_yurunur(h.is_yeri, 220.0 if h.rol == "gezgin" else (110.0 if h.rol == "cocuk" else 55.0), hr)
				else:
					h.hedef = _yakin_yurunur(h.hedef, 45.0, hr)
				h.bekle = hr.randf_range(2.0, 6.0) if h.rol != "cocuk" else hr.randf_range(0.5, 2.0)
				h.yuruyor = true
			continue
		h.yuruyor = true
		h.yon = f.normalized()
		var hiz: float = ROL_HIZ.get(h.rol, 32.0)
		var once: Vector2 = h.p
		hareket_et(h, h.yon * minf(hiz * delta, f.length()))
		h.adim += delta * (11.0 if h.rol == "cocuk" else 9.0)
		if (h.p as Vector2).distance_to(once) < hiz * delta * 0.2:
			h.takili += delta
			if h.takili > 1.2:
				# takıldı (engelin arkasında): eve gidiyorsa kapıya kayar, değilse yakın bir ara noktaya sapar
				h.takili = 0.0
				if h.evre == "ev":
					h.p = h.hedef
				else:
					var hr2 := RandomNumberGenerator.new()
					hr2.seed = int(h.rng) + int(_zaman * 13.0)
					h.hedef = _yakin_yurunur(h.p, 80.0, hr2)
		else:
			h.takili = 0.0


## G16 + G18: halkın ve üretilmiş satıcıların konuşmalarını diyalog verisine ekler ("uretilen": true).
func diyaloglari_kaydet(dy: Node) -> void:
	_diyalog_kayitli = true
	var v: Dictionary = dy.veri
	for h in halk:
		if v.has(h.id):
			continue
		var l: Array = h.replikler
		var dug := {}
		var n: int = mini(l.size(), 3)
		for i in n:
			var sec: Array = []
			if i < n - 1:
				sec.append({"metin": ["Başka ne var?", "Ya sonra?", "Anlat bakalım"][i % 3], "git": "r%d" % (i + 1)})
			if i == 0 and h.rol in ["balikci", "gezgin", "koylu"]:
				sec.append({"metin": "Haber var mı?", "git": "haber"})
			sec.append({"metin": "Hoşça kal", "git": "son"})
			dug["selam" if i == 0 else "r%d" % i] = {"metin": str(l[i]), "secenekler": sec}
		dug["haber"] = {"metin": "Duyduğuma göre {haber} Dikkatli ol kaptan.", "secenekler": [{"metin": "Sağ ol", "etki": ["dostluk+1"], "git": "son"}]}
		v[h.id] = {"ad": h.ad, "kisa": str(h.ad).get_slice(" ", 1), "uretilen": true, "giris": [{"git": "selam"}], "ortam": l, "dugumler": dug}
	for nn in veri.get("npcler", []):
		var id := str(nn.get("id", ""))
		if v.has(id) or not nn.has("ad"):
			continue
		var tur := str(nn.get("satici", ""))
		var soz: Array = SATICI_SOZLERI.get(tur, ["Hoş geldin kaptan!", "Bugün iş az."])
		var ad := str(nn.ad)
		var sec: Array = []
		if tur != "":
			sec.append({"metin": "Mallarına bakayım", "etki": ["satici"], "git": "son"})
		sec.append({"metin": "Buralar nasıl?", "git": "sohbet"})
		sec.append({"metin": "Hoşça kal", "git": "son"})
		v[id] = {"ad": ad, "kisa": ad.get_slice(" ", ad.get_slice_count(" ") - 1), "uretilen": true, "giris": [{"git": "selam"}], "ortam": soz,
			"dugumler": {"selam": {"metin": str(soz[0]), "duygu": "cash", "secenekler": sec},
				"sohbet": {"metin": "%s sakin bir yer. %s Son duyduğum: {haber}" % [str(veri.get("ad", "")), str(soz[1])],
					"secenekler": [{"metin": "Mallarına bakayım", "etki": ["satici"], "git": "son"}, {"metin": "Hoşça kal", "git": "son"}]}}}
