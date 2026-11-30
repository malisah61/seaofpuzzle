extends RefCounted
## G15 (büyük açık dünya) + G17 (çok gemi) denemeleri ve önizlemeleri (50-53). oyun.gd'den tek satırla çağrılır.

const DenizBetik := preload("res://betikler/deniz.gd")
const DunyaSim := preload("res://betikler/dunya_sim.gd")


static func calistir(o: Node) -> void:
	if o.karada:
		o.gemiye_bin()
	o.ekranlari_kapat()
	_g15_dunya(o)
	await _g15_parca(o)
	_g15_sorgu(o)
	_g15_sis_kayit(o)
	await _g17_gemiler(o)


static func _g15_dunya(o: Node) -> void:
	var dz: Node2D = o.deniz
	var turler := {}
	for a in dz.adalar:
		turler[str(a.tur)] = int(turler.get(str(a.tur), 0)) + 1
	var bolge_say := {}
	for a in dz.adalar:
		bolge_say[str(a.bolge)] = int(bolge_say.get(str(a.bolge), 0)) + 1
	var alan_kat: float = (dz.boyut.x * dz.boyut.y) / (10000.0 * 7500.0)
	print("TEST G15 dünya: %dx%d (%.1f kat alan) ada=%d türler=%s bölgeler=%s kayalık=%d hazine=%d liman=%d parça=%dx%d" % [
		int(dz.boyut.x), int(dz.boyut.y), alan_kat, dz.adalar.size(), str(turler), str(bolge_say), dz.kayaliklar.size(), dz.hazineler.size(),
		o.limanlar.liste.size(), dz.parca_w, dz.parca_h])
	o._hata(dz.adalar.size() >= 120 and dz.adalar.size() <= 190, "G15 ada sayısı 120-190")
	o._hata(alan_kat >= 4.0 and alan_kat <= 6.5, "G15 dünya 4-6 kat")
	for t in ["issiz", "koy", "sehir", "kale", "gizli_koy"]:
		o._hata(int(turler.get(t, 0)) > 0, "G15 ada türü " + t)
	o._hata(bolge_say.size() == 5, "G15 beş bölgede ada")
	# Eski başlangıç alanı aynen korunur (kasabalar yerinde, ilk 32 ada eski alanın içinde)
	var eski_ok: bool = (dz.adalar[0].ad == "Başlangıç Limanı") and dz.adalar.slice(0, 32).all(func(a): return Rect2(Vector2.ZERO, DenizBetik.ESKI).has_point(a.merkez))
	o._hata(eski_ok, "G15 başlangıç bölgesi korundu")
	# Bölge sorgusu
	var b0: String = dz.bolge_id(Vector2(2000, 3000))
	var bk: String = dz.bolge_id(Vector2(21000, 14500))
	var bs: String = dz.bolge_id(Vector2(21000, 3000))
	var bd: String = dz.bolge_id(Vector2(4000, 14500))
	print("TEST G15 bölge: başlangıç=%s güneydoğu=%s kuzeydoğu=%s güneybatı=%s · sisli görüş=%.0f tropik görüş=%.0f" % [b0, bk, bs, bd,
		dz.kesif_yaricapi(Vector2(21000, 3000)), dz.kesif_yaricapi(Vector2(2000, 3000))])
	o._hata(b0 == "tropik" and bk == "korsan" and bs == "sisli" and bd == "donanma", "G15 bölge sorgusu")
	o._hata(dz.kesif_yaricapi(Vector2(21000, 3000)) < dz.kesif_yaricapi(Vector2(2000, 3000)), "G15 sisli bölgede görüş küçük")
	# Aynı tohum → aynı dünya, farklı tohum → farklı dünya (ayrı deniz nesneleri)
	var t0 := Time.get_ticks_msec()
	var d1 := DenizBetik.new()
	d1.tohum = dz.tohum
	d1.olustur(dz.boyut)
	var sure := Time.get_ticks_msec() - t0
	var d2 := DenizBetik.new()
	d2.tohum = dz.tohum + 1
	d2.olustur(dz.boyut)
	var i0: int = dz.imza()
	print("TEST G15 tohum: imza=%d aynı tohum=%d (eşit=%s) farklı tohum=%d (farklı=%s) üretim %d ms" % [i0, d1.imza(), str(d1.imza() == i0), d2.imza(), str(d2.imza() != i0), sure])
	o._hata(d1.imza() == i0 and d2.imza() != i0, "G15 tohum tutarlılığı")
	# Farklı tohumda da başlangıç bölgesi aynı (eski kayıt ve liman kimlikleri)
	o._hata(str(d2.adalar[5].ad) == str(dz.adalar[5].ad) and d2.adalar[5].merkez == dz.adalar[5].merkez, "G15 başlangıç bölgesi tohumdan bağımsız")
	d1.free()
	d2.free()


static func _g15_parca(o: Node) -> void:
	var dz: Node2D = o.deniz
	var ekran: Vector2 = o.get_viewport_rect().size
	o.gemi.position = dz.baslangic_noktasi()
	dz.parca_guncelle(o.gemi.position, ekran, 0.0, true)
	var once: Array = dz.yuklu.keys()
	var y0: int = dz.istatistik.yuklenen
	var b0: int = dz.istatistik.bosaltilan
	# Uzağa ışınlan: eski parçalar boşalır, yenileri yüklenir
	var uzak := Vector2(19000, 13000)
	o.gemi.position = uzak
	dz.parca_guncelle(uzak, ekran, 0.0, true)
	await o._bekle(0.1)
	var eski_kalan := once.filter(func(a): return dz.yuklu.has(a)).size()
	var merkez_yuklu: bool = dz.yuklu.has(dz.parca_no(uzak))
	print("TEST G15 parça: başta aktif=%d → ışınlanınca aktif=%d (yüklenen +%d, boşaltılan +%d, eskiden kalan %d) merkez yüklü=%s en çok aktif=%d toplam parça=%d" % [
		once.size(), dz.yuklu.size(), dz.istatistik.yuklenen - y0, dz.istatistik.bosaltilan - b0, eski_kalan, str(merkez_yuklu), dz.istatistik.en_cok_aktif, dz.parca_w * dz.parca_h])
	o._hata(eski_kalan == 0 and merkez_yuklu and dz.yuklu.size() <= 30 and dz.istatistik.en_cok_aktif <= 30, "G15 parça yükle/boşalt")
	# Hareket yönünde önden yükleme: sağa giden gemi için sağdaki parça önceden yüklü
	var p := Vector2(12100, 9100)
	dz.parca_guncelle(p, ekran, 0.0, true)
	for i in 10:
		p += Vector2(60, 0)
		dz.parca_guncelle(p, ekran, 0.1, true)
	var on: Vector2i = dz.parca_no(p + Vector2(4200, 0))
	print("TEST G15 önden yükleme: gidiş yönündeki parça %s yüklü=%s aktif=%d" % [str(on), str(dz.yuklu.has(on)), dz.yuklu.size()])
	o._hata(dz.yuklu.has(on), "G15 önden yükleme")
	o.gemi.position = dz.baslangic_noktasi()
	dz.parca_guncelle(o.gemi.position, ekran, 0.0, true)


static func _g15_sorgu(o: Node) -> void:
	# Uzamsal dizinli çarpışma/liman sorgusu, bütün adaları tarayan sorguyla aynı sonucu vermeli
	var dz: Node2D = o.deniz
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var fark := 0
	var t_dizin := 0
	var t_kaba := 0
	for i in 1500:
		var p := Vector2(rng.randf_range(0, dz.boyut.x), rng.randf_range(0, dz.boyut.y))
		if i % 3 == 0 and not dz.adalar.is_empty():
			var a: Dictionary = dz.adalar[rng.randi() % dz.adalar.size()]
			p = (a.rect as Rect2).grow(150).position + Vector2(rng.randf(), rng.randf()) * (a.rect as Rect2).grow(150).size
		var t0 := Time.get_ticks_usec()
		var c: Dictionary = dz.carpisma(p)
		var l: bool = dz.limanda_mi(p)
		t_dizin += Time.get_ticks_usec() - t0
		t0 = Time.get_ticks_usec()
		var kaba_icinde := false
		var kaba_liman := false
		for a in dz.adalar:
			if (a.rect as Rect2).grow(18.0).has_point(p):
				kaba_icinde = true
			if a.liman and (a.rect as Rect2).grow(240.0).has_point(p):
				kaba_liman = true
		t_kaba += Time.get_ticks_usec() - t0
		if kaba_liman != l or (kaba_icinde and c.itme == Vector2.ZERO):
			fark += 1
	print("TEST G15 dizinli sorgu: 1500 noktada fark=%d · dizinli %.1f µs/sorgu, kaba tarama %.1f µs/sorgu" % [fark, t_dizin / 1500.0, t_kaba / 1500.0])
	o._hata(fark == 0, "G15 dizinli sorgu doğru")


static func _g15_sis_kayit(o: Node) -> void:
	var dz: Node2D = o.deniz
	dz.kesfet(Vector2(15000, 9000))
	var degisen: int = dz.degisen.size()
	o.sis.yenile()
	o.sis._process(0.0)
	var guncel: bool = o.sis.ortu(Vector2(15000, 9000)).a < 0.01 and dz.degisen.is_empty()
	var kj := JSON.stringify(dz.kaydet())
	var oran0: float = dz.kesif_orani()
	var yedek: PackedByteArray = dz.acik.duplicate()
	dz.acik.fill(0)
	var yuklendi: bool = dz.yukle(JSON.parse_string(kj))
	var ayni: bool = yuklendi and dz.acik == yedek
	o.sis.yeniden_kur()
	print("TEST G15 sis: açılan hücre=%d yalnız değişenler güncellendi=%s · kayıt %d bayt (tohum %d) yüklendi=%s aynı=%s keşif=%%%.1f" % [degisen, str(guncel), kj.length(), dz.tohum, str(yuklendi), str(ayni), oran0 * 100.0])
	o._hata(degisen > 0 and guncel and ayni, "G15 sis ve kayıt")
	var tam: Dictionary = o.kayit_sozlugu()
	o._hata(tam.has("harita") and int(tam.harita.tohum) == dz.tohum, "G15 tohum kayıtta")


static func _g17_gemiler(o: Node) -> void:
	var sim: Node = o.sim
	var ks: Node2D = o.korsanlar
	var sayilar: Dictionary = sim.tur_sayilari()
	var toplam := 0
	for t in sayilar:
		toplam += int(sayilar[t])
	# Bölgesel dağılım: taze bir dünyada (önceki denemeler korsanları oyuncunun yanına taşıdı)
	var taze := DunyaSim.new()
	taze.kur(o.deniz, 404)
	var bolgede := {}
	for k in taze.liste:
		var b: String = o.deniz.bolge_id(k.p)
		var anahtar := "%s@%s" % [str(k.get("tur", "korsan")), b]
		bolgede[anahtar] = int(bolgede.get(anahtar, 0)) + 1
	print("TEST G17 gemiler: toplam=%d türler=%s korsan bölgeleri: korsan denizi=%d tropik=%d" % [toplam, str(sayilar), int(bolgede.get("korsan@korsan", 0)), int(bolgede.get("korsan@tropik", 0))])
	o._hata(toplam >= 30 and toplam <= 60, "G17 gemi sayısı 30-60")
	o._hata(sayilar.size() == 5, "G17 beş gemi türü")
	o._hata(int(bolgede.get("korsan@korsan", 0)) > int(bolgede.get("korsan@tropik", 0)), "G17 korsanlar Korsan Denizi'nde yoğun")
	o._hata(int(bolgede.get("donanma@donanma", 0)) >= 2, "G17 donanma kendi sularında")
	taze.free()
	# Yakın/uzak: oyuncunun yanına bir tüccar getir → tam simülasyon; uzağa gönder → soyut
	o.gemi.position = o.deniz.baslangic_noktasi()
	ks.etkin = true
	var tc: Dictionary = {}
	for k in sim.liste:
		if str(k.get("tur", "")) == "tuccar" and sim.aktif(k):
			tc = k
			break
	tc.p = o.gemi.position + Vector2(600, 300)
	tc.hedef = tc.p + Vector2(300, 0)
	tc.bekleme = 50.0
	await o._bekle(0.3)
	var tam_mi: bool = bool(tc.get("tam", false))
	var tam_s: int = ks.tam_say
	var soyut_s: int = ks.soyut_say
	tc.p = Vector2(20000, 15000)
	await o._bekle(0.7)
	var soyuta: bool = not bool(tc.get("tam", true))
	print("TEST G17 yakın/uzak: tam=%d soyut=%d (düğümsüz) · yakına gelen tüccar tam=%s, uzaklaşınca soyut=%s · geçiş %s · çizilen=%d" % [tam_s, soyut_s, str(tam_mi), str(soyuta), str(ks.gecis), ks.cizilen])
	o._hata(tam_mi and soyuta and soyut_s > tam_s and ks.get_child_count() == 0, "G17 yakın tam / uzak soyut")
	# Barışçıl gemi kovalamaz; donanma yalnız kötü ünde kovalar
	var dn: Dictionary = {}
	for k in sim.liste:
		if str(k.get("tur", "")) == "donanma":
			dn = k
			break
	var once: bool = sim.dusman_oyuncu(dn)
	sim.kotu_un = 40.0
	var sonra: bool = sim.dusman_oyuncu(dn)
	var dy: String = sim.diyalog_id(dn)
	sim.kotu_un = 0.0
	print("TEST G17 tutum: tüccar düşman=%s balıkçı düşman=%s korsan düşman=%s · donanma kötü ün 0 → %s, 40 → %s (%s) · tüccar konuşması=%s" % [
		str(sim.dusman_oyuncu(tc)), str(sim.dusman_oyuncu({"tur": "balikci"})), str(sim.dusman_oyuncu(sim.liste[0])), str(once), str(sonra), dy, sim.diyalog_id(tc)])
	o._hata(not sim.dusman_oyuncu(tc) and not once and sonra and dy == "donanma_takip" and sim.diyalog_id(tc) == "tuccar_gemi", "G17 tür tutumları")
	o._hata(o.diyalog.veri.has("tuccar_gemi") and o.diyalog.veri.has("donanma_takip") and o.diyalog.veri.has("balikci") and o.diyalog.veri.has("kacakci"), "G17 karşılaşma konuşmaları")
	# Oyuncu tüccarı yenerse kötü ün artar; AI-AI: donanma korsana, korsan tüccara saldırır, tüccar donanmaya saldırmaz
	var tc2: Dictionary = {}
	for k in sim.liste:
		if str(k.get("tur", "")) == "tuccar" and sim.aktif(k) and k != tc:
			tc2 = k
			break
	sim.oyuncu_yendi(tc2, [], tc2.kadro, 50)
	var ku: float = sim.kotu_un
	sim.kotu_un = 0.0
	var iliski: bool = sim.saldirir_mi(dn, sim.liste[0]) and sim.saldirir_mi(sim.liste[0], tc) and not sim.saldirir_mi(tc, dn) and not sim.saldirir_mi(dn, tc)
	print("TEST G17 tüccar yağması: kötü ün +%.0f haber='%s' · saldırı ilişkileri doğru=%s" % [ku, str(sim.haberler[0].metin), str(iliski)])
	o._hata(ku >= 15.0 and iliski, "G17 kötü ün ve saldırı ilişkileri")
	# Kısa AI-AI: donanmayı bir korsanın yanına koy, gün işle → savaş (ya da kaçış)
	var kr: Dictionary = sim.liste[2]
	var ai0: int = int(sim.istatistik.ai_savas)
	var dene := 0
	while int(sim.istatistik.ai_savas) == ai0 and dene < 12:
		dene += 1
		for x in [dn, kr]:
			x.bekleme = 0.0
			x.batik = 0.0
			x.erase("demir")
		dn.p = Vector2(16000, 9000)
		kr.p = Vector2(16100, 9000)
		sim.gun_isle()
	print("TEST G17 AI-AI donanma↔korsan: %d günde savaş=%s" % [dene, str(int(sim.istatistik.ai_savas) > ai0)])
	o._hata(int(sim.istatistik.ai_savas) > ai0, "G17 donanma korsana saldırır")
	ks.etkin = true


# --- Önizleme ----------------------------------------------------------------------------------

static func onizleme(o: Node, klasor: String) -> void:
	if o.karada:
		o.gemiye_bin()
	o.ekranlari_kapat()
	o.korsanlar.etkin = false
	o.canavarlar.etkin = false
	var dz: Node2D = o.deniz
	# 50: başlangıç — büyük mini harita (bölge renkleri + sis), pusula okları (bilinen yerleşimler)
	o.gemi.position = dz.baslangic_noktasi() + Vector2(300, 400)
	o.gemi.hareketli = false
	for a in dz.adalar:
		if bool(a.get("yerlesim", false)) and (a.merkez as Vector2).distance_to(o.gemi.position) < 6500.0:
			dz.alan_ac((a.rect as Rect2).grow(400.0))
	dz.alan_ac(Rect2(Vector2(8000, 6000), Vector2(4000, 3000)))
	dz.kesfet(o.gemi.position)
	o.sis.yenile()
	await o._bekle(0.8)
	await o._goruntu(klasor, "50_buyuk_harita_pusula")
	print("ONIZLEME G15 pusula hedefleri: %s" % str(o.arayuz.pusula.hedefler.map(func(h): return "%s %.1f km" % [h.ad, float(h.d) / 1000.0])))
	# 51: sisli fırtına bölgesi (yağmur, koyu ton, küçük keşif)
	var sp := _bolgede_ada(dz, "sisli", "")
	o.gemi.position = sp
	dz.kesfet(sp)
	o.sis.yenile()
	await _yuru(o, Vector2(1, 0.3), 1.6)
	await o._goruntu(klasor, "51_sisli_firtina")
	var s51: float = o._siyah_orani()
	# 52: Korsan Denizi — çok gemi (8 gemi yakına toplanır)
	var kp := _bolgede_ada(dz, "korsan", "")
	o.gemi.position = kp
	dz.alan_ac(Rect2(kp - Vector2(1400, 900), Vector2(2800, 1800)))
	o.sis.yenile()
	var n := 0
	for k in o.sim.liste:
		if n >= 9 or not o.sim.aktif(k):
			continue
		var t := str(k.get("tur", "korsan"))
		if (t == "korsan" and n < 6) or (t == "kacakci" and n >= 6) or (t == "tuccar" and n == 8):
			var ac := TAU * n / 9.0
			var p: Vector2 = kp + Vector2(cos(ac) * 480.0, sin(ac) * 270.0)
			if dz.carpisma(p).itme != Vector2.ZERO:
				p = kp + Vector2(cos(ac) * 300.0, sin(ac) * 200.0)
			k.p = p
			k.aci = ac + PI / 2.0
			n += 1
	await _yuru(o, Vector2(0.4, -1), 1.2)
	await o._goruntu(klasor, "52_korsan_denizi_gemiler")
	var s52: float = o._siyah_orani()
	# 53: kale adası + donanma devriyeleri
	var kale: Dictionary = {}
	for a in dz.adalar:
		if str(a.tur) == "kale" and str(a.bolge) == "donanma":
			kale = a
			break
	if kale.is_empty():
		kale = dz.turden("kale")[0]
	var kr: Rect2 = kale.rect
	var dp := Vector2(kr.end.x + 330.0, kr.get_center().y + 60.0)
	o.gemi.position = dp
	dz.alan_ac(kr.grow(1200.0))
	o.sis.yenile()
	n = 0
	for k in o.sim.liste:
		if str(k.get("tur", "")) == "donanma" and n < 3:
			k.p = dp + Vector2(-80 + n * 200, -260 + (n % 2) * 520)
			k.aci = PI * 0.5
			n += 1
		elif str(k.get("tur", "")) == "balikci" and n < 4:
			k.p = dp + Vector2(260, 180)
			n += 1
	await _yuru(o, Vector2(0, 1), 1.0)
	await o._goruntu(klasor, "53_kale_donanma")
	var s53: float = o._siyah_orani()
	print("ONIZLEME G15 siyah oranı uzak bölgelerde: sisli=%.3f korsan=%.3f kale=%.3f · aktif parça=%d" % [s51, s52, s53, dz.yuklu.size()])
	o.gemi.position = dz.baslangic_noktasi()
	o.gemi.hareketli = false
	o.korsanlar.etkin = true
	o.canavarlar.etkin = true
	await o._bekle(0.3)


static func _bolgede_ada(dz: Node2D, bolge: String, tur: String) -> Vector2:
	for a in dz.adalar:
		if str(a.bolge) == bolge and (tur == "" or str(a.tur) == tur) and str(a.tur) != "issiz":
			var r: Rect2 = a.rect
			var p := Vector2(r.end.x + 380.0, r.get_center().y)
			# Bölgenin içinde (sınırdan uzak) olsun
			var ic := true
			for d in [Vector2(1500, 0), Vector2(-1500, 0), Vector2(0, 1200), Vector2(0, -1200)]:
				if dz.bolge_id(p + d) != bolge:
					ic = false
			if ic and dz.carpisma(p).itme == Vector2.ZERO:
				return p
	return Vector2(dz.boyut.x * 0.85, dz.boyut.y * 0.8)


## Önizlemede gemiyi bir yöne yürüt (parçalar önden yüklensin, hareket halinde görüntü).
static func _yuru(o: Node, yon: Vector2, sn: float) -> void:
	o.gemi.hedef_ver(o.gemi.position + yon.normalized() * 400.0)
	await o._bekle(sn)
	o.gemi.hareketli = false
