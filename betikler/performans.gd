extends RefCounted
## G22: performans ölçümü (`-- --performans`). Deniz seyri, tembel kasabaya yaklaşma, karada yürüyüş, gemi içi,
## Match-3 savaşı ve sahne geçişlerinde her karenin duvar saati süresini ölçer: ortalama, %1 düşük (en kötü %1
## karelerin ortalaması), en kötü kare ve 16,6 / 33 ms'yi aşan "spike" sayısı. Performance monitörlerinden çizim
## çağrısı, düğüm sayısı ve statik bellek de yazılır. Headless'ta çizim olmadığından süre = CPU işi (kod + _draw
## kayıtları); xvfb + opengl3'te yazılım GL'nin çizim süresi de eklenir (göreli karşılaştırma için).

const BUTCE_MS := 16.6


class Olcer extends Node:
	var kareler: PackedFloat32Array = PackedFloat32Array()
	var cizim := 0.0
	var nesne := 0.0
	var _son := 0
	var acik := false
	var etiket := ""
	var sahip: GDScript

	func _ready() -> void:
		process_priority = 100000   # karenin en sonunda

	func basla() -> void:
		kareler = PackedFloat32Array()
		cizim = 0.0
		nesne = 0.0
		_son = Time.get_ticks_usec()
		acik = true

	func _process(_delta: float) -> void:
		var simdi := Time.get_ticks_usec()
		if acik:
			kareler.append(float(simdi - _son) / 1000.0)
			if sahip != null:
				sahip.kare_bitti(float(simdi - _son) / 1000.0, etiket)
			cizim += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			nesne += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		_son = simdi


static func ozet(ad: String, o: Olcer, ilk_at := true) -> Dictionary:
	for sp in spike_kaydi.slice(0, 5):
		print("  SPIKE [", ad, "] ", sp)
	if spike_kaydi.size() > 5:
		print("  SPIKE [", ad, "] ... toplam ", spike_kaydi.size())
	spike_kaydi.clear()
	o.acik = false
	var k: Array = Array(o.kareler)
	# İlk kare ölçüm öncesi bekleyişi içerebilir: atla
	if ilk_at and k.size() > 1:
		k.remove_at(0)
	var n := maxi(1, k.size())
	var top := 0.0
	var en := 0.0
	var s16 := 0
	var s33 := 0
	for v in k:
		top += v
		en = maxf(en, v)
		if v > BUTCE_MS:
			s16 += 1
		if v > 33.3:
			s33 += 1
	var sirali := k.duplicate()
	sirali.sort()
	sirali.reverse()
	var yuzde1 := maxi(1, int(ceil(n * 0.01)))
	var kotu := 0.0
	for i in mini(yuzde1, sirali.size()):
		kotu += sirali[i]
	return {"ad": ad, "kare": k.size(), "ort": top / n, "dusuk1": kotu / yuzde1, "en_kotu": en, "s16": s16, "s33": s33,
		"cizim": o.cizim / n, "nesne": o.nesne / n,
		"dugum": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"bellek": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0}


static func satir(r: Dictionary) -> String:
	return "| %-22s | %5d | %6.2f | %6.2f | %7.2f | %3d | %3d | %5.0f | %5d | %6.1f |" % [r.ad, r.kare, r.ort, r.dusuk1, r.en_kotu, r.s16, r.s33, r.cizim, r.dugum, r.bellek]


static func _sure(o, sn: float) -> void:
	var bitis := Time.get_ticks_msec() + int(sn * 1000.0)
	while Time.get_ticks_msec() < bitis:
		await o.get_tree().process_frame


## Tek bir eylemin (sahne geçişi) kendi süresi + ardından gelen 10 karenin en kötüsü.
static func gecis(o, olcer: Olcer, ad: String, eylem: Callable) -> Dictionary:
	await o.get_tree().process_frame
	olcer.basla()
	var t0 := Time.get_ticks_usec()
	eylem.call()
	var cagri := float(Time.get_ticks_usec() - t0) / 1000.0
	for i in 10:
		await o.get_tree().process_frame
	var r := ozet(ad, olcer, false)   # geçişte ilk kare (çağrı + ilk çizim) asıl ölçülen şey
	r["cagri"] = cagri
	r["en_kotu"] = maxf(r.en_kotu, cagri)
	return r


static func calistir(o) -> Array:
	acik = true
	var olcer := Olcer.new()
	olcer.sahip = load("res://betikler/performans.gd")
	o.add_child(olcer)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	OS.low_processor_usage_mode_sleep_usec = 0   # headless her karede 6,9 ms uyur: ölçümde kapat (kare = gerçek iş)
	o.sim.etkin = true   # dünya simülasyonu da gerçek oyundaki gibi çalışsın
	var sonuc: Array = []
	await o.get_tree().process_frame
	await _sure(o, 1.0)

	var sadece := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sahne="):
			sadece = a.trim_prefix("--sahne=")   # ör. --sahne=savas: yalnız Match-3 ölçümü
	var g: Node2D = o.gemi
	if (sadece == "" or sadece == "karo") and DisplayServer.get_name() != "headless":
		await karo_karsilastir(o)
	if sadece == "karo":
		return sonuc
	if sadece == "":
		await _sahneler_1_6(o, olcer, sonuc)

	# 7) Match-3 bordalama savaşı (iki tahta + AI + efektler)
	var k: Dictionary = o.korsanlar.liste[0]
	k.p = g.position + Vector2(300, 0)
	sonuc.append(await gecis(o, olcer, "Geçiş: savaş başlat", func(): o.savas_baslat(k, 7, "bordalama")))
	olcer.basla()
	var t7 := 0.0
	var son_bot := 0.0
	while t7 < 14.0 and o.savasta:
		t7 += o.get_process_delta_time()
		if t7 - son_bot > 0.35 and o.savas != null:
			son_bot = t7
			o.savas.bot_hamle()
		await o.get_tree().process_frame
	sonuc.append(ozet("Match-3 savaşı", olcer))
	if o.savasta and o.savas != null and DisplayServer.get_name() != "headless":
		await atlas_karsilastir(o)
	if o.savasta and o.savas != null:
		o.savas.dusman.kaptan.can = 0.0
		await _sure(o, 0.4)
		sonuc.append(await gecis(o, olcer, "Geçiş: savaş bitir", func(): o.savas.devam()))
	for f in [ThemeDB.fallback_font, preload("res://betikler/varlik.gd").font()]:
		if f is FontFile:
			print("FONT BOYLARI ", f.resource_path, " ", f.get_size_cache_list(0))
	return sonuc


static func _sahneler_1_6(o, olcer: Olcer, sonuc: Array) -> void:
	var g: Node2D = o.gemi
	# 1) Deniz seyri: 18 sn boyunca hızlı gemiyle bölgeler arası (parça yükleme + tembel kasaba + sis)
	var yol: Array = [Vector2(3000, 3600), Vector2(9000, 5200), Vector2(15000, 9000), Vector2(20000, 14000)]
	g.position = yol[0]
	o.kamera.reset_smoothing()
	await _sure(o, 0.5)
	olcer.basla()
	var hiz := 900.0
	for i in range(1, yol.size()):
		var hedef: Vector2 = yol[i]
		var son_an := Time.get_ticks_msec() + 9000   # adaya takılırsa (çarpışma iter) bacak süreyle biter
		while g.position.distance_to(hedef) > 40.0 and Time.get_ticks_msec() < son_an:
			var dt: float = o.get_process_delta_time()
			var yon: Vector2 = (hedef - g.position).normalized()
			g.rotation = yon.angle()
			g.position += yon * hiz * minf(dt, 0.05)
			await o.get_tree().process_frame
	sonuc.append(ozet("Deniz seyri", olcer))
	print("perf: seyir bitti, kare ", olcer.kareler.size())

	# 2) Yakın deniz: AI gemileri ve korsanların arasında yavaş seyir (tam simüle edilenler)
	olcer.basla()
	var bas: Vector2 = g.position
	var t := 0.0
	while t < 8.0:
		var dt2: float = o.get_process_delta_time()
		t += dt2
		g.position = bas + Vector2(cos(t * 0.4), sin(t * 0.4)) * 600.0
		await o.get_tree().process_frame
	sonuc.append(ozet("Kalabalık deniz", olcer))

	# 2b) Dünya simülasyonu gün sonu (55 gemi ekonomi + AI-AI karşılaşmaları + kuşatmalar + maaş)
	olcer.basla()
	o.sim._sayac = 1.0e9
	await _sure(o, 1.0)
	sonuc.append(ozet("Dünya günü bitişi", olcer))

	# 3) Tembel kasabaya yaklaşma (kasaba düğümü kurulurken)
	var hedef_ada: Dictionary = {}
	for a in o.kasaba_adalari:
		if a.get("tembel", false) and not o._tembel_kasaba.has(o.kasaba_adalari.find(a)):
			hedef_ada = a
			break
	if not hedef_ada.is_empty():
		var m: Vector2 = hedef_ada.merkez
		g.position = m + Vector2(5200, 0)
		o.kamera.reset_smoothing()
		await _sure(o, 1.2)
		olcer.basla()
		var son_an2 := Time.get_ticks_msec() + 8000
		while g.position.distance_to(m) > 3000.0 and Time.get_ticks_msec() < son_an2:
			var dt3: float = o.get_process_delta_time()
			g.position += (m - g.position).normalized() * 700.0 * minf(dt3, 0.05)
			await o.get_tree().process_frame
		await _sure(o, 1.5)
		sonuc.append(ozet("Limana yaklaşma", olcer))

	# 4) Kara: kasabaya çık + joystick ile yürüyüş
	var kb: Node2D = o.kasabalar[0]
	g.position = o.yanasma_noktasi(kb) + Vector2(60, 10)
	o.kamera.reset_smoothing()
	await _sure(o, 0.6)
	sonuc.append(await gecis(o, olcer, "Geçiş: karaya çık", func(): o.karaya_cik(kb)))
	olcer.basla()
	var j: Control = o.arayuz.joystick
	var t4 := 0.0
	while t4 < 8.0:
		t4 += o.get_process_delta_time()
		j.yon = Vector2(cos(t4 * 0.8), sin(t4 * 0.6) * 0.6).normalized() * 0.9
		j._parmak = 99
		await o.get_tree().process_frame
	j.yon = Vector2.ZERO
	j._parmak = -1
	sonuc.append(ozet("Kasaba (ada)", olcer))
	sonuc.append(await gecis(o, olcer, "Geçiş: gemiye bin", func(): o.gemiye_bin()))

	# 5) Gemi içi (izometrik güverte, rutin, yol bulma)
	sonuc.append(await gecis(o, olcer, "Geçiş: gemi içi aç", func(): o.gemi_ici_ac()))
	olcer.basla()
	await _sure(o, 6.0)
	sonuc.append(ozet("Gemi içi", olcer))
	o.ekranlari_kapat()

	# 6) Liman ekranı ve dükkân geçişleri
	sonuc.append(await gecis(o, olcer, "Geçiş: liman ekranı", func(): o.liman_ac(o.limanlar.liste[0])))
	o.ekranlari_kapat()



static func yazdir(baslik: String, liste: Array) -> String:
	var s := "### %s\n| Sahne | Kare | Ort ms | %%1 düşük | En kötü | >16,6 | >33 | Çizim | Düğüm | Bellek MB |\n|---|---|---|---|---|---|---|---|---|---|\n" % baslik
	for r in liste:
		s += satir(r) + "\n"
	return s


# --- Kare içi bölüm ölçümü (teşhis): yalnız `acik` iken kayıt tutar -----------------------------------
static var acik := false
static var _kare := {}
static var spike_kaydi: Array = []


static func bas() -> int:
	return Time.get_ticks_usec() if acik else 0


static func bit(ad: String, t0: int) -> void:
	if acik:
		_kare[ad] = int(_kare.get(ad, 0)) + (Time.get_ticks_usec() - t0)


## Kare sonunda: kare bütçeyi aştıysa en pahalı 4 bölümü kaydeder.
static func kare_bitti(ms: float, etiket: String) -> void:
	if acik and ms > BUTCE_MS:
		var l: Array = []
		for k in _kare:
			l.append([_kare[k], k])
		l.sort_custom(func(a, b): return a[0] > b[0])
		var s := "%s %.1f ms:" % [etiket, ms]
		for i in mini(4, l.size()):
			s += " %s=%.1f" % [l[i][1], l[i][0] / 1000.0]
		spike_kaydi.append(s)
	_kare.clear()


## G22 kalite denetimi: taş atlası açık/kapalı aynı karenin tahta bölgesini piksel piksel karşılaştırır.
static func atlas_karsilastir(o) -> void:
	var C := preload("res://betikler/harita/cizim.gd")
	if C._atlas == null:
		print("ATLAS yok (kurulmadı)")
		return
	var sv = o.savas
	sv.set_process(false)
	sv.oyuncu.sarsinti = 0.0
	sv.dusman.sarsinti = 0.0
	var resimler: Array = []
	var atlas: Texture2D = C._atlas
	for acik in [true, false]:
		C._atlas = atlas if acik else null
		sv.queue_redraw()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		resimler.append(o.get_viewport().get_texture().get_image())
	C._atlas = atlas
	sv.set_process(true)
	var a: Image = resimler[0]
	var b: Image = resimler[1]
	var fark := 0.0
	var en := 0.0
	var n := 0
	var sayi_farkli := 0
	for t in [sv.oyuncu, sv.dusman]:
		var r := Rect2(sv._tahta(t), Vector2(8, 8) * sv.HC)
		for y in range(int(r.position.y), int(r.end.y)):
			for x in range(int(r.position.x), int(r.end.x)):
				var ca := a.get_pixel(x, y)
				var cb := b.get_pixel(x, y)
				var d: float = maxf(maxf(absf(ca.r - cb.r), absf(ca.g - cb.g)), absf(ca.b - cb.b))
				fark += d
				en = maxf(en, d)
				n += 1
				if d > 0.05:
					sayi_farkli += 1
	print("ATLAS KARŞILAŞTIRMA: ort fark %.4f, en çok %.3f, belirgin farklı piksel %%%.2f" % [fark / maxf(1, n), en, 100.0 * sayi_farkli / maxf(1, n)])


## G22 kalite denetimi: karo atlası açık/kapalı aynı deniz/ada görüntüsü (su gizli, oyun duraklatılmış).
static func karo_karsilastir(o) -> void:
	var V := preload("res://betikler/varlik.gd")
	var bas := Time.get_ticks_msec()
	while V.karo_atlas_doku == null and Time.get_ticks_msec() - bas < 3000:
		await o.get_tree().process_frame
	if V.karo_atlas_doku == null:
		print("KARO ATLASI yok (kurulmadı)")
		return
	var g: Node2D = o.gemi
	g.position = o.kasaba_adalari[0].merkez + Vector2(500, 300)
	o.kamera.reset_smoothing()
	await _sure(o, 0.5)
	o.get_tree().paused = true
	var su: CanvasItem = null
	for c in o.get_children():
		if c is ColorRect:
			su = c
			break
	if su != null:
		su.visible = false
	var kayit: Array = V._karo_atlas.duplicate()
	var resimler: Array = []
	for acik in [true, false]:
		V._karo_atlas = kayit.duplicate() if acik else []
		for n in o.deniz.yuklu.values():
			n.queue_redraw()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		resimler.append(o.get_viewport().get_texture().get_image())
	V._karo_atlas = kayit
	for n in o.deniz.yuklu.values():
		n.queue_redraw()
	if su != null:
		su.visible = true
	o.get_tree().paused = false
	var a: Image = resimler[0]
	var b: Image = resimler[1]
	var en := 0.0
	var farkli := 0
	var n := 0
	for y in range(0, a.get_height(), 2):
		for x in range(0, a.get_width(), 2):
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			var d: float = maxf(maxf(absf(ca.r - cb.r), absf(ca.g - cb.g)), absf(ca.b - cb.b))
			en = maxf(en, d)
			n += 1
			if d > 0.05:
				farkli += 1
	print("KARO ATLASI KARŞILAŞTIRMA: en çok fark %.3f, belirgin farklı piksel %%%.3f" % [en, 100.0 * farkli / maxf(1, n)])
