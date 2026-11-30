extends RefCounted
## G21(b) EKONOMİ SİMÜLASYONU + G15/G16/G18 bağlantı denemeleri (1 Aralık gecesi).
## Ekonomi modeli oyunun GERÇEK verisini kullanır: veri/ekonomi.json (ganimet, maaş, yiyecek), veri/gemi_yukseltme.json
## (sınıf/yükseltme fiyatları, kapasite), veri/esya.json (eşya fiyatı/statı), Dukkan.engel/uygula/taraf_bonusu ve
## Rpg.savas_gucu (Match-3 ile aynı güç). Varsayımlar (TASARIM.md "DENGE ANALİZİ (b)"):
##   - oynanış saatinin ~%60'ı savaş: her 4 dakikada bir deniz savaşı, rakip güç oranı 0,75-1,25 (oyuncu dengi arar)
##   - kazanma olasılığı G21(c) eğrisi: p = r^2,7 / (r^2,7 + 1)  (0,71 → %28, 1,0 → %50, 1,54 → %76)
##   - her 20 dk bir ticaret seferi (kargo × 10 altın kâr; ticaret denemesi: 24 rom → 240), her 10 dk bir hazine
##   - her 15 dk limana uğranır ve alışveriş: sınıf > tayfa (ön saf dolana kadar, sonra yedek) > en ucuz güç artışı
##   - 1 oyun günü 30 sn → saatte 120 gün maaş + yiyecek
const Dukkan := preload("res://betikler/dukkan.gd")
const Rpg := preload("res://betikler/durum/rpg.gd")
const SavasY := preload("res://betikler/savas/savas_yoneticisi.gd")

const GUN_DK := 0.5
const SINIF_SIRA := ["sandal", "slup", "brigantin", "kalyon"]


static func kazanma(r: float) -> float:
	var x := pow(maxf(0.01, r), 2.7)
	return x / (x + 1.0)


static func _guc(kp: Dictionary, kadro: Array, g: Dictionary) -> float:
	var on: Array = kadro.slice(0, Rpg.on_saf_kapasitesi(str(g.get("sinif", "slup"))))
	var yedek: Array = kadro.slice(on.size())
	var ek := Dukkan.taraf_bonusu(kp, kadro, g, "bordalama")
	return Rpg.savas_gucu(kp, on, ek, yedek)


## Tek oyuncu yolculuğu. maas/yiyecek kişi başı günlük (float). Dönüş: saat → özet.
static func ekonomi_sim(maas: float, yiyecek: float, saat := 20, tohum := 7) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = tohum
	var e: Dictionary = Rpg.veri("ekonomi")
	var es: Dictionary = e.get("savas", {})
	var g := Dukkan.yeni_gemi()
	var kp := {"id": "kaptan", "ad": "Kaptan", "sinif": "kaptan", "saldiri": 10.0, "savunma": 8.0, "hiz": 10.0, "sadakat": 100,
		"can_max": 200.0, "can_taban": 200.0, "can": 200.0, "durum": "saglam", "kusanilan": {"silah": "pasli_pala"}}
	Dukkan.uye_yenile(kp)
	var kadro: Array = []
	for s in ["tayfa", "topcu", "tayfa"]:
		kadro.append(Dukkan.yeni_uye(s, rng, "", false))
	var altin := float(e.get("baslangic_altin", 150))
	var p0 := _guc(kp, kadro, g)
	var gelir := {"savas": 0.0, "yagma": 0.0, "ticaret": 0.0, "hazine": 0.0}
	var gider := {"maas": 0.0, "yiyecek": 0.0, "alim": 0.0, "kayip": 0.0}
	var kazan := 0
	var savas := 0
	var tur_sayaci := 0
	var ozet := {}
	var dongu := ["topcu", "cerrah", "kilic_ustasi", "dumenci", "casus", "tayfa"]
	var gun_birikim := 0.0
	var en_cok_altin := 0.0
	for dk in range(1, saat * 60 + 1):
		# günlük giderler
		gun_birikim += 1.0 / GUN_DK
		while gun_birikim >= 1.0:
			gun_birikim -= 1.0
			var n := float(kadro.size())
			var m := n * maas
			var y := n * yiyecek
			altin -= m + y
			gider.maas += m
			gider.yiyecek += y
			if altin < 0.0:
				altin = 0.0
		if dk % 4 == 0:
			savas += 1
			var pg := _guc(kp, kadro, g)
			var r := rng.randf_range(0.75, 1.25)
			var ep := pg / r
			var sv := clampi(1 + int(floor(log(maxf(1.0, ep / p0)) / log(1.55))), 1, 8)
			if rng.randf() < kazanma(r):
				kazan += 1
				var brut := float(SavasY.ganimet_hesapla(sv, false, rng.randi_range(2, 7), rng.randi_range(0, 3)))
				var net := brut * (1.0 - float(es.get("bakim_payi", 0.25)))
				var yagma := float(es.get("ai_yagma_orani", 0.35)) * (60.0 + 70.0 * sv) * rng.randf_range(0.5, 1.5)
				altin += net + yagma
				gelir.savas += net
				gelir.yagma += yagma
			else:
				# yenilgi: gövde onarımı + bir tayfa ölebilir (yeniden kiralama ayrı sayılır)
				var k := 40.0 + 15.0 * sv
				altin = maxf(0.0, altin - k)
				gider.kayip += k
				if kadro.size() > 2 and rng.randf() < 0.35:
					kadro.remove_at(rng.randi() % kadro.size())
			# seviye: her 12 zaferde kaptan +1 saldırı/savunma (G20 seviye başı +1)
			if kazan > 0 and kazan % 12 == 0 and dk % 4 == 0:
				kp.saldiri = float(kp.saldiri) + 1.0
				kp.savunma = float(kp.savunma) + 1.0
		if dk % 20 == 0:
			var kar := float(Dukkan.gemi_ambar(g) * 4) * 10.0 * rng.randf_range(0.7, 1.2)
			altin += kar
			gelir.ticaret += kar
		if dk % 10 == 0:
			var hz := rng.randf_range(20.0, 80.0) * (1.0 + 0.15 * float(SINIF_SIRA.find(str(g.sinif))))
			altin += hz
			gelir.hazine += hz
		en_cok_altin = maxf(en_cok_altin, altin)
		if dk % 15 == 0:
			altin = _alisveris(altin, kp, kadro, g, rng, gider, dongu, tur_sayaci)
			tur_sayaci += 1
		if dk % 60 == 0 and int(dk / 60.0) in [1, 2, 5, 10, 20]:
			var top_gelir := 0.0
			for v in gelir.values():
				top_gelir += v
			ozet[int(dk / 60.0)] = {"altin": int(altin), "gelir": int(top_gelir), "maas": int(gider.maas + gider.yiyecek),
				"alim": int(gider.alim), "kayip": int(gider.kayip), "sinif": str(g.sinif), "kadro": kadro.size(),
				"guc": snappedf(_guc(kp, kadro, g) / p0, 0.01), "zafer": "%d/%d" % [kazan, savas],
				"maas_payi": snappedf((gider.maas + gider.yiyecek) / maxf(1.0, top_gelir), 0.01),
				"gelir_kalem": {"savas": int(gelir.savas), "yagma": int(gelir.yagma), "ticaret": int(gelir.ticaret), "hazine": int(gelir.hazine)},
				"en_cok_altin": int(en_cok_altin)}
	return ozet


## Liman alışverişi (oyuncu politikası). Gerçek Dukkan kuralları ve fiyatları.
static func _alisveris(altin: float, kp: Dictionary, kadro: Array, g: Dictionary, rng: RandomNumberGenerator, gider: Dictionary, dongu: Array, tur: int) -> float:
	var yedek := 120.0
	# 1) gemi sınıfı
	var ss := Dukkan.sonraki_sinif(str(g.sinif))
	if not ss.is_empty() and altin - float(ss.fiyat) >= yedek:
		altin -= float(ss.fiyat)
		gider.alim += float(ss.fiyat)
		Dukkan.uygula("sinif", "", g)
	# 2) tayfa: önce ön saf dolsun, sonra kapasitenin yarısına kadar yedek
	var on := Rpg.on_saf_kapasitesi(str(g.sinif))
	var hedef := on + int((Dukkan.gemi_kadro(g) - on) * 0.5)
	var dn := tur
	while kadro.size() < hedef:
		var sinif: String = dongu[dn % dongu.size()] if kadro.size() < on else "tayfa"
		dn += 1
		var f := float(Dukkan.KIRALAMA.get(sinif, 60))
		if altin - f < yedek:
			break
		altin -= f
		gider.alim += f
		kadro.append(Dukkan.yeni_uye(sinif, rng, "", false))
	# Birikim: ön saf doluysa bir sonraki gemi sınıfı için kesenin bir kısmı saklanır (gerçek oyuncu da biriktirir)
	ss = Dukkan.sonraki_sinif(str(g.sinif))
	if not ss.is_empty() and kadro.size() >= on:
		yedek = 120.0 + 0.6 * float(ss.fiyat)
	# 3) en ucuz güç artışı (yükseltme, kaptanın ya da ön saftaki bir tayfanın eşyası), en çok 3 alım
	for i in 3:
		var en := {}
		var en_f := INF
		for y in Dukkan.gemi_verisi().get("yukseltmeler", []):
			if Dukkan.engel("yukseltme", str(y.id), g) != "":
				continue
			var f := float(Dukkan.fiyat("yukseltme", str(y.id), g))
			if f > 0.0 and f < en_f:
				en_f = f
				en = {"tur": "yukseltme", "id": str(y.id)}
		var sv: Dictionary = kp.get("kusanilan", {})
		for es in Dukkan.esyalar():
			var simdi := Dukkan.esya(str(sv.get(str(es.yuva), "")))
			if int(es.seviye) != int(simdi.get("seviye", 0)) + 1:
				continue
			var f := float(es.fiyat)
			if f > 0.0 and f < en_f:
				en_f = f
				en = {"tur": "esya", "id": str(es.id)}
		var kime: Dictionary = kp
		for u in kadro.slice(0, Rpg.on_saf_kapasitesi(str(g.sinif))):
			var uk: Dictionary = u.get("kusanilan", {})
			for es in Dukkan.esyalar(["silah", "zirh"]):
				var simdi := Dukkan.esya(str(uk.get(str(es.yuva), "")))
				if int(es.seviye) != int(simdi.get("seviye", 0)) + 1 or int(es.seviye) > 3:
					continue
				var f := float(es.fiyat)
				if f > 0.0 and f < en_f:
					en_f = f
					en = {"tur": "esya", "id": str(es.id)}
					kime = u
		if en.is_empty() or altin - en_f < yedek:
			break
		altin -= en_f
		gider.alim += en_f
		Dukkan.uygula(str(en.tur), str(en.id), g, kime if en.tur == "esya" else {})
	return altin


static func tablo_yaz(ad: String, o: Dictionary) -> void:
	for s in o:
		var x: Dictionary = o[s]
		print("TEST G21(b) %s %2d. saat: altın %d · toplam gelir %d (savaş %d, yağma %d, ticaret %d, hazine %d) · maaş+yiyecek %d (%%%d) · alım %d · kayıp %d · %s, %d tayfa · güç ×%.2f · zafer %s" % [
			ad, int(s), int(x.altin), int(x.gelir), int(x.gelir_kalem.savas), int(x.gelir_kalem.yagma), int(x.gelir_kalem.ticaret), int(x.gelir_kalem.hazine),
			int(x.maas), int(round(float(x.maas_payi) * 100.0)), int(x.alim), int(x.kayip), str(x.sinif), int(x.kadro), float(x.guc), str(x.zafer)])


static func calistir(o: Node) -> void:
	# --- G21(b) ekonomi: eski maaş (2/gün tamsayı) ile güncel ekonomi.json karşılaştırması ---
	var e: Dictionary = Rpg.veri("ekonomi")
	var maas := float(e.get("maas", {}).get("kisi_basina_gun", 2))
	var yiyecek := float(e.get("maas", {}).get("yiyecek_kisi_gun", 0.0))
	var eski := ekonomi_sim(2.0, 0.0)
	tablo_yaz("ESKİ (2/gün)", eski)
	for m in [0.5, 0.8, 1.0, 1.2]:
		var r := ekonomi_sim(m, 0.2)
		print("TEST G21(b) tarama maaş %.1f+0.2: 1.s %s %d altın · 5.s %s · 10.s %s · 20.s %s altın %d gelir %d maaş payı %%%d" % [m, r[1].sinif, r[1].altin, r[5].sinif, r[10].sinif, r[20].sinif, r[20].altin, r[20].gelir, int(r[20].maas_payi * 100)])
	var yeni := ekonomi_sim(maas, yiyecek)
	tablo_yaz("GÜNCEL (%.2f+%.2f)" % [maas, yiyecek], yeni)
	var s1: Dictionary = yeni[1]
	var s5: Dictionary = yeni[5]
	var s20: Dictionary = yeni[20]
	o._hata(SINIF_SIRA.find(str(s5.sinif)) >= 2, "G21b 5. saatte en az brigantin")
	o._hata(str(s20.sinif) == "kalyon", "G21b 20. saatte kalyon")
	o._hata(SINIF_SIRA.find(str(s1.sinif)) <= 2, "G21b ilk saatte kalyon yok")
	o._hata(float(s20.maas_payi) >= 0.12 and float(s20.maas_payi) <= 0.45, "G21b maaş+yiyecek gelirin %12-45'i")
	o._hata(int(s20.altin) < int(s20.gelir) / 4, "G21b enflasyon yok: 20. saatte eldeki altın toplam gelirin < 1/4'ü")
	# Çok tohumla sağlamlık
	var kalyon_saat: Array = []
	for t in 6:
		var r := ekonomi_sim(maas, yiyecek, 20, 100 + t)
		var ks := 99
		for s in [1, 2, 5, 10, 20]:
			if str(r[s].sinif) == "kalyon":
				ks = s
				break
		kalyon_saat.append(ks)
	print("TEST G21(b) kalyona ulaşma saati (6 tohum): %s" % str(kalyon_saat))

	# --- G15+G16 bağlantısı: yerleşim adaları kasabalı mı, tembel kasaba kurulup NPC'li mi ---
	var kasabali := 0
	var yerlesim := 0
	var npc_top := 0
	var npc_min := 999
	var npc_max := 0
	for a in o.deniz.adalar:
		if a.get("yerlesim", false):
			yerlesim += 1
		if a.kasaba != null:
			kasabali += 1
			var n: int = (a.kasaba.get("npcler", []) as Array).size() + int(a.kasaba.get("npc_hedef", 0))
			npc_top += n
	print("TEST G15+G16 bağlantı: yerleşim adası %d, karaya çıkılabilen kasaba %d" % [yerlesim, kasabali])
	o._hata(kasabali >= 25, "G15+G16 en az 25 kasabalı ada")
	# Bir üretilmiş kasabayı tembel kurdur: gemiyi yanına ışınla
	var hedef_i := -1
	for i in o.kasaba_adalari.size():
		if o.kasaba_adalari[i].get("tembel", false):
			hedef_i = i
			break
	o._hata(hedef_i >= 0, "G15+G16 tembel kasaba var")
	if hedef_i >= 0:
		var ada: Dictionary = o.kasaba_adalari[hedef_i]
		var eski_p: Vector2 = o.gemi.position
		o.gemi.position = (ada.iskele as Vector2) + Vector2(300, 40)
		o.tembel_kasabalar_guncelle()
		var kurulan: Node2D = o._tembel_kasaba.get(hedef_i)
		o._hata(kurulan != null, "G15+G16 tembel kasaba kuruldu")
		if kurulan != null:
			var halk := 0
			if "halk" in kurulan:
				halk = (kurulan.halk as Array).size()
			var adli: int = (ada.kasaba.npcler as Array).size()
			npc_min = adli + halk
			print("TEST G15+G16 tembel kasaba: '%s' (%s/%s) adlı %d + halk %d · tema %s" % [str(ada.ad), str(ada.tur), str(ada.bolge), adli, halk, str(ada.kasaba.get("tema", ""))])
			o._hata(adli + halk >= 6, "G16 üretilmiş kasabada en az 6 kişi")
			# G18 + G13: AI korsan bu kasabanın satıcılarından alır
			var k: Dictionary = o.sim.liste[0]
			k.altin = 5000
			var once := int(k.altin)
			var alinan: Array = o.ai_kasaba_alisverisi(k, hedef_i, ["silah", "zirh", "murettebat", "yelken"])
			print("TEST G18+G13 AI korsan kasabada alışveriş: %d alım %s, harcanan %d" % [alinan.size(), str(alinan), once - int(k.altin)])
			o._hata(alinan.size() >= 1 and int(k.altin) < once, "G18 AI korsan satıcıdan aldı")
		o.gemi.position = eski_p + Vector2(0, 0)
		o.gemi.position = Vector2(30000, 30000).clamp(Vector2.ZERO, o.DUNYA)
		o.tembel_kasabalar_guncelle()
		o._hata(not o._tembel_kasaba.has(hedef_i), "G15 uzaklaşınca tembel kasaba silindi")
		o.gemi.position = eski_p
		o.tembel_kasabalar_guncelle()
