extends RefCounted
## G20 (karakter güçleri) + G21 (a, c, d) denge denemeleri ve simülasyonları.
## --deneme: yetenek etkileri, bekleme, ağaç, AI yetenek kullanımı + kısa AI-AI denge turu (hedef aralık denetimi).
## --denge: uzun simülasyonlar (500 strateji savaşı, güç oranı eğrisi, mürettebat sayısı) → TASARIM.md 14 (DENGE ANALİZİ) tabloları stdout'a.

const SavasBetik := preload("res://betikler/savas/savas_yoneticisi.gd")
const Motor := preload("res://betikler/savas/match3_motoru.gd")
const Rpg := preload("res://betikler/durum/rpg.gd")
const Yet := preload("res://betikler/savas/yetenekler.gd")
const YetenekAgaci := preload("res://betikler/savas/yetenek_agaci.gd")

const STRATEJILER := ["dengeli", "kirmizi", "savunma", "sabotaj", "iyilestirme"]
const STRATEJI_AD := {"dengeli": "Dengeli/özel taş", "kirmizi": "Kırmızı (saldırı)", "savunma": "Mavi (savunma)", "sabotaj": "Mor (sabotaj)", "iyilestirme": "Yeşil (iyileştirme)"}

static var hata := 0


static func _dogrula(kosul: bool, ad: String, ayrinti := "") -> void:
	print("TEST G20 %s: %s %s" % [ad, "tamam" if kosul else "HATA", ayrinti])
	if not kosul:
		hata += 1
		push_error("G20 denemesi başarısız: " + ad + " " + ayrinti)


# --- Taraf kurulumları -------------------------------------------------------------------------

## Oyuncunun başlangıç kaptanı + kadrosu (n kişi; 5'ten fazlası şablondan çoğaltılır). olcek: statları ve canı çarpar.
static func taraf(n := 5, olcek := 1.0, strateji := "dengeli", seviye := 1) -> Dictionary:
	var kp := Rpg.yeni_kaptan()
	kp.erase("ekipman")
	var sablon := Rpg.yeni_kadro()
	var kadro: Array = []
	for i in n:
		var u: Dictionary = (sablon[i % sablon.size()] as Dictionary).duplicate(true)
		u.id = "%s_%d" % [u.id, i]
		u.ad = "%s%d" % [u.ad, i]
		kadro.append(u)
	for u in [kp] + kadro:
		for s in ["saldiri", "savunma", "hiz"]:
			u[s] = float(u[s]) * olcek
		u.can_max = float(u.can_max) * olcek
		u.can = u.can_max
		if seviye > 1:
			Yet.ai_agac(u, seviye)
	var on := kadro.slice(0, Rpg.ON_SAF_MAX)
	var yedek := kadro.slice(Rpg.ON_SAF_MAX)
	return {"kaptan": kp, "kadro": on, "yedek": yedek, "ekipman": {"saldiri": 0.0, "savunma": 0.0, "kalkan": 0.0, "renk": {}}, "strateji": strateji}


## İki AI tarafı eş zamanlı Match-3 motoruyla (çizimsiz, hızlandırılmış zaman) savaştırır.
## Dönüş: {kazanan: "a"|"b"|"berabere", sure, a_hasar, b_hasar, a_yetenek, b_yetenek, kosullu, kosulsuz}
static func savas_sim(a: Dictionary, b: Dictionary, tohum: int, dt := 0.1, sinir := 300.0) -> Dictionary:
	var sv := SavasBetik.new()
	sv.test_modu = true
	sv.kur(null, {"ad": "B", "guc": 1}, a.kaptan, a.kadro, "bordalama", tohum)
	var o = sv.oyuncu
	var d = sv.dusman
	o.ai = true
	o.strateji = str(a.strateji)
	o.ekipman = a.ekipman
	o.yedek = a.get("yedek", [])
	o.kguc = Yet.kaptan_gucu_sec(a.kaptan)
	d.kaptan = b.kaptan
	d.kaptan.can = float(d.kaptan.can_max)
	d.kadro = b.kadro
	d.yedek = b.get("yedek", [])
	d.ekipman = b.ekipman
	d.kalkan = 0.0
	d.strateji = str(b.strateji)
	d.kguc = Yet.kaptan_gucu_sec(b.kaptan)
	d.moral = 1.0e9   # simetrik: teslim olma yok (oyuncu tarafının morali yok)
	for t in [o, d]:
		for u in t.kadro + t.yedek:
			u.enerji = 0.0
			u.bekleme = 0.0
			u.durum = "saglam"
			u.can = float(u.can_max)
		for i in Motor.N:
			t.ofs[i] = 0.0
	o.kaptan.can = float(o.kaptan.can_max)
	sv.guc_farki_kur()
	sv.asama = "savas"
	var z := 0.0
	while sv.asama == "savas" and z < sinir:
		sv._process(dt)
		z += dt
	var k := "berabere"
	if sv.asama == "son":
		k = "a" if sv.sonuc == "zafer" else "b"
	var r := {"kazanan": k, "sure": z, "a_hasar": o.hasar_toplam, "b_hasar": d.hasar_toplam,
		"a_yetenek": o.yetenek_say.duplicate(), "b_yetenek": d.yetenek_say.duplicate(), "kosullu": o.kosullu + d.kosullu, "kosulsuz": o.kosulsuz + d.kosulsuz,
		"a_ozel": o.ozel_sayisi, "b_ozel": d.ozel_sayisi, "a_max": o.en_buyuk, "b_max": d.en_buyuk, "a_kademe": o.kademe_max, "b_kademe": d.kademe_max, "a_hamle": o.hamle, "b_hamle": d.hamle}
	sv.free()
	return r


## Strateji matrisi: her sıralı çift (i, j) için n savaş. Dönüş: {oran[s], matris[s][t], sure_ort, sure_min, sure_max, sureler}
static func strateji_turu(n_cift: int, tohum0 := 1000) -> Dictionary:
	var kaz := {}
	var top := {}
	var mat := {}
	var sureler: Array = []
	var berabere := 0
	var tohum := tohum0
	for s in STRATEJILER:
		kaz[s] = 0
		top[s] = 0
		mat[s] = {}
		for t in STRATEJILER:
			mat[s][t] = [0, 0]
	for s in STRATEJILER:
		for t in STRATEJILER:
			for _k in n_cift:
				tohum += 1
				var r := savas_sim(taraf(5, 1.0, s), taraf(5, 1.0, t), tohum)
				sureler.append(r.sure)
				if r.kazanan == "berabere":
					berabere += 1
					continue
				var w: String = s if r.kazanan == "a" else t
				if s != t:
					kaz[w] += 1
					top[s] += 1
					top[t] += 1
					mat[s][t][0] += 1 if w == s else 0
					mat[s][t][1] += 1
					mat[t][s][0] += 1 if w == t else 0
					mat[t][s][1] += 1
	var oran := {}
	for s in STRATEJILER:
		oran[s] = float(kaz[s]) / maxf(1.0, float(top[s]))
	sureler.sort()
	var ort := 0.0
	for x in sureler:
		ort += x
	ort /= maxf(1.0, sureler.size())
	return {"oran": oran, "matris": mat, "sure_ort": ort, "sure_med": sureler[sureler.size() / 2] if not sureler.is_empty() else 0.0,
		"sure_min": sureler[0] if not sureler.is_empty() else 0.0, "sure_max": sureler[-1] if not sureler.is_empty() else 0.0,
		"savas": sureler.size(), "berabere": berabere}


## Güç oranı eğrisi: a tarafının statları ×olcek (b = 1.0). Dönüş: [[olcek, güç oranı, kazanma, ort. süre]]
static func guc_egrisi(olcekler: Array, n: int, tohum0 := 5000) -> Array:
	var sonuc: Array = []
	var tohum := tohum0
	for ol in olcekler:
		var kaz := 0
		var sure := 0.0
		var b0 := taraf(5, 1.0)
		var a0 := taraf(5, float(ol))
		var oran := Rpg.savas_gucu(a0.kaptan, a0.kadro) / Rpg.savas_gucu(b0.kaptan, b0.kadro)
		for k in n:
			tohum += 1
			# yön yanlılığını gidermek için yarısında taraflar yer değiştirir
			var ters := k % 2 == 1
			var r := savas_sim(taraf(5, 1.0) if ters else taraf(5, float(ol)), taraf(5, float(ol)) if ters else taraf(5, 1.0), tohum)
			if (r.kazanan == "a" and not ters) or (r.kazanan == "b" and ters):
				kaz += 1
			sure += r.sure
		sonuc.append([float(ol), oran, float(kaz) / n, sure / n])
	return sonuc


## Seviye farkı: a seviyesi sa, b seviyesi sb (yetenek ağacı puanları kendiliğinden dağıtılır).
static func seviye_egrisi(ciftler: Array, n: int, tohum0 := 7000) -> Array:
	var sonuc: Array = []
	var tohum := tohum0
	for c in ciftler:
		var kaz := 0
		for k in n:
			tohum += 1
			var ters := k % 2 == 1
			var ta := taraf(5, 1.0, "dengeli", int(c[0]))
			var tb := taraf(5, 1.0, "dengeli", int(c[1]))
			var r := savas_sim(tb if ters else ta, ta if ters else tb, tohum)
			if (r.kazanan == "a" and not ters) or (r.kazanan == "b" and ters):
				kaz += 1
		sonuc.append([int(c[0]), int(c[1]), float(kaz) / n])
	return sonuc


## Mürettebat sayısı: a tarafında N kişi (ön saf ≤ 6, gerisi yedek), b tarafında 5 kişi. Dönüş: [[N, güç, güç oranı, kazanma]]
static func murettebat_egrisi(sayilar: Array, n: int, tohum0 := 9000) -> Array:
	var sonuc: Array = []
	var tohum := tohum0
	var b0 := taraf(5)
	var gb := Rpg.savas_gucu(b0.kaptan, b0.kadro, {}, b0.yedek)
	for ns in sayilar:
		var a0 := taraf(int(ns))
		var ga := Rpg.savas_gucu(a0.kaptan, a0.kadro, {}, a0.yedek)
		var kaz := 0
		for k in n:
			tohum += 1
			var ters := k % 2 == 1
			var r := savas_sim(taraf(5) if ters else taraf(int(ns)), taraf(int(ns)) if ters else taraf(5), tohum)
			if (r.kazanan == "a" and not ters) or (r.kazanan == "b" and ters):
				kaz += 1
		sonuc.append([int(ns), ga, ga / gb, float(kaz) / n])
	return sonuc


# --- Raporlama --------------------------------------------------------------------------------

static func strateji_tablosu(st: Dictionary) -> String:
	var s := "| Strateji | Genel kazanma | " + " | ".join(STRATEJILER.map(func(x): return "vs " + str(STRATEJI_AD[x]).split(" ")[0])) + " |\n"
	s += "|---|---|" + "---|".repeat(STRATEJILER.size()) + "\n"
	for a in STRATEJILER:
		var satir := "| %s | %%%d |" % [STRATEJI_AD[a], int(round(float(st.oran[a]) * 100.0))]
		for b in STRATEJILER:
			var m: Array = st.matris[a][b]
			satir += " — |" if a == b else " %%%d |" % int(round(100.0 * float(m[0]) / maxf(1.0, float(m[1]))))
		s += satir + "\n"
	s += "\nSavaş: %d (berabere/süre sınırı %d) · süre ort %.0f sn, medyan %.0f, en kısa %.0f, en uzun %.0f\n" % [st.savas, st.berabere, st.sure_ort, st.sure_med, st.sure_min, st.sure_max]
	return s


# --- --deneme ---------------------------------------------------------------------------------

static func calistir(oyun: Node) -> bool:
	hata = 0
	var eski_zorluk := Rpg.zorluk
	Rpg.zorluk = "normal"
	_yetenek_etkileri()
	_agac_denemesi(oyun)
	_ai_yetenek()
	_kadro_kapasitesi(oyun)
	# Kısa denge turu: 5 strateji × 5 × 4 = 100 AI-AI savaşı
	var t0 := Time.get_ticks_msec()
	var st := strateji_turu(4, 333)
	var en_yuksek := 0.0
	var en_dusuk := 1.0
	for s in STRATEJILER:
		en_yuksek = maxf(en_yuksek, float(st.oran[s]))
		en_dusuk = minf(en_dusuk, float(st.oran[s]))
	print("TEST G21 denge (kısa, %d savaş, %.1f sn): oranlar %s · süre ort %.0f sn" % [st.savas, (Time.get_ticks_msec() - t0) / 1000.0,
		str(STRATEJILER.map(func(x): return "%s %%%d" % [x, int(round(float(st.oran[x]) * 100.0))])), st.sure_ort])
	# Kısa tur gürültülü: geniş aralık (uzun turda %40-60 hedefi --denge ile denetlenir)
	_dogrula(en_yuksek <= 0.70 and en_dusuk >= 0.30, "G21 strateji dengesi (kısa)", "en yüksek %.2f en düşük %.2f" % [en_yuksek, en_dusuk])
	_dogrula(st.sure_ort >= 55.0 and st.sure_ort <= 130.0, "G21 savaş süresi", "%.0f sn" % st.sure_ort)
	Rpg.zorluk = eski_zorluk
	return hata == 0


## Her sınıfın aktif yeteneği beklenen etkiyi yapar.
static func _yetenek_etkileri() -> void:
	var sv := _hazir_savas()
	var o = sv.oyuncu
	var d = sv.dusman
	var uye := func(sinif: String) -> Dictionary:
		for u in o.kadro:
			if u.sinif == sinif:
				return u
		return {}
	# Topçu: Gülle Yağmuru — rakipte 6 taş patlar, hasar verir
	var topcu: Dictionary = uye.call("topcu")
	topcu.enerji = 100.0
	var can0 := float(d.kaptan.can)
	d.kalkan = 0.0
	var ok: bool = sv.yetenek_kullan(o, topcu, false)
	var patlayan: int = d.solan.size()
	_dogrula(ok and patlayan == 6 and float(d.kaptan.can) < can0 and float(topcu.bekleme) > 0.0, "Topçu Gülle Yağmuru",
		"patlayan=%d hasar=%.0f bekleme=%.0f" % [patlayan, can0 - float(d.kaptan.can), float(topcu.bekleme)])
	# Bekleme: hemen tekrar kullanılamaz, bekleme sırasında enerji dolmaz
	topcu.enerji = 100.0
	_dogrula(not sv.yetenek_kullan(o, topcu, false), "bekleme süresi", "bekleme %.1f sn" % float(topcu.bekleme))
	topcu.enerji = 0.0
	sv._taraf_isle(o, d, 1.0)
	_dogrula(float(topcu.enerji) == 0.0 and float(topcu.bekleme) < float(Yet.uye_aktif(topcu).bekleme), "beklemede enerji dolmaz")
	# Cerrah: Acil Müdahale — baygınları kaldırır
	var cerrah: Dictionary = uye.call("cerrah")
	var b1: Dictionary = uye.call("kilic_ustasi")
	var b2: Dictionary = uye.call("casus")
	for b in [b1, b2]:
		Rpg.hasar_al(b, 9999.0)
	cerrah.enerji = 100.0
	sv.yetenek_kullan(o, cerrah, false)
	_dogrula(Rpg.ayakta(b1) and Rpg.ayakta(b2), "Cerrah Acil Müdahale", "%s %s can %.0f" % [b1.durum, b2.durum, float(b1.can)])
	# Casus: Sabotaj — rakibin 3 taşı kilitlenir
	var casus: Dictionary = uye.call("casus")
	casus.enerji = 100.0
	casus.bekleme = 0.0
	var kilit0 := _kilit_say(d.motor)
	sv.yetenek_kullan(o, casus, false)
	_dogrula(_kilit_say(d.motor) - kilit0 == 3, "Casus Sabotaj", "kilit +%d, mürekkep %d" % [_kilit_say(d.motor) - kilit0, d.motor.murekkepli_sayisi()])
	# Kılıç Ustası: Siper — 1 vuruşu tamamen bloklar
	var ku: Dictionary = uye.call("kilic_ustasi")
	ku.enerji = 100.0
	ku.bekleme = 0.0
	sv.yetenek_kullan(o, ku, false)
	o.kalkan = 0.0
	d.guc_carpan = 1.0
	var c1 := float(o.kaptan.can)
	sv._vur(d, o, 30.0, false)
	var c2 := float(o.kaptan.can)
	sv._vur(d, o, 30.0, false)
	var c3 := float(o.kaptan.can)
	_dogrula(c1 == c2 and c3 < c2, "Kılıç Ustası Siper", "1. vuruş %.0f→%.0f (blok), 2. vuruş →%.0f" % [c1, c2, c3])
	# Dümenci: Manevra — gelen hasar %30 azalır
	var dm: Dictionary = uye.call("dumenci")
	dm.enerji = 100.0
	sv.yetenek_kullan(o, dm, false)
	o.kalkan = 0.0
	for u in o.kadro:
		if u.sinif == "kilic_ustasi":
			u.durum = "baygin"   # kılıç ustası payı ölçümü bozmasın
	d.guc_carpan = 1.0
	sv.savas_suresi = 0.0
	var c4 := float(o.kaptan.can)
	sv._vur(d, o, 100.0, false)
	var alinan := c4 - float(o.kaptan.can)
	_dogrula(absf(alinan - 70.0) < 0.5 and o.manevra > 0.0, "Dümenci Manevra", "100 hasar → %.0f alındı" % alinan)
	# Kaptan Emri: kadroya enerji + %25 hasar
	o.kenerji = 100.0
	o.kbekleme = 0.0
	var e0 := float(uye.call("topcu").get("enerji", 0.0))
	var a0 := float(o.carpan().A)
	sv.kaptan_gucu_kullan(o)
	_dogrula(o.emir > 0.0 and absf(float(o.carpan().A) / a0 - 1.25) < 0.01, "Kaptan Emri", "A ×%.2f, emir %.0f sn, topçu enerjisi (beklemede) %.0f→%.0f" % [float(o.carpan().A) / a0, o.emir, e0, float(uye.call("topcu").get("enerji", 0.0))])
	# Diğer kaptan güçleri kişilikten
	_dogrula(Yet.kaptan_gucu_sec({}, "saldirgan") == "korsan_ofkesi" and Yet.kaptan_gucu_sec({}, "temkinli") == "demir_irade"
		and Yet.kaptan_gucu_sec({"guc": "sifali_el"}, "saldirgan") == "sifali_el", "kişilik → kaptan gücü")
	# Yedek: ön saftan biri düşünce yedek öne çıkar
	o.yedek = [{"id": "y1", "ad": "Yedekçi", "sinif": "tayfa", "saldiri": 7, "savunma": 6, "hiz": 8, "sadakat": 70, "can_max": 40.0, "can": 40.0, "durum": "saglam"}]
	var n0: int = o.kadro.size()
	for u in o.kadro:
		if Rpg.ayakta(u):
			sv._uye_hasar(o, u, 9999.0, false)
			break
	_dogrula(o.kadro.size() == n0 + 1 and o.yedekten == 1, "yedek öne çıkar", "kadro %d→%d" % [n0, o.kadro.size()])
	sv.free()


static func _kilit_say(m) -> int:
	var n := 0
	for i in Motor.N:
		n += m.kilit[i]
	return n


static func _hazir_savas() -> Control:
	var a := taraf(5)
	var sv := SavasBetik.new()
	sv.test_modu = true
	sv.kur(null, {"ad": "Deneme", "guc": 2}, a.kaptan, a.kadro, "bordalama", 42)
	sv.asama = "savas"
	sv.dusman.moral = 1.0e9
	return sv


## Yetenek ağacı: deneyim → seviye → puan → dal; stat ve aktif güç değişir; kayıt (JSON) gidiş-dönüş.
static func _agac_denemesi(oyun: Node) -> void:
	var u: Dictionary = Rpg.yeni_kadro()[0].duplicate(true)   # topçu
	var s0 := Rpg.stat(u, "saldiri")
	var atla := Yet.deneyim_ekle(u, Yet.savas_deneyimi("zafer", 3) * 3)   # 3 güçlü zafer
	var g0 := float(Yet.uye_aktif(u).guc)
	var harcandi := Yet.puan_harca(u, "ates_gucu") and Yet.puan_harca(u, "ates_gucu")
	var ucuncu := Yet.puan_harca(u, "ates_gucu")
	var s1 := Rpg.stat(u, "saldiri")
	var kayit = JSON.parse_string(JSON.stringify(u))
	Yet.agac_yenile(kayit)
	_dogrula(atla >= 2 and harcandi and is_equal_approx(s1, s0 + 2.0 + (int(u.seviye) - 1) * Rpg.SEVIYE_STAT) and Rpg.stat(kayit, "saldiri") == s1 and int(kayit.seviye) == int(u.seviye),
		"yetenek ağacı", "seviye %d (+%d), saldırı %.0f→%.0f, 3. kademe %s, aktif güç %.2f→%.2f, kalan puan %d" % [int(u.seviye), atla, s0, s1, str(ucuncu), g0, float(Yet.uye_aktif(u).guc), int(u.get("puan", 0))])
	_dogrula(not Yet.puan_harca({"sinif": "topcu", "puan": 0}, "ates_gucu"), "puansız harcanmaz")
	# Panel: kur + dokunarak harcama
	var p := YetenekAgaci.new()
	var k := Rpg.yeni_kaptan()
	k.puan = 1
	p.kur(k, [])
	var ok: bool = p.harca("onder")
	_dogrula(ok and int(k.agac.get("onder", 0)) == 1 and int(k.puan) == 0, "ağaç paneli harcama", p.son_mesaj)
	p.free()
	# Oyuncu kaydı: kaptan/kadro alanları kayda yazılır (oyun.kayit_sozlugu)
	if oyun != null and oyun.has_method("kayit_sozlugu"):
		oyun.kaptan().seviye = 3
		oyun.kaptan().agac = {"onder": 1}
		var d: Dictionary = oyun.kayit_sozlugu()
		var metin := JSON.stringify(d)
		_dogrula(metin.contains("\"agac\"") and metin.contains("\"onder\""), "ağaç kayda yazılır")
		oyun.kaptan().erase("agac")
		oyun.kaptan().seviye = 1


## AI yeteneklerini koşula göre kullanır (savaş sırasında sayılır) + koşul fonksiyonları.
static func _ai_yetenek() -> void:
	_dogrula(Yet.ai_kosul("cerrah", {"baygin": 1}) and not Yet.ai_kosul("cerrah", {"baygin": 0, "can_oran": 0.9}), "AI cerrah koşulu")
	_dogrula(Yet.ai_kosul("kilic_ustasi", {"rakip_tehdit": true}) and not Yet.ai_kosul("kilic_ustasi", {"can_oran": 0.9}), "AI siper koşulu")
	_dogrula(Yet.ai_kosul("casus", {"rakip_tehdit": true}) and not Yet.ai_kosul("casus", {}), "AI sabotaj koşulu")
	_dogrula(Yet.ai_kosul("topcu", {"rakip_kalkan": 0.0}) and not Yet.ai_kosul("topcu", {"rakip_kalkan": 30.0}), "AI gülle koşulu")
	_dogrula(Yet.ai_kullan("casus", {"tut": 7.0}), "AI tutma süresi dolunca kullanır")
	var top_k := 0
	var top_s := 0
	var top_y := {}
	for i in 6:
		var r := savas_sim(taraf(5), taraf(5), 4242 + i)
		top_k += int(r.kosullu)
		top_s += int(r.kosulsuz)
		for y in r.b_yetenek:
			top_y[y] = int(top_y.get(y, 0)) + int(r.b_yetenek[y])
	var oran := float(top_k) / maxf(1.0, float(top_k + top_s))
	print("TEST G20 AI yetenek kullanımı (6 savaş): koşullu %d, süre dolunca %d (koşullu %%%d) · düşman kullanımları %s" % [top_k, top_s, int(oran * 100.0), str(top_y)])
	_dogrula(top_k + top_s > 0 and oran >= 0.5 and top_y.size() >= 4, "AI yetenekleri akıllıca kullanır", "koşullu oran %.2f" % oran)


## G21(d): gemi sınıfına göre kapasite ve ön saf; savaş kadrosu en çok 6.
static func _kadro_kapasitesi(oyun: Node) -> void:
	var kap := {}
	for s in Rpg.veri("gemi_yukseltme").get("siniflar", []):
		kap[str(s.id)] = [int(s.kadro), Rpg.on_saf_kapasitesi(str(s.id))]
	_dogrula(kap.sandal[0] >= 2 and kap.sandal[0] <= 4 and kap.slup[0] >= 4 and kap.slup[0] <= 8 and kap.brigantin[0] >= 8 and kap.brigantin[0] <= 16
		and kap.kalyon[0] >= 16 and kap.kalyon[0] <= 30 and kap.kalyon[1] <= 6, "G21 kapasiteler", str(kap))
	# Azalan getiri: 30 kişi 6 kişiden en çok ~%40 güçlü (sınırsız artış yok)
	var g6 := taraf(6)
	var g30 := taraf(30)
	var o := Rpg.savas_gucu(g30.kaptan, g30.kadro, {}, g30.yedek) / Rpg.savas_gucu(g6.kaptan, g6.kadro, {}, g6.yedek)
	_dogrula(o > 1.05 and o < 1.45, "G21 mürettebat azalan getiri", "30 kişi / 6 kişi güç = %.2f" % o)
	if oyun != null and oyun.has_method("savas_kadrosu"):
		var kd: Array = oyun.kadro()
		var eski := kd.duplicate()
		var g: Dictionary = oyun.durum.gemi
		var sn: String = str(g.get("sinif", "slup"))
		g.sinif = "kalyon"
		for i in 12:
			var u: Dictionary = (Rpg.yeni_kadro()[i % 5] as Dictionary).duplicate(true)
			u.id = "ek%d" % i
			u.ad = "Ek%d" % i
			kd.append(u)
		var sk: Array = oyun.savas_kadrosu()
		var yd: Array = oyun.yedek_kadro()
		_dogrula(sk.size() == Rpg.ON_SAF_MAX and yd.size() == kd.size() - sk.size(), "savaş kadrosu ≤ 6, gerisi yedek", "%d ön saf + %d yedek" % [sk.size(), yd.size()])
		kd.clear()
		kd.append_array(eski)
		g.sinif = sn


# --- --denge: uzun simülasyonlar ---------------------------------------------------------------

static func denge(oyun: Node) -> void:
	var eski := Rpg.zorluk
	Rpg.zorluk = "normal"
	var t0 := Time.get_ticks_msec()
	if OS.get_cmdline_user_args().has("--seviye"):
		for r in seviye_egrisi([[3, 1], [5, 1], [5, 3], [10, 1]], 30):
			print("seviye %d vs %d: %%%d" % [r[0], r[1], int(round(r[2] * 100.0))])
		Rpg.zorluk = eski
		oyun.get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--kisa"):
		# hızlı ayar turu: 5×5×6 = 150 savaş
		var sk := strateji_turu(6, 2000)
		print(strateji_tablosu(sk))
		for r in guc_egrisi([0.8, 1.3, 2.0], 16):
			print("güç ×%.1f oran %.2f kazanma %%%d süre %.0f" % [r[0], r[1], int(round(r[2] * 100.0)), r[3]])
		Rpg.zorluk = eski
		oyun.get_tree().quit()
		return
	print("DENGE G21(a) strateji turu: 5×5 çift × 20 = 500 savaş")
	var st := strateji_turu(20, 1000)
	print(strateji_tablosu(st))
	print("DENGE süre: %.0f sn (%.1f dk gerçek)" % [st.sure_ort, (Time.get_ticks_msec() - t0) / 60000.0])
	print("DENGE G21(c) güç oranı → kazanma (40 savaş/nokta)")
	print("| Stat çarpanı | Güç oranı | Kazanma | Ort. süre |\n|---|---|---|---|")
	for r in guc_egrisi([0.7, 0.8, 0.9, 1.0, 1.1, 1.2, 1.3, 1.5, 2.0], 40):
		print("| ×%.1f | %.2f | %%%d | %.0f sn |" % [r[0], r[1], int(round(r[2] * 100.0)), r[3]])
	print("DENGE G21(c) seviye farkı (yetenek ağacı, 40 savaş/nokta)")
	print("| Seviye A | Seviye B | A kazanma |\n|---|---|---|")
	for r in seviye_egrisi([[1, 1], [3, 1], [5, 1], [5, 3], [8, 5], [10, 1]], 40):
		print("| %d | %d | %%%d |" % [r[0], r[1], int(round(r[2] * 100.0))])
	print("DENGE G21(d) mürettebat sayısı (karşı taraf 5 kişi, 30 savaş/nokta)")
	print("| Mürettebat | Ön saf + yedek | Güç | Güç oranı | Kazanma |\n|---|---|---|---|---|")
	for r in murettebat_egrisi([1, 2, 4, 6, 8, 12, 16, 24, 30], 30):
		print("| %d | %d + %d | %.0f | %.2f | %%%d |" % [r[0], mini(r[0], Rpg.ON_SAF_MAX), maxi(0, r[0] - Rpg.ON_SAF_MAX), r[1], r[2], int(round(r[3] * 100.0))])
	print("DENGE bitti: %.1f dk" % ((Time.get_ticks_msec() - t0) / 60000.0))
	Rpg.zorluk = eski
	oyun.get_tree().quit()


# --- Önizleme 65-68 ---------------------------------------------------------------------------

static func onizleme(oyun: Node, klasor: String) -> void:
	# 65: yetenek düğmeleri (kartlarda ikon + enerji halkası + bekleme sayacı, kaptan gücü büyük düğmesi)
	var hk: Dictionary = oyun.sim.liste[2]
	hk.batik = 0.0
	oyun.savas_baslat(hk, 65)
	await oyun._bekle(1.3)
	var sv = oyun.savas
	for i in 2:
		sv.bot_hamle()
		await oyun._bekle(0.45)
	var o = sv.oyuncu
	if o.kadro.size() >= 4:
		o.kadro[0].enerji = 100.0          # hazır (parlar, DOKUN!)
		o.kadro[1].enerji = 0.0
		o.kadro[1].bekleme = 6.0           # beklemede: sayaç
		o.kadro[2].enerji = 62.0           # dolmakta: halka
		o.kadro[3].enerji = 30.0
	o.kenerji = 100.0
	sv.dusman.kenerji = 55.0
	await oyun._bekle(0.15)
	await oyun._goruntu(klasor, "65_yetenek_dugmeleri")
	# 66: Gülle Yağmuru anı
	for u in o.kadro:
		if u.sinif == "topcu":
			u.bekleme = 0.0
			u.enerji = 100.0
			sv.yetenek_kullan(o, u, true)
	await oyun._bekle(0.12)
	await oyun._goruntu(klasor, "66_gulle_yagmuru")
	# 67: Siper + Manevra + Kaptan Emri etkisi (rozetler, SİPER! bloğu)
	for u in o.kadro:
		if u.sinif in ["kilic_ustasi", "dumenci"]:
			u.bekleme = 0.0
			u.enerji = 100.0
			sv.yetenek_kullan(o, u, true)
	sv.kaptan_gucu_kullan(o)
	sv._vur(sv.dusman, o, 25.0, false)
	await oyun._bekle(0.25)
	await oyun._goruntu(klasor, "67_siper_manevra")
	sv.kac()
	sv.devam()
	await oyun._bekle(0.3)
	# 68: yetenek ağacı paneli
	var kp: Dictionary = oyun.kaptan()
	Yet.deneyim_ekle(kp, 200)
	for u in oyun.kadro():
		Yet.deneyim_ekle(u, 180)
	Yet.puan_harca(kp, "onder")
	if not oyun.kadro().is_empty():
		Yet.puan_harca(oyun.kadro()[0], "ates_gucu")
	oyun.yetenek_agaci_ac()
	await oyun._bekle(0.3)
	var p: Control = oyun.arayuz.get_child(oyun.arayuz.get_child_count() - 1)
	if p.has_method("harca"):
		p.secili = 1
	await oyun._bekle(0.2)
	await oyun._goruntu(klasor, "68_yetenek_agaci")
	if p.has_signal("kapandi"):
		p.kapandi.emit()
		p.queue_free()
	await oyun._bekle(0.2)
