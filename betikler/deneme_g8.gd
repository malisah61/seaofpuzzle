extends RefCounted
## G8-G14 (30 Kasım sabahı kullanıcı geri bildirimi) denemeleri. oyun.gd --deneme sonunda çağırır.
## Her satır "TEST G.. ..." yazar; başarısızlık oyun._hata ile push_error olur ("G denemesi başarısız").

const KG := preload("res://betikler/karakter_gorunum.gd")
const Sans := preload("res://betikler/sans_oyunu.gd")
const Rpg := preload("res://betikler/durum/rpg.gd")
const Dukkan := preload("res://betikler/dukkan.gd")
const Diyalog := preload("res://betikler/diyalog.gd")


static func calistir(o: Node) -> void:
	Engine.time_scale = 4.0
	if o.karada:
		o.gemiye_bin()
	for c in o.canavarlar.liste:
		c.bekleme = 0.0
	o.ekranlari_kapat()
	await _g8(o)
	_g9(o)
	_g10(o)
	_g11(o)
	await _g12(o)
	await _g13(o)
	_g14(o)
	_ticaret(o)
	Engine.time_scale = 1.0


## G8: gemi savaşında mor sabotaj sonrası tahtayı örten karanlık katman yok; mürekkepli taşlar görünür.
static func _g8(o: Node) -> void:
	var k: Dictionary = o.korsanlar.liste[0]
	o.savas_baslat(k, 3, "bordalama")
	await o._bekle(0.3)
	var s: Node = o.savas
	var var_mi = s != null and s.mod == "bordalama"
	var sis_var = "sis" in s.oyuncu
	# Büyük mor: düşman 6 mor eşleştirir → oyuncunun tahtasında mürekkepli taşlar
	var say = [0, 0, 0, 0, 6]
	s.dusman.motor.murekkeple(0)
	var once: int = s.oyuncu.motor.murekkepli_sayisi()
	s._olay_isle(s.dusman, s.oyuncu, {"kademe": 1, "sayim": say, "hucreler": [], "olusan": [], "patlayan": [], "kilit_kirilan": [],
		"pusula": false, "dusme": _sifir_dusme()})
	var sonra: int = s.oyuncu.motor.murekkepli_sayisi()
	var gorunur = true
	for i in 64:
		gorunur = gorunur and int(s.oyuncu.motor.renk[i]) >= 0
	print("TEST G8 sabotaj: savaş=%s mürekkepli %d->%d, eski sis alanı=%s, tüm taşlar yerinde=%s" % [str(var_mi), once, sonra, str(sis_var), str(gorunur)])
	o._hata(var_mi and not sis_var and sonra >= 3 and gorunur, "G8 mor sabotaj tahtayı karartmaz")
	s.kac()
	await o._bekle(0.2)
	if s.asama == "son":
		s.devam()
	await o._bekle(0.2)


## G9: takip menzili, süresi, güvenli bölge, kaçış şansı (hız farkı).
static func _g9(o: Node) -> void:
	var kr: Node = o.korsanlar
	var k: Dictionary = o.korsanlar.liste[0]
	var menzil: float = kr.gorus_menzili(k)
	k.takip = 0.0
	var uzak: String = kr.takip_birak_nedeni(k, menzil * 1.6, false)
	var yakin: String = kr.takip_birak_nedeni(k, menzil * 0.5, false)
	k.takip = 999.0
	var sure: String = kr.takip_birak_nedeni(k, menzil * 0.5, false)
	k.takip = 0.0
	var guv: String = kr.takip_birak_nedeni(k, menzil * 0.5, true)
	var bildirildi = [false]
	var f = func(_k, _n): bildirildi[0] = true
	kr.kacildi.connect(f)
	kr.takibi_birak(k, "uzak")
	kr.kacildi.disconnect(f)
	var bekleme_var: bool = float(k.takip_ara) > 0.0 and not bool(k.takipte)
	# Hız: yelken yükseltmesi kaçış şansını artırır; ağır kalyon yavaş kovalar
	var g: Dictionary = o.durum.gemi
	var yelken0 = int(g.get("yelken", 0))
	g.yelken = 0
	o.gemi.veri = g
	var s0: float = o.kacis_sansi(k)
	g.yelken = 3
	var s1: float = o.kacis_sansi(k)
	g.yelken = yelken0
	var kalyon = k.duplicate(true)
	kalyon.gemi.sinif = "kalyon"
	var sandal = k.duplicate(true)
	sandal.gemi.sinif = "sandal"
	var vk: float = kr.kovalama_hizi(kalyon)
	var vs: float = kr.kovalama_hizi(sandal)
	print("TEST G9 takip: menzil=%d uzak='%s' yakın='%s' süre='%s' güvenli='%s' bildirim=%s ara=%s · kaçış şansı yelken0 %.2f → yelken3 %.2f · kovalama kalyon %d < sandal %d" % [
		int(menzil), uzak, yakin, sure, guv, str(bildirildi[0]), str(bekleme_var), s0, s1, int(vk), int(vs)])
	o._hata(uzak == "uzak" and yakin == "" and sure == "sure" and guv == "guvenli" and bildirildi[0] and bekleme_var, "G9 takip bırakma")
	o._hata(s1 > s0 and vk < vs and s0 >= 0.15 and s1 <= 0.9, "G9 hız ve kaçış şansı")
	# Konuşmadaki "Kaç": zar tutmazsa savaş başlar
	o.test_modu = true
	k["_kac_zar"] = true
	o._rng.seed = 7
	var basari = 0
	for i in 40:
		if o._rng.randf() < o.kacis_sansi(k):
			basari += 1
	k.erase("_kac_zar")
	print("TEST G9 kaç zarı: 40 denemede %d başarı (şans %.2f)" % [basari, o.kacis_sansi(k)])
	o._hata(basari > 0 and basari < 40, "G9 kaçış şansa bağlı")


## G10: şans oyunu — 1000 el simülasyonu, oyuncu (akıllı strateji) kazanma oranı.
static func _g10(o: Node) -> void:
	var sonuc = {}
	for sev in ["caylak", "orta", "usta"]:
		sonuc[sev] = Sans.el_simule(1000, sev, false)
	var kolay: Dictionary = Sans.el_simule(1000, "orta", true)
	# Kurallar: 6-5-4 sırası
	var rng = RandomNumberGenerator.new()
	rng.seed = 3
	var kural_tamam = true
	for i in 300:
		var el = Sans.yeni_el()
		while not el.bitti:
			Sans.at(el, rng)
		var t: Array = el.tutulan
		if t.size() >= 2 and not (t[0] == 6 and t[1] == 5):
			kural_tamam = false
		if t.size() == 3 and int(el.kargo) < 2:
			kural_tamam = false
	# İki ayrı tohumsuz koşu aynı sonuç vermez (gerçek rastgelelik)
	var a: Dictionary = Sans.el_simule(200, "orta")
	var b: Dictionary = Sans.el_simule(200, "orta")
	var farkli: bool = a.kazandi != b.kazandi or a.kaybetti != b.kaybetti
	print("TEST G10 şans oyunu 1000 el: çaylak %%%d · orta (Zeki) %%%d · usta (Demirhan) %%%d · kolay modda orta %%%d · kural=%s rastgele=%s" % [
		int(sonuc.caylak.oran * 100), int(sonuc.orta.oran * 100), int(sonuc.usta.oran * 100), int(kolay.oran * 100), str(kural_tamam), str(farkli)])
	var hedef_tamam: bool = sonuc.orta.oran >= 0.40 and sonuc.orta.oran <= 0.52 and sonuc.usta.oran >= 0.38 and sonuc.usta.oran <= 0.50 and kolay.oran <= 0.55
	o._hata(hedef_tamam and kural_tamam, "G10 şans oyunu dengesi")
	var m: Dictionary = Sans.masa_bilgisi("usta")
	o._hata(int(m.min) >= 50 and int(m.max) <= 200 and int(Sans.masa_bilgisi("orta").max) <= 60, "G10 bahis limitleri")
	# Ekran: bahis al → oyna → sonuç; altın tutarlı
	var ekran = Sans.new()
	o.arayuz.add_child(ekran)
	ekran.ac(o, "Zeki", "orta")
	o.altin = 500
	ekran.eylem("at")
	var i = 0
	while ekran.asama == "oyuncu" and i < 5:
		ekran._anim = 0.0
		ekran.eylem("dur" if int(ekran.oyuncu_el.kargo) >= 0 else "at")
		i += 1
	while ekran.asama == "npc" and i < 20:
		ekran._anim = 0.0
		ekran._npc_adim()
		i += 1
	var beklenen: int = 500 + (ekran.bahis if ekran.sonuc == "kazandi" else (0 if ekran.sonuc == "berabere" else -ekran.bahis))
	print("TEST G10 masa: bahis %d sonuç %s altın %d (beklenen %d)" % [ekran.bahis, ekran.sonuc, o.altin, beklenen])
	o._hata(ekran.asama == "son" and o.altin == beklenen, "G10 masa akışı")
	ekran.queue_free()


## G11: ekonomi tablosu — her NPC altın değeri kendi zenginlik sınıfında; savaş ganimeti tablo aralığında.
static func _g11(o: Node) -> void:
	var e: Dictionary = Rpg.veri("ekonomi")
	var siniflar: Dictionary = e.get("zenginlik_siniflari", {})
	var npc_sinif: Dictionary = e.get("npc_zenginlik", {})
	var veri: Dictionary = o.diyalog.veri
	var ihlal: Array = []
	var sayilan = 0
	for id in veri:
		if str(id).begins_with("_") or id in ["korsan", "canavar", "ziyaretci", "tuccar_gemi", "balikci", "kacakci", "donanma", "donanma_takip"] or bool(veri[id].get("uretilen", false)):
			continue   # G16: üretilmiş halk/satıcı konuşmalarında altın etkisi yok
		if not npc_sinif.has(id):
			ihlal.append("%s: sınıf yok" % id)
			continue
		var ar: Array = siniflar[npc_sinif[id]].aralik
		for dk in veri[id].get("dugumler", {}):
			var d: Dictionary = veri[id].dugumler[dk]
			var etkiler: Array = (d.get("etki", []) as Array).duplicate()
			for s in d.get("secenekler", []):
				etkiler += s.get("etki", [])
			for et in etkiler:
				if str(et).begins_with("altin"):
					var n = absi(int(str(et).substr(5)))
					sayilan += 1
					if n < int(ar[0]) or n > int(ar[1]):
						ihlal.append("%s/%s %s" % [id, dk, et])
	var Sy := preload("res://betikler/savas/savas_yoneticisi.gd")
	var g1: int = Sy.ganimet_hesapla(1, false, 2, 1)
	var g3: int = Sy.ganimet_hesapla(3, false, 4, 3)
	var kalyon = int(Dukkan.sinif("kalyon").get("fiyat", 0))
	var savas_basina = int(g1 * 0.75)
	print("TEST G11 ekonomi: %d NPC altın değeri, ihlal=%s · ganimet Sv1 %d / Sv3 %d · kalyon %d altın ≈ %d savaş · maaş %d/gün · başlangıç %d" % [
		sayilan, str(ihlal), g1, g3, kalyon, kalyon / maxi(1, savas_basina), o.gunluk_maas(), int(e.get("baslangic_altin", 0))])
	o._hata(ihlal.is_empty() and sayilan > 20, "G11 NPC altınları tabloda")
	o._hata(g1 >= 120 and g1 <= 180 and g3 >= 200 and g3 <= 280 and kalyon / maxi(1, savas_basina) >= 15, "G11 ganimet ve gemi fiyatı")


## G12: kıyafet değiştir → karaya in → gemiye dön → savaş aç: her sahnede aynı görünüm imzası.
static func _g12(o: Node) -> void:
	var kp: Dictionary = o.kaptan()
	var eski: Dictionary = (kp.get("kusanilan", {}) as Dictionary).duplicate()
	kp.kusanilan = eski.duplicate()
	kp.kusanilan["sapka"] = "kaptan_sapkasi"
	kp.kusanilan["ceket"] = "kizil_kaptan_ceketi"
	var beklenen: String = KG.imza(kp, true)
	KG.son_cizilen.clear()
	# Kara
	var kb: Node2D = o.kasabalar[0]
	o.gemi.position = o.yanasma_noktasi(kb)
	o.karaya_cik(kb)
	await o._bekle(0.25)
	var kara: String = KG.son_cizilen.get("kara", "")
	o.gemiye_bin()
	for c in o.canavarlar.liste:
		c.bekleme = 0.0
	# Gemi içi
	o.gemi_ici_ac()
	await o._bekle(0.25)
	var gic: String = KG.son_cizilen.get("gemi_ici", "")
	o.ekranlari_kapat()
	# Dükkân
	o.dukkan_ac("kiyafet", "Terzi")
	await o._bekle(0.2)
	var dk: String = KG.son_cizilen.get("dukkan", "")
	o.ekranlari_kapat()
	# Savaş
	o.savas_baslat(o.korsanlar.liste[1], 4, "bordalama")
	await o._bekle(0.3)
	var sv: String = KG.son_cizilen.get("savas", "")
	o.savas.kac()
	await o._bekle(0.2)
	if o.savas != null and o.savas.asama == "son":
		o.savas.devam()
	await o._bekle(0.2)
	print("TEST G12 görünüm: kara=%s gemi_içi=%s dükkân=%s savaş=%s · imza=%s" % [str(kara == beklenen), str(gic == beklenen), str(dk == beklenen), str(sv == beklenen), beklenen.left(60)])
	o._hata(kara == beklenen and dk == beklenen and sv == beklenen and gic == beklenen, "G12 her sahnede aynı kıyafet")
	# AI korsan ve mürettebat da tek kaynaktan
	var ai: Dictionary = o.sim.liste[0]
	var ai_g: Dictionary = KG.gorunum(ai.kaptan)
	o._hata(str(ai_g.palet) != "", "G12 AI korsan görünümü")
	kp.kusanilan = eski


## G13: AI korsan kasaba limanına yanaşır, karaya iner (kasabada dolaşır), alışveriş yapıp yola çıkar; oyuncu düello daveti.
static func _g13(o: Node) -> void:
	var sim: Node = o.sim
	var k: Dictionary = {}
	for x in sim.liste:
		if sim.aktif(x) and not sim.demirde(x):
			k = x
			break
	var kb: Node2D = o.kasabalar[0]
	k.p = sim.kasaba_iskeleleri[0]
	k.hedef_kasaba = 0
	k.altin = 2000
	var al0: int = int(sim.istatistik.alisveris)
	sim.hedefe_vardi(k)
	var demirli: bool = sim.demirde(k)
	# Karaya çık ve korsanın karada dolaşmasını izle
	o.gemi.position = o.yanasma_noktasi(kb)
	o.karaya_cik(kb)
	k.demir.gecen = float(k.demir.sure) * 0.06
	await o._bekle(0.3)
	var z_say: int = kb.ziyaretciler.size()
	var kisi: int = kb.ziyaretciler[0].kisiler.size() if z_say > 0 else 0
	var iskele_uzak = 0.0
	if z_say > 0:
		k.demir.gecen = float(k.demir.sure) * 0.3
		await o._bekle(0.4)
		iskele_uzak = (kb.ziyaretciler[0].kisiler[0].p as Vector2).distance_to(kb.cikis_noktasi)
		k.demir.gecen = float(k.demir.sure) * 0.12
		await o._bekle(0.3)
	# Oyuncu korsanın yanına gider → "Konuş" → düello daveti (karada teke tek)
	var bulundu = {}
	if z_say > 0:
		o.korsan_kara.p = kb.ziyaretciler[0].kisiler[0].p + Vector2(20, 0)
		await o._bekle(0.15)
		bulundu = kb.en_yakin_ziyaretci(o.korsan_kara.p)
	o.ziyaretci_konus(k)
	var diyalog_acik: bool = o.diyalog.acik and o.diyalog.npc == "ziyaretci"
	o.diyalog.kapat()
	o.ziyaretci_duello(k)
	await o._bekle(0.3)
	var duello: bool = o.savas != null and o.savas.mod == "duello" and o.savas.oyuncu.kadro.is_empty()
	if o.savas != null:
		o.savas._bitir("zafer")
		o.savas.devam()
	await o._bekle(0.2)
	# Süre dolunca gemiye döner, alışveriş yapar, yola çıkar
	sim.demir_isle(k, 999.0)
	var ayrildi: bool = not sim.demirde(k)
	await o._bekle(0.2)
	var kasabadan_cikti: bool = kb.ziyaretciler.filter(func(z): return z.k == k).is_empty()
	print("TEST G13 liman ziyareti: demirledi=%s karadaki korsan=%d (kişi %d, iskeleden %d px) yakın=%s konuşma=%s düello(teke tek)=%s ayrıldı=%s kasabadan çıktı=%s alışveriş %d->%d" % [
		str(demirli), z_say, kisi, int(iskele_uzak), str(not bulundu.is_empty()), str(diyalog_acik), str(duello), str(ayrildi), str(kasabadan_cikti), al0, int(sim.istatistik.alisveris)])
	o._hata(demirli and z_say >= 1 and kisi >= 1 and iskele_uzak > 60.0 and not bulundu.is_empty() and diyalog_acik, "G13 korsan karaya iner")
	o._hata(duello and ayrildi and kasabadan_cikti and int(sim.istatistik.alisveris) > al0, "G13 düello ve yola çıkış")
	# Kalabalık sınırı
	var dolu = 0
	for x in sim.liste:
		if sim.aktif(x) and not sim.demirde(x) and dolu < 4:
			x.p = sim.kasaba_iskeleleri[0]
			x.hedef_kasaba = 0
			sim.hedefe_vardi(x)
			dolu += 1
	o._hata(sim.ziyaretciler(0).size() <= sim.LIMAN_ZIYARETCI_MAKS, "G13 limanda en çok %d korsan" % sim.LIMAN_ZIYARETCI_MAKS)
	for x in sim.liste:
		if sim.demirde(x):
			sim.demir_isle(x, 999.0)
	if o.karada:
		o.gemiye_bin()
	for c in o.canavarlar.liste:
		c.bekleme = 0.0


## G14: 10 yeni NPC (G5 + G14) konuşma ağaçları açılır ve dallanır; tüm NPC'ler ≥ 10 replik.
static func _g14(o: Node) -> void:
	var veri: Dictionary = o.diyalog.veri
	var yeni = ["ferhat", "yusuf", "nuri", "nazli", "sevda", "saffet", "demirhan", "cemil", "bekir", "elif"]
	var eksik: Array = []
	var az: Array = []
	var dallanan = 0
	for id in veri:
		if str(id).begins_with("_") or id in ["korsan", "canavar", "ziyaretci", "tuccar_gemi", "balikci", "kacakci", "donanma", "donanma_takip"] or bool(veri[id].get("uretilen", false)):
			continue   # G16: kasaba halkı ve üretilmiş satıcılar kısa (2-4 replik) konuşur
		var n = 0
		for dk in veri[id].dugumler:
			var d: Dictionary = veri[id].dugumler[dk]
			if d.has("metin"):
				n += 1
			if (d.get("secenekler", []) as Array).size() >= 2:
				dallanan += 1
		if n < 10:
			az.append("%s:%d" % [id, n])
	var acilan = 0
	for id in yeni:
		if not veri.has(id):
			eksik.append(id)
			continue
		o.diyalog.ac(id, "", o._npc_degisken(id))
		# görev teslimi gibi duruma özel girişlerde tek seçenek olabilir; normal selam en az 2 dallanır
		if o.diyalog.acik and (o.diyalog._secenekler.size() >= 2 or (o.diyalog.dugum_ad != "selam" and o.diyalog._secenekler.size() >= 1)):
			acilan += 1
			o.diyalog.secenek_sec(0)
		else:
			print("TEST G14 açılmayan: %s düğüm=%s seçenek=%d" % [id, o.diyalog.dugum_ad, o.diyalog._secenekler.size()])
		o.diyalog.kapat()
	# Ses dosyaları
	var ses_eksik: Array = []
	for s in veri.get("_ses_listesi", []):
		if not ResourceLoader.exists("res://varliklar/ses/konusma/%s.ogg" % str(s.ses)):
			ses_eksik.append(str(s.ses))
	# Kasaba yerleşimi ve kıyafet
	var yerlesik = 0
	for kb in o.kasabalar:
		for n in kb.npcler:
			if n.id in yeni:
				yerlesik += 1
	var kiyafet = 0
	for id in ["saffet", "demirhan", "cemil", "bekir", "elif"]:
		if Karakter_var(id):
			kiyafet += 1
	print("TEST G14 NPC: yeni %d/10 açıldı-dallandı, kasabada %d, kıyafet %d/5, az replikli=%s, eksik=%s, dallanan düğüm=%d, ses eksik=%s, sohbet çifti=%d" % [
		acilan, yerlesik, kiyafet, str(az), str(eksik), dallanan, str(ses_eksik), (veri.get("_npc_sohbetleri", []) as Array).size()])
	o._hata(acilan == 10 and eksik.is_empty() and az.is_empty() and yerlesik == 10 and kiyafet == 5, "G14 NPC konuşmaları")
	# Ün koşulu: yüksek ünle farklı selam
	o.durum.dostluk["bekir"] = 50.0
	o.durum.un = 0.0
	o.diyalog.ac("bekir", "", o._npc_degisken("bekir"))
	var d0: String = o.diyalog.dugum_ad
	o.diyalog.kapat()
	o.durum.un = 400.0
	o.diyalog.ac("bekir", "", o._npc_degisken("bekir"))
	var d1: String = o.diyalog.dugum_ad
	o.diyalog.kapat()
	o.durum.un = 0.0
	print("TEST G14 ün: düşük ün '%s' → yüksek ün '%s'" % [d0, d1])
	o._hata(d0 != d1, "G14 ünle değişen selam")
	# Dostluk indirimi
	o.dukkan_npc = "ferhat"
	o.durum.dostluk["ferhat"] = 70.0
	var ind: float = o.dukkan_indirimi()
	o.dukkan_npc = ""
	o._hata(is_equal_approx(ind, 0.9), "G14 dost indirimi")


static func _sifir_dusme() -> PackedFloat32Array:
	var d := PackedFloat32Array()
	d.resize(64)
	return d


## Aşama C — ticaret rotaları: üreten limandan al, isteyen limana sat → kâr; ambar sınırı; kayıt.
static func _ticaret(o: Node) -> void:
	var T := preload("res://betikler/ticaret.gd")
	var ls: Array = o.limanlar.liste
	o.durum.kargo = {}
	o.altin = 3000
	var a: Dictionary = ls[0]
	var mal: String = T.uretim(0)
	var hedef: Dictionary = {}
	for i in ls.size():
		if T.talep(i) == mal:
			hedef = ls[i]
			break
	var kap: int = T.kapasite(o.durum.gemi)
	var m1: String = o.liman_eylem(a, "al:%s:0" % mal)
	var dolu: int = T.dolu(o.durum.kargo)
	var harcanan: int = 3000 - int(o.altin)
	var fazla: String = o.liman_eylem(a, "al:%s:1" % mal)
	var kayit: Dictionary = o.kayit_sozlugu()
	var kayitta: bool = int(kayit.get("kargo", {}).get(mal, 0)) == dolu
	var a0: int = o.altin
	var m2: String = o.liman_eylem(hedef, "sat:%s:0" % mal) if not hedef.is_empty() else ""
	var kazanc: int = int(o.altin) - a0
	var kar: int = kazanc - harcanan
	print("TEST ticaret: %s ucuz %s, aranan liman %s · ambar %d/%d · '%s' · fazla: '%s' · satış '%s' · kâr %d (harcanan %d) · kayıtta=%s" % [
		str(a.ad), mal, str(hedef.get("ad", "-")), dolu, kap, m1, fazla, m2, kar, harcanan, str(kayitta)])
	o._hata(dolu == kap and fazla.begins_with("Ambar") and not hedef.is_empty() and kar > 0 and kayitta and o.durum.kargo.is_empty(), "Ticaret rotası")
	o._hata(kar >= 60 and kar <= 400, "Ticaret kârı ekonomi aralığında (bir savaş kadar)")
	o.altin = 500


static func Karakter_var(id: String) -> bool:
	var K := preload("res://betikler/karakter.gd")
	return K.palet_al(id) != K.PALETLER["korsan"]


## G8-G14 önizleme görüntüleri (--onizleme): 37 sabotaj anı, 38 kaçış, 39 şans oyunu, 40 kıyafet (kara/savaş/gemi içi),
## 41 limanda karaya inen AI korsan, 42 yeni NPC konuşması, 43 korsanla konuşma (düello daveti).
static func onizleme(o: Node, klasor: String) -> void:
	if o.karada:
		o.gemiye_bin()
	for c in o.canavarlar.liste:
		c.bekleme = 0.0
	o.ekranlari_kapat()
	# Kıyafet: kaptana şapka + ceket giydir (her sahnede aynı görünmeli)
	var kp: Dictionary = o.kaptan()
	kp.kusanilan["sapka"] = "tuylu_sapka"
	kp.kusanilan["ceket"] = "kizil_kaptan_ceketi"
	# 37: gemi savaşında mor sabotaj anı — mürekkepli taşlar, tahta tamamen görünür
	o.savas_baslat(o.korsanlar.liste[0], 11, "bordalama")
	await o._bekle(1.0)
	var s: Node = o.savas
	s._olay_isle(s.dusman, s.oyuncu, {"kademe": 1, "sayim": [0, 0, 0, 0, 7], "hucreler": [], "olusan": [], "patlayan": [], "kilit_kirilan": [],
		"pusula": false, "dusme": _sifir_dusme()})
	await o._bekle(0.4)
	await o._goruntu(klasor, "37_sabotaj_murekkep")
	await o._goruntu(klasor, "40b_kiyafet_savas")
	s.kac()
	await o._bekle(0.2)
	if o.savas != null:
		o.savas.devam()
	await o._bekle(0.3)
	# 38: korsan karşılaşması — kaç seçeneği (şans yüzdesi)
	var k: Dictionary = o.korsanlar.liste[1]
	k.p = o.gemi.position + Vector2(140, 0)
	k["_zorla"] = true
	o.karsilasma(k)
	k.erase("_zorla")
	await o._bekle(0.5)
	o.diyalog._gorunen = 9999.0
	await o._bekle(0.1)
	await o._goruntu(klasor, "38_karsilasma_kac")
	o.diyalog.kapat()
	o.arayuz.bildir("Kaçtın! %s izini kaybetti" % str(k.ad))
	await o._bekle(0.3)
	await o._goruntu(klasor, "38b_kactin")
	# 39: şans oyunu masası
	var z := Sans.new()
	o.arayuz.add_child(z)
	z.ac(o, "Kumarbaz Zeki", "orta")
	o.altin = maxi(o.altin, 300)
	z.bahis = 30
	z.eylem("at")
	z._anim = 0.0
	if int(z.oyuncu_el.kargo) < 0:
		z.eylem("at")
		z._anim = 0.0
	z.eylem("dur") if int(z.oyuncu_el.kargo) >= 0 else z.eylem("at")
	for i in 4:
		z._anim = 0.0
		if z.asama == "npc":
			z._npc_adim()
	z._anim = 0.0
	await o._bekle(0.3)
	await o._goruntu(klasor, "39_sans_oyunu")
	z.queue_free()
	# 40: kıyafet — gemi içi ve kara
	o.gemi_ici_ac()
	await o._bekle(0.6)
	await o._goruntu(klasor, "40c_kiyafet_gemi_ici")
	o.ekranlari_kapat()
	# 41: limanda AI korsan karaya inmiş (Başlangıç Limanı) — görüntü sırasında canavar/korsan saldırısı olmasın
	if o.savasta and o.savas != null:
		o.savas.kac()
		o.savas.devam()
		await o._bekle(0.2)
	for c in o.canavarlar.liste:
		c.bekleme = 999.0
	for x in o.korsanlar.liste:
		x.bekleme = maxf(float(x.bekleme), 60.0)
	var kb: Node2D = o.kasabalar[0]
	var ak: Dictionary = o.sim.liste[2]
	for x in o.sim.ziyaretciler(0):
		o.sim.demir_isle(x, 999.0)
	o.sim.demirle(ak, 0)
	o.gemi.position = o.yanasma_noktasi(kb)
	o.karaya_cik(kb)
	ak.demir.gecen = float(ak.demir.sure) * 0.1
	await o._bekle(1.2)
	if not kb.ziyaretciler.is_empty():
		o.korsan_kara.p = kb.ziyaretciler[0].kisiler[0].p + Vector2(90, 30)
	o.kamera.reset_smoothing()
	await o._bekle(0.5)
	await o._goruntu(klasor, "40a_kiyafet_kara")
	await o._goruntu(klasor, "41_limanda_ai_korsan")
	# 43: korsanla konuşma
	o.ziyaretci_konus(ak)
	await o._bekle(0.4)
	o.diyalog._gorunen = 9999.0
	await o._bekle(0.1)
	await o._goruntu(klasor, "43_korsanla_konusma")
	o.diyalog.kapat()
	o.sim.demir_isle(ak, 999.0)
	# 42: yeni NPC — Emekli Kaptan Demirhan
	o.konus("demirhan")
	await o._bekle(0.4)
	o.diyalog._gorunen = 9999.0
	await o._bekle(0.1)
	await o._goruntu(klasor, "42_npc_demirhan")
	o.diyalog.kapat()
	o.gemiye_bin()
	# 44: liman ekranında ticaret
	o.durum.kargo = {"rom": 6, "ipek": 4}
	o.liman_ac(o.limanlar.ada_gore("Mercan Kasabası"))
	await o._bekle(0.3)
	if o.liman_ekrani != null:
		o.liman_ekrani.tikla("ticaret")
	await o._bekle(0.3)
	await o._goruntu(klasor, "44_ticaret")
	o.ekranlari_kapat()
	for c in o.canavarlar.liste:
		c.bekleme = 0.0
