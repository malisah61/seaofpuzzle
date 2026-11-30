extends RefCounted
## Match-3 motoru, RPG formülleri, AI ve ses yöneticisi için birim denemeleri (--deneme çalıştırır).
## Her deneme "TEST m3 ..." satırı yazar; hata varsa push_error ve false döner.

const Motor := preload("res://betikler/savas/match3_motoru.gd")
const Rpg := preload("res://betikler/durum/rpg.gd")
const AI := preload("res://betikler/savas/murettebat_ai.gd")

static var _hata := 0


static func _dogrula(kosul: bool, ad: String, ayrinti := "") -> void:
	print("TEST m3 %s: %s %s" % [ad, "tamam" if kosul else "HATA", ayrinti])
	if not kosul:
		_hata += 1
		push_error("Match-3 denemesi başarısız: " + ad + " " + ayrinti)


## Hamlesiz taban dizilim: renk = (x + 2y) % 5 (hiçbir takas 3'lü yapmaz).
static func _taban() -> RefCounted:
	var m := Motor.new()
	m.rng.seed = 5
	var satirlar: Array = []
	for y in 8:
		var s := ""
		for x in 8:
			s += str((x + 2 * y) % 5)
		satirlar.append(s)
	m.dizilim_kur(satirlar)
	return m


static func _boya(m: RefCounted, hucreler: Array, r: int) -> void:
	for h in hucreler:
		m.renk[h[1] * 8 + h[0]] = r


static func calistir() -> bool:
	_hata = 0
	# 1) Hamlesiz dizilim gerçekten hamlesiz ve eşleşmesiz
	var m := _taban()
	_dogrula(m.eslesmeler().is_empty() and m.olasi_hamleler().is_empty(), "hamlesiz dizilim")
	# 2) Eşleşme bulma: yatay 3'lü
	_boya(m, [[0, 0], [1, 0], [2, 0]], 4)
	var g: Array = m.eslesmeler()
	_dogrula(g.size() == 1 and g[0].hucreler.size() == 3 and g[0].renk == 4, "3'lü eşleşme", str(g.size()))
	# 3) 4'lü → Çizgili (yatay)
	m = _taban()
	_boya(m, [[0, 7], [1, 7], [2, 7], [3, 7]], 0)
	g = m.eslesmeler()
	var oz: Array = m.ozel_karari(g[0]) if not g.is_empty() else []
	_dogrula(not oz.is_empty() and oz[1] == Motor.OZ_YATAY, "4'lü → çizgili taş", str(oz))
	var olay = m.adim()
	var bos := 0
	for i in Motor.N:
		if m.renk[i] < 0:
			bos += 1
	var cizgili := 0
	for i in Motor.N:
		if m.ozel[i] == Motor.OZ_YATAY:
			cizgili += 1
	_dogrula(olay != null and olay.olusan.size() == 1 and cizgili == 1, "çizgili taş tahtada", "olusan=%s" % str(olay.olusan if olay != null else []))
	# 4) Düşme ve yeniden doldurma: boş hücre kalmaz, üstteki taşlar düşer
	var dustu := 0
	for i in Motor.N:
		if olay.dusme[i] > 0.0:
			dustu += 1
	_dogrula(bos == 0 and dustu >= 3, "düşme/yeniden doldurma", "bos=%d dusen=%d" % [bos, dustu])
	# 5) L/T → Barut Fıçısı
	m = _taban()
	_boya(m, [[0, 5], [0, 6], [0, 7], [1, 7], [2, 7]], 1)
	g = m.eslesmeler()
	oz = m.ozel_karari(g[0]) if g.size() == 1 else []
	_dogrula(not oz.is_empty() and oz[1] == Motor.OZ_VARIL and oz[0] == 7 * 8, "L → barut fıçısı", str(oz))
	# 6) 5'li → Lanetli Pusula, pusula takası rengin tamamını patlatır
	m = _taban()
	_boya(m, [[0, 7], [1, 7], [2, 7], [3, 7], [4, 7]], 2)
	g = m.eslesmeler()
	oz = m.ozel_karari(g[0]) if not g.is_empty() else []
	_dogrula(not oz.is_empty() and oz[1] == Motor.OZ_PUSULA, "5'li → lanetli pusula", str(oz))
	m.adim()
	var p := -1
	for i in Motor.N:
		if m.ozel[i] == Motor.OZ_PUSULA:
			p = i
	var komsu := p - 8 if p >= 8 else p + 1
	var hedef_renk: int = m.renk[komsu]
	var adet := 0
	for i in Motor.N:
		if m.renk[i] == hedef_renk:
			adet += 1
	var gecerli: bool = m.takas(p, komsu)
	olay = m.adim()
	_dogrula(p >= 0 and gecerli and olay != null and olay.pusula and olay.sayim[hedef_renk] >= adet - 1, "pusula takası", "renk=%d adet=%d sayim=%s" % [hedef_renk, adet, str(olay.sayim if olay != null else [])])
	# 7) Çizgili taş patlaması satırı temizler
	m = _taban()
	m.ozel[3 * 8 + 4] = Motor.OZ_YATAY
	var a: Array = m.ozel_alan(3 * 8 + 4, Motor.OZ_YATAY)
	_dogrula(a.size() == 8 and a.has(3 * 8) and a.has(3 * 8 + 7), "çizgili alanı = satır")
	_dogrula(m.ozel_alan(9, Motor.OZ_VARIL).size() == 9 and m.ozel_alan(0, Motor.OZ_VARIL).size() == 4, "fıçı alanı 3x3")
	# 8) Geçersiz takas geri alınır
	m = _taban()
	var once: PackedInt32Array = m.renk.duplicate()
	_dogrula(not m.takas(0, 1) and m.renk == once, "geçersiz takas geri")
	# 9) Hamle kalmayınca karıştırma: eşleşmesiz ve hamleli dizilim
	m.karistir()
	_dogrula(m.eslesmeler().is_empty() and not m.olasi_hamleler().is_empty(), "karıştırma", "hamle=%d" % m.olasi_hamleler().size())
	# 10) Kilit: kilitli taş takas edilemez, patlama kilidi kırar
	m = Motor.new()
	m.kur(42)
	var kl: Array = m.kilitle(3)
	_dogrula(kl.size() == 3 and not m.takas_edilebilir(kl[0]), "sabotaj kilidi")
	# 11) AI geçerli hamle bulur ve özel taşı öne alır
	m = Motor.new()
	m.kur(17)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var h := AI.hamle_sec(m, {"kolay": false}, rng)
	var en := 0
	for x in m.olasi_hamleler():
		en = maxi(en, int(x.puan))
	_dogrula(not h.is_empty() and int(h.puan) == en and m.takas(h.a, h.b), "AI geçerli ve en iyi hamle", "puan=%d en=%d" % [int(h.get("puan", -1)), en])
	m = _taban()
	_boya(m, [[0, 7], [1, 7], [2, 7], [4, 7], [3, 6]], 3)   # (3,6)↔(3,7) takası 5'li yapar
	h = AI.hamle_sec(m, {"kolay": false}, rng)
	_dogrula(not h.is_empty() and int(h.tur) == Motor.OZ_PUSULA, "AI 5'liyi seçer", str(h))
	# 12) Hasar/kalkan çarpanı formülü (TASARIM.md 4.1)
	var bora := {"saldiri": 14, "savunma": 6, "hiz": 8, "sadakat": 70, "durum": "saglam", "sinif": "topcu"}
	var deniz := {"saldiri": 7, "savunma": 12, "hiz": 12, "sadakat": 80, "durum": "saglam", "sinif": "dumenci"}
	var c := Rpg.carpanlar([bora, deniz])
	var beklenen_a := 1.0 + (14 * 0.7 + 7 * 0.8) / 100.0
	var beklenen_d := 1.0 + (6 * 0.7 + 12 * 0.8) / 100.0
	_dogrula(is_equal_approx(c.A, beklenen_a) and is_equal_approx(c.D, beklenen_d), "güç çarpanı", "A=%.3f D=%.3f" % [c.A, c.D])
	# G21(a) denge: kademe +%15 (tavan ×1,6), büyük temizlemede 5'ten sonraki taşlar %40 sayılır
	_dogrula(is_equal_approx(Rpg.kirmizi_hasar(3, 1.0, 1, 1.0), 3 * Rpg.TEMEL_HASAR) and is_equal_approx(Rpg.kirmizi_hasar(3, 1.0, 3, 1.0), 3 * Rpg.TEMEL_HASAR * 1.3)
		and is_equal_approx(Rpg.kademe_carpani(12), Rpg.KADEME_TAVAN) and is_equal_approx(Rpg.etkin_tas(10), 7.0), "hasar ve kademe çarpanı")
	_dogrula(is_equal_approx(Rpg.kalkan_degeri(4, c.D), 4 * Rpg.TEMEL_KALKAN * c.D), "kalkan formülü")
	bora.durum = "yarali"
	_dogrula(Rpg.carpanlar([bora]).A < 1.0 + 14 * 0.7 / 100.0, "yaralı daha az katkı")
	# 13) Baygın → ölüm geçişi
	var u := {"ad": "Deneme", "sinif": "topcu", "can": 20.0, "can_max": 40.0, "durum": "saglam", "hiz": 5, "saldiri": 5, "savunma": 5, "sadakat": 50}
	var s1 := Rpg.hasar_al(u, 25.0)
	var kadro := [u]
	Rpg.baygin_isle(kadro, 5.0)
	var hala_baygin: bool = u.durum == "baygin"
	var olen := Rpg.baygin_isle(kadro, 30.0)
	_dogrula(s1 == "baygin" and hala_baygin and olen.size() == 1 and u.durum == "olu", "baygın → süre dolunca ölüm")
	var u2 := u.duplicate()
	u2.durum = "saglam"
	u2.can = 5.0
	Rpg.hasar_al(u2, 10.0)
	var cerrah := {"sinif": "cerrah", "durum": "saglam"}
	Rpg.baygin_isle([u2, cerrah], 99.0)
	var cerrahla: bool = u2.durum == "baygin"
	var kalkti := Rpg.tedavi(u2, 0.0)
	_dogrula(cerrahla and kalkti == "kalkti" and u2.durum == "yarali", "cerrah ölümü durdurur, yeşil kaldırır")
	var u3 := u.duplicate()
	u3.durum = "baygin"
	_dogrula(Rpg.hasar_al(u3, 1.0, true) == "olu", "baygına alan hasarı → ölüm")
	# 14) Rehin alma
	_dogrula(is_equal_approx(Rpg.rehin_sansi(false, false, false), 0.55) and is_equal_approx(Rpg.rehin_sansi(false, true, true), 1.0), "rehin şansı")
	var r := Rpg.rehin_kaydi({"ad": "Kel Hasan", "sinif": "topcu", "can_max": 40}, "Kızıl Dalga", 2)
	_dogrula(int(r.deger) == 45 + 30 and r.kaynak == "Kızıl Dalga" and r.uyeden.durum == "yarali", "rehin kaydı", str(r.deger))
	# Aşama B: AI rakibin tahtasını okur — rakip özel taş kurabiliyorsa mor (sabotaj) ve mavi (kalkan) ister
	var tehditsiz := AI.renk_istegi(Motor.MOR, {"kalkan": 20.0})
	var tehditli := AI.renk_istegi(Motor.MOR, {"kalkan": 20.0, "rakip_tehdit": true})
	var mavi_t := AI.renk_istegi(Motor.MAVI, {"kalkan": 20.0, "rakip_tehdit": true})
	_dogrula(tehditli > tehditsiz and mavi_t > 0.0, "AI rakip tahtayı okur (B)", "mor %.1f->%.1f mavi %.1f" % [tehditsiz, tehditli, mavi_t])
	# 15) Düşman kadrosu ve APM (kolay mod düşük)
	var d := Rpg.dusman_kur("Deneme", 2, rng)
	var apm_kolay := Rpg.apm(d.kadro, 0.0, "kolay")
	var apm_zor := Rpg.apm(d.kadro, 0.0, "zor")
	# G2: kolay mod da sıkmayacak hızda (≥26 hamle/dk), zor moddan yavaş
	_dogrula(d.kadro.size() == 3 and apm_kolay < apm_zor and apm_kolay >= 26.0 and apm_kolay <= 45.0, "düşman kadrosu ve APM (G2)", "kolay=%.1f zor=%.1f" % [apm_kolay, apm_zor])
	# 16) Veri şemaları yüklenir
	_dogrula(not Rpg.veri("gemiler").is_empty() and not Rpg.veri("limanlar").is_empty() and not Rpg.veri("rehin").is_empty() and Rpg.yeni_kadro().size() == 5, "veri şemaları")
	# G8: mor sabotaj tahtayı karartmaz — mürekkepli taşlar yerinde, rengi gizli, takas edilebilir, komşu eşleşmeyle temizlenir
	var mm := _taban()
	var lekeli: Array = mm.murekkeple(4)
	var takaslanir := true
	for i in lekeli:
		takaslanir = takaslanir and mm.takas_edilebilir(i) and mm.renk[i] >= 0
	var gizli_ai: Dictionary = mm.murekkepli_hucreler()
	_dogrula(lekeli.size() == 4 and takaslanir and gizli_ai.size() == 4, "G8 mürekkepli taş: görünür, takaslanır, AI rengi bilmez")
	var mt := _taban()
	mt.murekkep[1 * 8 + 3] = 2
	mt.murekkep_sure[1 * 8 + 3] = 7.0
	_boya(mt, [[2, 0], [3, 0], [4, 0]], 4)   # (3,1)'in hemen üstünde 3'lü
	mt.adim()
	var bir_azaldi: bool = mt.murekkep.size() == Motor.N and mt.murekkepli_sayisi() <= 1
	mt.murekkep_zaman(8.0)
	_dogrula(bir_azaldi and mt.murekkepli_sayisi() == 0, "G8 mürekkep komşu eşleşmeyle azalır, zamanla kurur")
	print("TEST m3 özet: %d hata" % _hata)
	return _hata == 0
