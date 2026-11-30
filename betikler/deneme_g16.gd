extends RefCounted
## G16 (ada NPC'leri, günlük rutin, ada temaları, kasaba üretici) + G18 (her satıcı yalnız kendi malını satar)
## denemeleri ve önizlemeleri (55-59). oyun.gd --deneme / --onizleme sonunda çağırır.

const Satici := preload("res://betikler/satici.gd")
const Uretici := preload("res://betikler/harita/kasaba_uretici.gd")
const KasabaBetik := preload("res://betikler/kasaba.gd")
const DenizBetik := preload("res://betikler/deniz.gd")
const Dukkan := preload("res://betikler/dukkan.gd")
const Rpg := preload("res://betikler/durum/rpg.gd")
const Karakter := preload("res://betikler/karakter.gd")


static func calistir(o: Node) -> void:
	Engine.time_scale = 4.0
	if o.karada:
		o.gemiye_bin()
	o.ekranlari_kapat()
	_g16_kasabalar(o)
	_g16_rutin(o)
	_g16_uretici(o)
	await _g18(o)
	Engine.time_scale = 1.0


## Kasaba başına NPC sayısı (adlı + halk) 6-20, farklı roller ve temalar; halk konuşabilir.
static func _g16_kasabalar(o: Node) -> void:
	var sayilar: Array = []
	var temalar: Array = []
	var tamam := true
	for kb in o.kasabalar:
		var toplam: int = kb.npcler.size() + kb.halk.size()
		var roller := {}
		for h in kb.halk:
			roller[h.rol] = int(roller.get(h.rol, 0)) + 1
		sayilar.append("%s=%d (adlı %d + halk %d, roller %s)" % [kb.veri.ad, toplam, kb.npcler.size(), kb.halk.size(), str(roller)])
		temalar.append(str(kb.veri.get("tema", "")))
		if toplam < 6 or toplam > 20 or roller.size() < 3:
			tamam = false
		if not kb._diyalog_kayitli:
			kb.diyaloglari_kaydet(o.diyalog)
	# halk konuşması
	var h0: Dictionary = o.kasabalar[0].halk[0]
	o.diyalog.ac(str(h0.id), "", o.npc_degiskenleri())
	var konusur: bool = o.diyalog.acik and o.diyalog._secenekler.size() >= 2
	o.diyalog.kapat()
	var farkli_tema: bool = temalar[0] != temalar[1] and temalar[1] != temalar[2] and temalar[0] != temalar[2]
	print("TEST G16 NPC sayısı: %s · temalar=%s · halk konuşur=%s (%s)" % [" | ".join(sayilar), str(temalar), str(konusur), str(h0.ad)])
	o._hata(tamam and farkli_tema and konusur, "G16 ada NPC sayısı/tema")


## Günlük rutin: sabah iş yeri, akşam meyhane, gece ev (evdekiler görünmez, muhafızların yarısı nöbette);
## yürüme yürünebilir alanda kalır ve hedefe yaklaşır.
static func _g16_rutin(o: Node) -> void:
	var kb: Node2D = o.kasabalar[0]
	var meyhane: Vector2 = kb._kapi("Meyhane")
	kb.saat_zorla = 8.0
	kb.halk_evre_uygula(true)
	var sabah_ort := _ort_uzaklik(kb, meyhane)
	var sabah_is := 0
	for h in kb.halk:
		if (h.p as Vector2).distance_to(h.is_yeri) < 1.0:
			sabah_is += 1
	kb.saat_zorla = 20.0
	kb.halk_evre_uygula(true)
	var aksam_ort := _ort_uzaklik(kb, meyhane)
	kb.saat_zorla = 2.0
	kb.halk_evre_uygula(true)
	var evde := 0
	var nobet := 0
	for h in kb.halk:
		if h.evde:
			evde += 1
		elif h.rol == "muhafiz":
			nobet += 1
	# Yürüme: öğlen meydana git (evreler kademeli), 12 sn simülasyon
	kb.saat_zorla = 8.0
	kb.halk_evre_uygula(true)
	kb.saat_zorla = 12.0
	var once := 0.0
	var gezen := 0
	kb.halk_evre_uygula(false)
	for h in kb.halk:
		once += (h.p as Vector2).distance_to(h.hedef)
	for i in 120:
		kb._halk_isle(0.1, Vector2(-99999, -99999))
		kb._zaman += 0.1
	var sonra := 0.0
	var yurunur := true
	for h in kb.halk:
		if h.evde:
			continue
		if not kb.yuruyebilir(h.p):
			yurunur = false
		if h.evre == "meydan":
			gezen += 1
		sonra += minf((h.p as Vector2).distance_to(h.hedef), 400.0)
	kb.saat_zorla = -1.0
	kb.halk_evre_uygula(true)
	print("TEST G16 rutin: sabah iş yerinde %d/%d · meyhaneye ort. uzaklık sabah %.0f → akşam %.0f px · gece evde %d, nöbette muhafız %d · öğlen yürüyüş hedefe kalan %.0f → %.0f px, meydanda %d, yürünebilir=%s" % [
		sabah_is, kb.halk.size(), sabah_ort, aksam_ort, evde, nobet, once, sonra, gezen, str(yurunur)])
	o._hata(sabah_is >= kb.halk.size() - 1 and aksam_ort < sabah_ort and evde > 0 and sonra < once * 0.6 and yurunur, "G16 günlük rutin")


static func _ort_uzaklik(kb: Node2D, p: Vector2) -> float:
	var t := 0.0
	var n := 0
	for h in kb.halk:
		if h.rol in ["muhafiz", "cocuk"]:
			continue
		t += (h.p as Vector2).distance_to(p)
		n += 1
	return t / maxf(1.0, float(n))


static func ada_kaydi(o: Node, v: Dictionary, merkez: Vector2) -> Dictionary:
	var b: Array = v.boyut
	return o.deniz._ada(merkez, 0.0, str(v.ad), true, int(b[0]), int(b[1]))


## Kasaba üretici: aynı tohum → aynı kasaba; türe/bölgeye göre tema; kasaba.gd ile kurulur, 6-20 NPC, yürünebilir.
static func _g16_uretici(o: Node) -> void:
	var durumlar: Array = []
	var tamam := true
	var ornekler := [["koy", "tropik"], ["koy", "sisli"], ["sehir", "acik_okyanus"], ["kale", "donanma"], ["gizli_koy", "korsan"], ["koy", "korsan"]]
	for i in ornekler.size():
		var girdi := {"tohum": 9100 + i, "tur": ornekler[i][0], "bolge": ornekler[i][1], "ad": "", "merkez": Vector2(-20000 - i * 3000, -20000)}
		var v := Uretici.uret(girdi)
		var v2 := Uretici.uret(girdi)
		var ayni := JSON.stringify(v) == JSON.stringify(v2)
		var baska := JSON.stringify(Uretici.uret({"tohum": 9200 + i, "tur": ornekler[i][0], "bolge": ornekler[i][1], "ad": "", "merkez": girdi.merkez})) != JSON.stringify(v)
		var kb: Node2D = KasabaBetik.new()
		o.add_child(kb)
		kb.kur(v, ada_kaydi(o, v, girdi.merkez), o)
		kb.diyaloglari_kaydet(o.diyalog)
		var toplam: int = kb.npcler.size() + kb.halk.size()
		var yur := true
		for n in kb.npcler:
			if not kb.yuruyebilir(n.p):
				yur = false
		for h in kb.halk:
			if not h.evde and not kb.yuruyebilir(h.p):
				yur = false
		var satici_ok := true
		for n in v.npcler:
			if Satici.npc_turu(str(n.id), v) == "" or not o.diyalog.veri.has(str(n.id)):
				satici_ok = false
		durumlar.append("%s/%s→%s '%s' NPC %d (satıcı %d) bina %d aynı=%s farklı=%s yürür=%s" % [ornekler[i][0], ornekler[i][1], v.tema, v.ad, toplam, v.npcler.size(),
			kb.binalar.size(), str(ayni), str(baska), str(yur)])
		if not (ayni and baska and yur and satici_ok and toplam >= 6 and toplam <= 20):
			tamam = false
		kb.queue_free()
	print("TEST G16 kasaba üretici: " + " | ".join(durumlar))
	o._hata(tamam, "G16 kasaba üretici")


## G18: her satıcı yalnız kendi malını satar; stok azalır ve yenilenir; ada farkı; satın alma → stat → kayıt.
static func _g18(o: Node) -> void:
	var kb: Node2D = o.kasabalar[0]
	o.gemi.position = o.yanasma_noktasi(kb)
	o.karaya_cik(kb)
	var gun0: int = o.sim.gun
	# Her satıcının kategorileri
	var beklenen := {"ferhat": ["esya_silah"], "bora": ["esya_zirh"], "hasan": ["yukseltme"], "saffet": ["hizmet"]}
	var kat_ok := true
	var kat_yazi: Array = []
	for npc in ["ferhat", "bora", "yusuf", "hatice", "leyla", "saffet", "selim", "nazli", "melek", "lale", "hasan", "cemil", "hizir", "elif"]:
		var tur := Satici.npc_turu(npc)
		var k := Satici.kayit(o.durum.saticilar, npc, tur, "balikci_koyu", "tropik", gun0, 1)
		var kat: Array = Satici.kategoriler(k)
		kat_yazi.append("%s(%s)=%s" % [npc, tur, ",".join(kat)])
		if beklenen.has(npc):
			for c in kat:
				if not (beklenen[npc] as Array).has(c):
					kat_ok = false
	var silahci_zirh_yok: bool = not Satici.kategoriler(o.durum.saticilar["ferhat"]).has("esya_zirh") and not Satici.kategoriler(o.durum.saticilar["ferhat"]).has("yukseltme")
	print("TEST G18 satıcı stokları: " + " ".join(kat_yazi))
	o.durum.saticilar.clear()
	# Konuşmadan dükkân: Ferhat'ın eski "dukkan:silah" bağlantısı → yalnız onun stoğu
	o.altin = 5000
	o.konus("ferhat")
	o._etki("dukkan:silah:Kara Ferhat'ın Silahhanesi", "ferhat")
	await o._bekle(0.1)
	var ekran: Control = o.dukkan_ekrani
	var satir_ok: bool = ekran != null and not o.dukkan_satici.is_empty()
	var satirlar: Array = ekran.satirlar() if ekran != null else []
	for s in satirlar:
		if s.tur != "esya" or str(Dukkan.esya(str(s.id)).get("yuva", "")) != "silah":
			satir_ok = false
	var baslik_ok: bool = ekran != null and str(ekran.baslik).findn("Ferhat") >= 0
	# Genel menü yok: ekranda tek sekme tuşu
	await o.get_tree().process_frame
	await o.get_tree().process_frame
	var sekme_tusu := 0
	if ekran != null:
		for t in ekran._tuslar:
			if str(t[1]) == "sekme":
				sekme_tusu += 1
	# Stok azalır → tükenir → gün geçince yenilenir
	var k: Dictionary = o.dukkan_satici
	var a0 := Satici.adet(k, "esya:celik_pala")
	var kp: Dictionary = o.kaptan()
	var mesajlar: Array = []
	for id in ["celik_pala", "zincir_zirh", "celik_gogusluk"]:
		while (o.durum.sandik as Array).has(id):
			(o.durum.sandik as Array).erase(id)
	for i in a0 + 1:
		kp.kusanilan.erase("silah")   # her alımda boş elle (takılı engeli olmasın)
		mesajlar.append(o.dukkan_al("esya", "celik_pala", kp))
	var tukendi: bool = Satici.adet(k, "esya:celik_pala") == 0 and str(mesajlar[-1]).begins_with("Tükendi")
	o.ekranlari_kapat()
	o.sim.gun = gun0 + int(Satici.veri().get("yenile_gun", 3))
	o.satici_ac("ferhat")
	var yenilendi: bool = Satici.adet(o.dukkan_satici, "esya:celik_pala") > 0
	o.ekranlari_kapat()
	# Ada farkı: aynı silahçı türü iki temada farklı fiyat; fırtına kılıcı yalnız kale/korsan temasında
	var ka := Satici.kayit({}, "deneme_a", "silahci", "balikci_koyu", "tropik", 0, 5)
	var kk := Satici.kayit({}, "deneme_b", "silahci", "kale_kasabasi", "sisli", 0, 5)
	var fa := Satici.fiyat(ka, "esya:celik_pala", o.durum.gemi)
	var fk := Satici.fiyat(kk, "esya:celik_pala", o.durum.gemi)
	var nadir: bool = not Satici.var_mi(ka, "esya:firtina_kilici") and Satici.var_mi(kk, "esya:firtina_kilici")
	# Satın alma → stat → kayıt → yükleme (Bora'dan zincir zırh)
	o.satici_ac("bora")
	kp.kusanilan.erase("zirh")
	Dukkan.uye_yenile(kp)
	var sav0 := float(Dukkan.uye_bonusu(kp).get("savunma", 0.0))
	var m_zirh: String = o.dukkan_al("esya", "zincir_zirh", kp)
	var sav1 := float(Dukkan.uye_bonusu(kp).get("savunma", 0.0))
	var bora_adet := Satici.adet(o.dukkan_satici, "esya:zincir_zirh")
	o.ekranlari_kapat()
	var kayit: Dictionary = JSON.parse_string(JSON.stringify(o.kayit_sozlugu()))
	o.durum.saticilar["bora"].stok["esya:zincir_zirh"] = 99
	o.kayit_uygula(kayit)
	var yuklendi: bool = o.durum.saticilar.has("bora") and int(o.durum.saticilar["bora"].stok.get("esya:zincir_zirh", -5)) == bora_adet \
		and str(o.kaptan().kusanilan.get("zirh", "")) == "zincir_zirh"
	# Hizmet (Leyla şifa) ve tüccar (Selim mal al/sat)
	o.altin = 5000
	o.satici_ac("leyla")
	var yarali: Dictionary = o.kadro()[0] if not o.kadro().is_empty() else o.kaptan()
	yarali.can = 1.0
	var m_sifa: String = o.dukkan_al("hizmet", "sifa")
	var sifa_ok: bool = float(yarali.can) >= float(yarali.can_max) - 0.1
	o.ekranlari_kapat()
	o.satici_ac("selim")
	var mal_id := ""
	for s in Satici.satirlar(o.dukkan_satici):
		if s.tur == "mal":
			mal_id = str(s.id)
			break
	var kg0 := int(o.durum.kargo.get(mal_id, 0))
	var m_mal: String = o.dukkan_al("mal", mal_id)
	var kg1 := int(o.durum.kargo.get(mal_id, 0))
	var m_sat: String = o.dukkan_al("mal_sat", mal_id)
	var tuccar_ok: bool = mal_id != "" and kg1 == kg0 + 1 and int(o.durum.kargo.get(mal_id, 0)) == kg0
	# Silahçıdan zırh alınamaz (stokta yok)
	o.ekranlari_kapat()
	o.satici_ac("ferhat")
	var m_yanlis: String = o.dukkan_al("esya", "celik_gogusluk", kp)
	o.ekranlari_kapat()
	# AI korsan satıcıdan alışveriş: silahçıdan yalnız silah
	var korsan: Dictionary = (o.sim.liste[0] as Dictionary).duplicate(true)
	korsan.altin = 3000
	korsan.kaptan.kusanilan = {}
	var kf := Satici.kayit({}, "ferhat", "silahci", "kale_kasabasi", "korsan", 0, 3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var alinan := Satici.ai_alisveris(korsan, kf, ["zirh", "silah", "yelken"], rng)
	var ai_ok: bool = alinan.size() == 1 and str(alinan[0].k).begins_with("esya:") and str(korsan.kaptan.kusanilan.get("silah", "")) != ""
	print("TEST G18 satıcı: Ferhat ekranı yalnız silah=%s (%d satır) başlık=%s sekme tuşu=%d · celik_pala stok %d → tükendi=%s ('%s') → %d gün sonra yenilendi=%s · fiyat tropik köy %d / sisli kale %d · fırtına kılıcı yalnız kalede=%s · silahçıda zırh yok=%s ('%s') · Bora '%s' savunma %d→%d, kayıt/yükleme=%s · Leyla şifa '%s'=%s · Selim '%s' / '%s' =%s · AI korsan %s" % [
		str(satir_ok), satirlar.size(), str(baslik_ok), sekme_tusu, a0, str(tukendi), str(mesajlar[-1]), int(Satici.veri().get("yenile_gun", 3)), str(yenilendi), fa, fk, str(nadir),
		str(silahci_zirh_yok), m_yanlis, m_zirh, int(sav0), int(sav1), str(yuklendi), m_sifa, str(sifa_ok), m_mal, m_sat, str(tuccar_ok), str(alinan)])
	o._hata(kat_ok and silahci_zirh_yok and satir_ok and baslik_ok and sekme_tusu <= 1 and tukendi and yenilendi and fa != fk and nadir and sav1 > sav0
		and yuklendi and sifa_ok and tuccar_ok and m_yanlis.find("satmıyor") >= 0 and ai_ok, "G18 satıcı stokları")
	o.gemiye_bin()


# --- Önizleme 55-59 -----------------------------------------------------------------------

static func onizleme(o: Node, klasor: String) -> void:
	if o.karada:
		o.gemiye_bin()
	o.ekranlari_kapat()
	o.altin = 2400
	var kb: Node2D = o.kasabalar[0]
	o.gemi.position = o.yanasma_noktasi(kb)
	o.kamera.reset_smoothing()
	o.karaya_cik(kb)
	# 55: sabah kalabalık (Başlangıç Limanı): iş yerlerinde balıkçılar, çıraklar, muhafızlar, meydanda çocuklar
	kb.saat_zorla = 8.0
	kb.halk_evre_uygula(true)
	o.korsan_kara.p = kb.meydan_merkezi() + Vector2(60, 70)
	o.kamera.reset_smoothing()
	await o._bekle(0.6)
	await o._goruntu(klasor, "55_kalabalik_kasaba_sabah")
	# 56: akşam meyhane önü
	kb.saat_zorla = 20.5
	kb.halk_evre_uygula(true)
	o.korsan_kara.p = kb._kapi("Meyhane") + Vector2(150, 90)
	o.kamera.reset_smoothing()
	await o._bekle(0.6)
	await o._goruntu(klasor, "56_aksam_meyhane")
	kb.saat_zorla = -1.0
	# 57: tek satıcı dükkânı (Kara Ferhat — yalnız silah)
	o.satici_ac("ferhat")
	await o._bekle(0.4)
	await o._goruntu(klasor, "57_satici_silahci")
	o.ekranlari_kapat()
	# 58: başka satıcı (Yusuf Reis — tersane)
	o.satici_ac("yusuf")
	await o._bekle(0.4)
	await o._goruntu(klasor, "58_satici_tersane")
	o.ekranlari_kapat()
	o.gemiye_bin()
	# 59: üretilmiş bir köy (kasaba_uretici): boş denizde geçici ada + kasaba
	var m := Vector2.ZERO
	for i in 400:
		var aday := Vector2(800 + (i % 20) * 450, 800 + (i / 20) * 330)
		if aday.x < o.DUNYA.x - 1200 and aday.y < o.DUNYA.y - 900 and o.deniz._bos_mu(aday, 700.0):
			m = aday
			break
	var v := Uretici.uret({"tohum": 4242, "tur": "koy", "bolge": "tropik", "ad": "", "merkez": m})
	var ada := ada_kaydi(o, v, m)
	var ciz := AdaCiz.new()
	ciz.d = o.deniz
	ciz.a = ada
	o.add_child(ciz)
	var yk: Node2D = KasabaBetik.new()
	o.add_child(yk)
	yk.kur(v, ada, o)
	yk.saat_zorla = 12.0
	yk.halk_evre_uygula(true)
	o.gemi.position = o.yanasma_noktasi(yk)
	o.karaya_cik(yk)
	o.korsan_kara.p = yk.meydan_merkezi() + Vector2(40, 60)
	o.kamera.reset_smoothing()
	await o._bekle(0.8)
	await o._goruntu(klasor, "59_uretilen_koy")
	o.gemiye_bin()
	yk.queue_free()
	ciz.queue_free()


## Önizleme için tek adayı çizen küçük düğüm (deniz.gd artık parça düğümleriyle çiziyor)
class AdaCiz extends Node2D:
	var d: Node2D
	var a: Dictionary

	func _draw() -> void:
		d.ada_ciz(self, a)
