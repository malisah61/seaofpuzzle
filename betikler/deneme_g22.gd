extends RefCounted
## G22 denemeleri (--deneme içinde): performans düzeltmeleri oyunu DEĞİŞTİRMEMELİ.
## 1) Karelere bölünmüş dünya günü (dunya_sim._gun_parcali_isle) tek seferlik gun_isle ile birebir aynı sonucu verir.
## 2) Uzak (soyut) gemiler sırayla güncellense de ilerlemeye devam eder; bir karede en çok UZAK_KARE gemi işlenir.
## 3) Sprite sayfaları arka planda yüklenir ve sayfa() aynı dokuyu verir; prosedürel sesler önbellektedir.
## 4) Opak tam ekran açılınca dünya gizlenir, kapanınca aynen geri gelir.

const DunyaSim := preload("res://betikler/dunya_sim.gd")
const Karakter := preload("res://betikler/karakter.gd")


static func calistir(o: Node) -> void:
	_gun_esitligi(o)
	await _uzak_gemiler(o)
	_onbellekler(o)
	await _ortu(o)


static func _sim_kur(o: Node) -> Node:
	var ds := DunyaSim.new()
	o.add_child(ds)
	ds.etkin = false
	ds.kur(o.deniz, 4242)
	return ds


static func _gun_esitligi(o: Node) -> void:
	var a := _sim_kur(o)
	var b := _sim_kur(o)
	for g in 6:
		a.konum_isle(DunyaSim.GUN_SN)
		b.konum_isle(DunyaSim.GUN_SN)
		a.gun_isle()
		b._gun_hiz = b._gun_basla()
		b._gun_asama = "gemi"
		b._gun_i = 0
		var kare := 0
		while b._gun_asama != "":
			b._gun_parcali_isle()
			kare += 1
		if g == 0:
			print("TEST G22 parçalı gün: %d kareye bölündü" % kare)
	# Rehine kimlikleri saat damgası taşır (r_<ad>_<ms>): karşılaştırmada damga atılır
	var re := RegEx.create_from_string("(\"r_[^\"]*_)\\d+")
	var ja := re.sub(JSON.stringify(a.kaydet()), "$1", true)
	var jb := re.sub(JSON.stringify(b.kaydet()), "$1", true)
	print("TEST G22 parçalı gün = tek seferlik gün (6 gün): %s" % str(ja == jb))
	o._hata(ja == jb, "G22 parçalı gün sonucu aynı")
	a.queue_free()
	b.queue_free()


static func _uzak_gemiler(o: Node) -> void:
	var kr: Node = o.korsanlar
	var once := {}
	for i in kr.liste.size():
		once[i] = kr.liste[i].p
	var eski_etkin: bool = kr.etkin
	kr.etkin = true
	var bitis := Time.get_ticks_msec() + 1500
	while Time.get_ticks_msec() < bitis:
		await o.get_tree().process_frame
	var hareket := 0
	var uzak := 0
	for i in kr.liste.size():
		var k: Dictionary = kr.liste[i]
		if float(k.batik) > 0.0 or bool(k.get("tam", false)) or o.sim.demirde(k):
			continue
		uzak += 1
		if (k.p as Vector2).distance_to(once[i]) > 1.0:
			hareket += 1
	kr.etkin = eski_etkin
	print("TEST G22 uzak gemiler sırayla: %d/%d uzak gemi 1,5 sn'de ilerledi (kare başına en çok %d)" % [hareket, uzak, kr.UZAK_KARE])
	o._hata(uzak == 0 or hareket >= int(uzak * 0.8), "G22 uzak gemiler ilerliyor")


static func _onbellekler(o: Node) -> void:
	Karakter.sayfalari_on_yukle()
	Karakter.sayfa_yuklemelerini_topla()
	var s = Karakter.sayfa("kaptan")
	o._hata(s != null and s.doku != null, "G22 kaptan sayfası yüklendi")
	var bekleyen := Karakter._sayfa_bekleyen.size()
	print("TEST G22 sprite sayfaları önbellekte: %d, bekleyen %d" % [Karakter._sayfalar.size(), bekleyen])
	o.ses._on_uretim_bekle()
	var hepsi := true
	for ad in o.ses.TARIFLER:
		if not o.ses._akislar.has(ad) and not o.ses._sentez.has(ad):
			hepsi = false
	o._hata(hepsi and o.ses._muzik_akis.has("savas") and o.ses._muzik_akis.has("deniz"), "G22 sesler arka planda üretildi")
	print("TEST G22 prosedürel ses önbelleği: %d efekt + %d müzik" % [o.ses._sentez.size(), o.ses._muzik_akis.size()])


static func _ortu(o: Node) -> void:
	if o.karada:
		o.gemiye_bin()
	o.ekranlari_kapat()
	await o.get_tree().process_frame
	await o.get_tree().process_frame
	var gorunen_once: bool = o.deniz.visible and o.gemi.visible
	o.korsanlar_ac()
	await o.get_tree().process_frame
	await o.get_tree().process_frame
	var gizli: bool = not o.deniz.visible and not o.gemi.visible
	o.ekranlari_kapat()
	await o.get_tree().process_frame
	await o.get_tree().process_frame
	var geri: bool = o.deniz.visible and o.gemi.visible
	print("TEST G22 opak ekranda dünya gizlenir: önce=%s açıkken gizli=%s kapanınca=%s" % [str(gorunen_once), str(gizli), str(geri)])
	o._hata(gorunen_once and gizli and geri, "G22 örtü gizle/geri aç")
