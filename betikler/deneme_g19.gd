extends RefCounted
## G19 (30 Kasım öğleden sonra geri bildirimi) — gemi içinde hareket denemeleri ve önizlemeleri (60-63).
## oyun.gd --deneme sonunda çağırır; başarısızlık oyun._hata ile push_error olur.

const GG := preload("res://betikler/gemi_gorunum.gd")
const Hareket := preload("res://betikler/gemi_ici_hareket.gd")


static func _hazirla(o: Node) -> void:
	if o.karada:
		o.gemiye_bin()
	o.ekranlari_kapat()
	# Deneme sırasında denizdeki korsan/canavar karşılaşması gemi içini kapatmasın
	o.korsanlar.etkin = false
	o.canavarlar.etkin = false
	o.altin = maxi(o.altin, 3000)
	for u in o.kadro():
		u.durum = "saglam"
		u.can = u.can_max
		u.erase("yedek")
		u.erase("gorev_yeri")
	var tur := ["topcu", "tayfa", "cerrah", "kilic_ustasi", "dumenci"]
	var i := 0
	while o.kadro().size() < 6 and i < 10:
		o.dukkan_al("murettebat", tur[i % tur.size()])
		i += 1
	o.gemi_ici_ac()


## Koşul doğru olana dek bekler (oyun zamanı). Geçen süreyi ya da -1 döndürür.
static func _bekle_kosul(o: Node, f: Callable, sure: float) -> float:
	var t := 0.0
	while t < sure:
		if f.call():
			return t
		await o._bekle(0.1)
		t += 0.1
	return -1.0


static func calistir(o: Node) -> void:
	Engine.time_scale = 4.0
	_hazirla(o)
	var gi: Control = o.gemi_ici
	await o._bekle(0.2)
	var h = gi.hareket
	var kp: Dictionary = gi._yerler["kaptan"]
	# 1) Yol bulma: kaptan kıçtan pruvaya; direk/top/sandık içinden geçmez
	var bas: Vector2 = kp.uv
	var hedef := Vector2(gi._L * 0.78, 0)
	var yol: PackedVector2Array = h.yol(0, bas, hedef)
	var uzun := Hareket.uzunluk(bas, yol)
	var engelden: bool = h.engelden_geciyor_mu(0, bas, yol)
	var hep_gecilir := true
	for q in yol:
		if not h.gecilir(0, q):
			hep_gecilir = false
	# Ulaşılamaz hedef: direğin tam ortası → en yakın boş hücre; gemi dışı → güvertede kalır
	var direk := Vector2(gi._direk_u(0), 0)
	var y2: PackedVector2Array = h.yol(0, bas, direk)
	var son2: Vector2 = y2[y2.size() - 1] if y2.size() > 0 else bas
	var y3: PackedVector2Array = h.yol(0, bas, Vector2(gi._L * 0.5, gi._W * 1.5))
	var son3: Vector2 = y3[y3.size() - 1] if y3.size() > 0 else bas
	var dis_ok: bool = absf(son3.y) <= gi._yari(son3.x) and h.gecilir(0, son3)
	var izgara: Vector2i = Vector2i(h.sutun, h.satir)
	print("TEST G19 yol: ızgara %dx%d, kıç→pruva %d nokta %.0f birim (düz %.0f) engelden=%s hep_geçilir=%s · direk hedefi→ %.0f birim yanında · gemi dışı hedef→ güvertede=%s" % [
		izgara.x, izgara.y, yol.size(), uzun, bas.distance_to(hedef), str(engelden), str(hep_gecilir), son2.distance_to(direk), str(dis_ok)])
	o._hata(yol.size() > 3 and not engelden and hep_gecilir and h.gecilir(0, son2) and son2.distance_to(direk) < 60.0 and dis_ok, "G19 yol bulma")
	# Dokunma: güverteye dokun → kaptan yürür (ekran → gemi koordinatı dönüşümü)
	var hedef_e: Vector2 = gi.iso(gi._L * 0.6, gi._W * 0.15)
	gi.dokun(hedef_e)
	var donusum: float = gi.ekrandan_uv(hedef_e).distance_to(Vector2(gi._L * 0.6, gi._W * 0.15))
	var yuruyor: bool = kp.yol.size() > 0
	var vardi_t: float = await _bekle_kosul(o, func(): return kp.yol.is_empty(), 20.0)
	print("TEST G19 dokun-yürü: dönüşüm hatası %.2f · yürüyor=%s · %.1f sn'de vardı, hedefe %.0f birim" % [donusum, str(yuruyor), vardi_t, (kp.uv as Vector2).distance_to(Vector2(gi._L * 0.6, gi._W * 0.15))])
	o._hata(donusum < 0.5 and yuruyor and vardi_t >= 0.0 and (kp.uv as Vector2).distance_to(Vector2(gi._L * 0.6, gi._W * 0.15)) < 25.0, "G19 dokun-yürü")
	# 2) Kat değiştirme: kaptan merdivene yürür, alt kata iner; görünüm izler; sonra geri çıkar
	gi.kata_git()
	var in_t: float = await _bekle_kosul(o, func(): return gi.kat == 1 and int(kp.kat) == 1 and kp.yol.is_empty(), 25.0)
	var alt_ok: bool = gi.kat == 1 and int(kp.kat) == 1
	gi.kata_git()
	var cik_t: float = await _bekle_kosul(o, func(): return gi.kat == 0 and int(kp.kat) == 0 and kp.yol.is_empty(), 25.0)
	print("TEST G19 kat: indi=%s (%.1f sn) çıktı=%s (%.1f sn)" % [str(alt_ok), in_t, str(gi.kat == 0), cik_t])
	o._hata(alt_ok and in_t >= 0.0 and cik_t >= 0.0 and gi.kat == 0, "G19 kat değiştirme")
	# 3) Tayfaya dokun → konuşma balonu → görev yerine gönder (nöbet = pruva) → yürür ve varır
	var c := ""
	for id in gi._yerler:
		var y: Dictionary = gi._yerler[id]
		if id != "kaptan" and not y.sabit and int(y.kat) == 0 and not y.yukari:
			c = id
			break
	var cy: Dictionary = gi._yerler[c]
	gi.dokun(gi._ekran(cy) - Vector2(0, 30))
	var secildi: bool = gi._secili == c and gi._replik != ""
	var replik: String = gi._replik
	gi._menu = "gorev"
	gi.gorev_ver(c, "nobet")
	var gy: String = str(gi._uye(c).get("gorev_yeri", ""))
	var ist: String = GG.istasyonlar(o.kadro()).get(c, "")
	var gorev_t: float = await _bekle_kosul(o, func(): return float(cy.varis) >= 0.0 and cy.yol.is_empty() and int(cy.kat) == int(cy.hedef_kat), 25.0)
	var uzak: float = (cy.uv as Vector2).distance_to(cy.hedef_uv)
	print("TEST G19 konuşma/görev: %s seçildi=%s replik='%s' görev_yeri=%s istasyon=%s %.1f sn'de vardı (hedefe %.0f)" % [str(gi._uye(c).ad), str(secildi), replik, gy, ist, gorev_t, uzak])
	o._hata(secildi and gy == "nobet" and ist == "pruva" and gi.istasyon(c) == "pruva" and gorev_t >= 0.0 and uzak < 30.0, "G19 görev yerine gönderme")
	gi._uye(c).erase("gorev_yeri")
	cy.emir = 0.0
	# 4) Rutin: öğle yemeği vakti → kazana (alt kat); gece → hamaklara
	gi.saat = 12.2
	gi._rutin_sayac = 0.0
	var yemekte := func():
		for id in gi._yerler:
			var y: Dictionary = gi._yerler[id]
			if y.etkinlik == "yemek" and int(y.kat) == 1 and y.yol.is_empty() and float(y.varis) >= 0.0:
				return true
		return false
	var yemek_t: float = await _bekle_kosul(o, yemekte, 30.0)
	var yiyen := 0
	for y in gi._yerler.values():
		if y.etkinlik == "yemek":
			yiyen += 1
	gi.saat = 2.0
	gi._rutin_sayac = 0.0
	var uyudu := func():
		for id in gi._yerler:
			var y: Dictionary = gi._yerler[id]
			if id != "kaptan" and not y.sabit and not (y.etkinlik == "uyku" and int(y.kat) == 1 and y.yol.is_empty()):
				return false
		return true
	var uyku_t: float = await _bekle_kosul(o, uyudu, 40.0)
	print("TEST G19 rutin: 12:12'de %d kişi yemekte, ilk varış %.1f sn · gece herkes hamakta %.1f sn" % [yiyen, yemek_t, uyku_t])
	o._hata(yiyen > 0 and yemek_t >= 0.0 and uyku_t >= 0.0, "G19 rutin")
	# 5) Savaş alarmı: uyuyan savaş kadrosu görev yerlerine koşar (alt kattan merdivenle yukarı)
	gi.alarm()
	var kadro_n: int = gi.savas_listesi().size()
	var alarm_t: float = await _bekle_kosul(o, func(): return gi.alarm_suresi() >= 0.0, 30.0)
	var sure: float = gi.alarm_suresi()
	print("TEST G19 alarm: savaş kadrosu %d kişi, hepsi görev yerinde %.1f sn (koşu, merdiven dahil)" % [kadro_n, sure])
	o._hata(kadro_n > 0 and alarm_t >= 0.0 and sure > 0.0 and sure <= 10.0, "G19 savaş alarmı")
	gi.alarm_bitir()
	# 6) Y-sıralama: kaptan direğin önündeyse sonra, arkasındaysa önce çizilir; liste y'ye göre sıralı
	gi.saat = 9.0
	gi.yerlestir_simdi()
	kp.yol = PackedVector2Array()
	kp.kat = 0
	gi.kat = 0
	kp.uv = direk + Vector2(-30, 30)
	await o._bekle(0.15)
	var on_ok := _sira(gi, "kaptan") > _sira(gi, "direk")
	kp.uv = direk + Vector2(30, -30)
	await o._bekle(0.15)
	var arka_ok := _sira(gi, "kaptan") < _sira(gi, "direk")
	var sirali := true
	for i in range(1, gi.cizim_sirasi.size()):
		if float(gi.cizim_sirasi[i][0]) < float(gi.cizim_sirasi[i - 1][0]):
			sirali = false
	print("TEST G19 Y-sıralama: %d nesne sıralı=%s önde→sonra=%s arkada→önce=%s" % [gi.cizim_sirasi.size(), str(sirali), str(on_ok), str(arka_ok)])
	o._hata(sirali and on_ok and arka_ok, "G19 Y-sıralama")
	# Eski kadro kuralı aynı: oyun.savas_kadrosu() == gemi içi listesi
	o._hata(o.savas_kadrosu().size() == gi.savas_listesi().size(), "G19 kadro kuralı")
	o.ekranlari_kapat()
	o.korsanlar.etkin = true
	o.canavarlar.etkin = true
	Engine.time_scale = 1.0


static func _sira(gi: Control, ne: String) -> int:
	for i in gi.cizim_sirasi.size():
		var s: Array = gi.cizim_sirasi[i]
		if (ne == "kaptan" and s[1] == "kisi" and s[2] == "kaptan") or (ne == "direk" and s[1] == "direk" and absf(float(s[2]) - gi._direk_u(0)) < 0.5):
			return i
	return -1


static func onizleme(o: Node, klasor: String) -> void:
	_hazirla(o)
	var gi: Control = o.gemi_ici
	gi.saat = 9.0
	gi.yerlestir_simdi()
	await o._bekle(0.3)
	# 60: üst güvertede yürüyen kaptan + hedef işareti
	gi.kaptan_yurut(Vector2(gi._L * 0.66, -gi._W * 0.12))
	await o._bekle(1.1)
	await o._goruntu(klasor, "60_gemi_ici_yuruyen_kaptan")
	# 61: tayfaya dokun → konuşma balonu ve görev yeri menüsü
	var c := ""
	for id in gi._yerler:
		var y: Dictionary = gi._yerler[id]
		if id != "kaptan" and not y.sabit and int(y.kat) == 0 and not y.yukari and not str(y.istasyon).begins_with("top:"):
			c = id
	if c == "":
		for id in gi._yerler:
			if id != "kaptan" and int(gi._yerler[id].kat) == 0 and not gi._yerler[id].sabit:
				c = id
	gi.sec(c)
	gi._menu = "gorev"
	await o._bekle(1.2)
	await o._goruntu(klasor, "61_gemi_ici_konusma")
	# 62: alt kat — sabaha karşı: kimi hamakta uyuyor, kimi kazan başında yemekte
	gi._secili = ""
	gi._menu = ""
	gi.saat = 4.6
	gi.yerlestir_simdi()
	gi.kat_degistir()
	await o._bekle(0.8)
	await o._goruntu(klasor, "62_gemi_ici_alt_kat_rutin")
	# 63: savaş alarmı — uyuyanlar merdivenden fırlayıp görev yerlerine koşar
	gi.saat = 2.0
	gi.yerlestir_simdi()
	gi.kat_degistir()
	await o._bekle(0.3)
	gi.alarm()
	await o._bekle(1.5)
	await o._goruntu(klasor, "63_gemi_ici_savas_alarmi")
	gi.alarm_bitir()
	o.ekranlari_kapat()
	o.korsanlar.etkin = true
	o.canavarlar.etkin = true
