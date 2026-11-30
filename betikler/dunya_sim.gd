extends Node
## DÜNYA SİMÜLASYONU (G7) — yaşayan korsan dünyası. Haritadaki AI korsan kaptanları oyuncu gibi yaşar ve GELİŞİR.
## Her korsanın kendi kaydı var (veri/korsanlar.json şeması): ad, renk/bayrak, altın, gemi (sınıf + yükseltme + eşya,
## dukkan.gd şeması), kaptan (stat + kuşanılan eşya), mürettebat, rehineler, ün/seviye, kişilik.
## Zaman adımlı: 1 oyun günü = GUN_SN gerçek saniye. Gün sonunda (gun_isle):
##   gelir (yağma/ticaret) − maaş, moral ve isyan, onarım, limandaysa alışveriş (dukkan.gd ile AYNI kurallar ve fiyatlar),
##   mürettebat kiralama, rehin fidyesi; yakınlaşan korsanlar arasında savaş — ekranda oynanmaz, güç puanıyla çözülür:
##     G = (kaptan_can + 0,6·Σ ayakta mürettebat canı) × A × D × (1 + 0,04·top_sayi·top_kalite) × (0,5 + gövde/200)
##     P(a kazanır) = Ga^1,5 / (Ga^1,5 + Gb^1,5)     (A, D: rpg.carpanlar + dukkan.taraf_bonusu — Match-3 ile aynı statlar)
##   kazanan ganimet, rehin ve ün alır; kaybeden mürettebat ve gövde kaybeder, batar ya da kaçar.
## Batan/zayıflayanların yerine birkaç gün sonra yeni küçük korsanlar doğar (nüfus HEDEF civarında kalır).
## Telefon performansı: hareket korsanlar.gd'de (ekran dışı seyrek), gün hesabı sadece gün sonunda.
## Oyuncu bir korsanla karşılaşınca savas_yoneticisi bu kaydın O ANKİ gerçek gücünü kullanır.
## G17: dünyada aynı anda ~50 gemi: korsanlar (22) + tüccarlar, donanma devriyeleri, balıkçılar, kaçakçılar
## (veri/gemi_turleri.json). Hepsi aynı kayıt şemasındadır (`tur` alanı ayırır); bölgelere göre doğarlar (bolgeler.json
## `gemi` ağırlıkları). Rotaları türe göre: korsan avlanır, tüccar limandan limana, donanma kendi bölgesinde devriye
## gezip korsan avlar, balıkçı ev adasının kıyısında, kaçakçı gizli koy ile liman arasında. AI-AI savaşları türlerin
## `saldirir` listesine göre (donanma→korsan, korsan→tüccar...). Oyuncu tüccar/balıkçı/donanma batırınca KÖTÜ ÜN artar;
## kötü ün eşiği aşılınca donanma oyuncuyu da kovalar. Yakındaki gemiler korsanlar.gd'de tam simüle edilir,
## uzaktakiler `soyut_adim` ile (düğüm yok, takip/çarpışma kararı yok, yalnız rotada ilerleme).

signal haber(metin: String, onemli: bool)
signal gun_bitti                 # Aşama C: limanlar vergi ve AI kuşatmalarını bu sinyalle işler

const Dukkan := preload("res://betikler/dukkan.gd")
const Rpg := preload("res://betikler/durum/rpg.gd")
const GUN_SN := 30.0
const HEDEF := 22                # G17: aynı anda dünyadaki korsan sayısı hedefi (eskiden 10)
const SAVAS_MESAFE := 320.0
const MAKS_SEVIYE := 10
## G13: AI korsanlar kasaba limanlarına yanaşıp demirler; kaptan + birkaç tayfa karaya inip meyhane/dükkân/tersane
## dolaşır (kasaba.gd çizer), DEMIR_SN sonunda alışverişi yapıp gemiye döner ve yola çıkar.
const DEMIR_SN := 45.0
const LIMAN_ZIYARETCI_MAKS := 2     # bir kasabada aynı anda en çok 2 korsan (telefon performansı)
const KASABA_ZIYARET_MESAFE := 6000.0   # G15: büyük dünyada korsan yalnız yakındaki kasabaya yanaşır (hepsi başlangıca göçmesin)
var kasaba_alisveris: Callable   # G18: func(korsan, kasaba_no, istekler) -> Array — kasabadaki satıcıların stoğundan alım (oyun.gd)
var kasaba_iskeleleri: Array = []   # [Vector2] AI demir yerleri (oyun.gd kurar)

var deniz: Node2D
var liste: Array = []            # korsan kayıtları (korsanlar.gd aynı diziyi çizer/hareket ettirir)
var gun := 0
var haberler: Array = []         # [{gun, metin}] en yeni başta, en çok 24
var istatistik := {"dogan": 0, "batan": 0, "ai_savas": 0, "alisveris": 0, "sinif_yukseltme": 0, "isyan": 0, "fidye": 0, "ziyaret": 0, "demir": 0}
var etkin := true
var limanlar: Node                # Aşama C: liman.gd (gun_bitti sinyaliyle vergi/kuşatma; ün tablosu liman sayısını gösterir)
var kolay := true
var _sayac := 0.0
var _rng := RandomNumberGenerator.new()
var _veri := {}
var _ad_sira := 0
var _sonraki_no := 0
var _turler := {}                # veri/gemi_turleri.json → turler
var kotu_un := 0.0               # G17: oyuncunun kötü ünü (tüccar/balıkçı/donanma batırınca artar)
var tam_say := 0                 # G17: son karede tam simüle edilen gemi sayısı (korsanlar.gd yazar)
var soyut_say := 0


func _ready() -> void:
	add_to_group("dunya_sim")


func kur(d: Node2D, tohum := 61) -> void:
	deniz = d
	_rng.seed = tohum
	_veri = Dukkan._json("res://veri/korsanlar.json")
	_turler = Dukkan._json("res://veri/gemi_turleri.json").get("turler", {})
	liste.clear()
	for v in _veri.get("korsanlar", []):
		# G15: tanınmış (adlı) korsanlar başlangıca yakın sularda doğar (oyuncu ilk saatlerde onlarla karşılaşır)
		var vv: Dictionary = (v as Dictionary).duplicate()
		if deniz != null and deniz.has_method("bolgede_nokta"):
			vv["_p"] = _bos_nokta("korsan", _agirlikli({"tropik": 1.5, "acik": 2.0, "korsan": 2.0}))
		liste.append(_kayit(vv))
	while liste.size() < HEDEF:
		liste.append(_yeni_kucuk())
	# G17: diğer gemi türleri (korsanlar listenin başında kalır: eski denemeler ilk 10 kaydı korsan bekler)
	for t in _turler:
		if t == "korsan":
			continue
		for i in int(_turler[t].get("hedef", 0)):
			liste.append(_tur_yeni(t))


## Gemi türü verisi (gemi_turleri.json).
func tur_veri(k_ya_da_tur) -> Dictionary:
	var t: String = k_ya_da_tur if k_ya_da_tur is String else str((k_ya_da_tur as Dictionary).get("tur", "korsan"))
	return _turler.get(t, {})


func tur(k: Dictionary) -> String:
	return str(k.get("tur", "korsan"))


func korsan_mi(k: Dictionary) -> bool:
	return tur(k) == "korsan"


## G17: bu gemi oyuncuyu kovalar mı? Korsan hep; donanma oyuncunun kötü ünü eşiği aşınca; diğerleri asla.
func dusman_oyuncu(k: Dictionary) -> bool:
	var d = tur_veri(k).get("dusman_oyuncu", true)
	if d is String and d == "kotu_un":
		return kotu_un >= float(Dukkan._json("res://veri/gemi_turleri.json").get("kotu_un_esik", 30))
	return bool(d)


## G17: karşılaşma konuşması (diyaloglar.json): korsan "korsan", diğer türler kendi konuşması.
func diyalog_id(k: Dictionary) -> String:
	if tur(k) == "donanma" and dusman_oyuncu(k):
		return "donanma_takip"
	return str(tur_veri(k).get("diyalog", "korsan"))


## A, B'ye AI-AI savaşta saldırır mı?
func saldirir_mi(a: Dictionary, b: Dictionary) -> bool:
	return (tur_veri(a).get("saldirir", ["korsan"]) as Array).has(tur(b))


func tur_sayilari() -> Dictionary:
	var d := {}
	for k in liste:
		if aktif(k):
			d[tur(k)] = int(d.get(tur(k), 0)) + 1
	return d


## Yeni (korsan olmayan) tür gemisi: veri/gemi_turleri.json'dan sınıf, kadro, kaptan, kese.
func _tur_yeni(t: String) -> Dictionary:
	var tv: Dictionary = _turler.get(t, {})
	var sinif := _agirlikli(tv.get("sinif", {"slup": 1}))
	var kap: Dictionary = tv.get("kaptan", {})
	var kd: Dictionary = tv.get("kadro", {})
	var havuz: Array = kd.get("havuz", ["tayfa"])
	var kadro: Array = []
	for i in _rng.randi_range(int(kd.get("min", 1)), int(kd.get("max", 2))):
		kadro.append(str(havuz[_rng.randi() % havuz.size()]))
	var adlar: Array = tv.get("adlar", [str(tv.get("ad", t))])
	var kullanilan := {}
	for k in liste:
		kullanilan[str(k.get("ad", ""))] = true
	var ad := "%s %s" % [str(tv.get("ad", t)), str(adlar[_rng.randi() % adlar.size()])]
	for deneme in 20:
		if not kullanilan.has(ad):
			break
		ad = "%s %s" % [str(tv.get("ad", t)), str(adlar[_rng.randi() % adlar.size()])]
	if kullanilan.has(ad):
		ad = "%s %d" % [ad, _sonraki_no]
	var al: Array = tv.get("altin", [100, 200])
	var sira := int(Dukkan.sinif(sinif).get("sira", 1))
	var v := {"id": "%s_%d" % [t, _sonraki_no], "ad": ad, "tur": t,
		"kisilik": {"tuccar": "tuccar", "donanma": "saldirgan", "balikci": "tuccar", "kacakci": "temkinli"}.get(t, "temkinli"),
		"yelken": tv.get("yelken", [0.9, 0.9, 0.85]), "bayrak": tv.get("bayrak", [0.3, 0.3, 0.3]),
		"altin": _rng.randi_range(int(al[0]), int(al[1])), "un": 20.0 * sira if t == "donanma" else 5.0,
		"gemi": {"sinif": sinif, "govde": 1, "yelken": 1, "top_sayi": 1 + sira * (2 if t == "donanma" else 1), "top_kalite": 2 if t == "donanma" else 1, "ambar": 1 if t == "tuccar" else 0, "esyalar": []},
		"kaptan": {"saldiri": _aralik(kap, "saldiri", 8), "savunma": _aralik(kap, "savunma", 7), "hiz": _aralik(kap, "hiz", 9), "can_max": _aralik(kap, "can_max", 180), "kusanilan": {}},
		"kadro": kadro}
	var k := _kayit(v)
	if t == "balikci" and deniz != null:
		var evler: Array = deniz.adalar.filter(func(a): return bool(a.liman) and str(a.get("bolge", "")) != "korsan")
		if not evler.is_empty():
			var ev: Dictionary = evler[_rng.randi() % evler.size()]
			k.ev_ada = int(ev.get("no", deniz.adalar.find(ev)))
			k.p = _kiyi_noktasi(ev)
			k.hedef = k.p
	if t == "donanma":
		k.ev_bolge = deniz.bolge_id(k.p) if deniz != null and deniz.has_method("bolge_id") else "donanma"
	return k


func _aralik(kap: Dictionary, alan: String, v0: float) -> float:
	var a: Array = kap.get(alan, [v0, v0])
	return _rng.randf_range(float(a[0]), float(a[1]))


func _agirlikli(agirlik: Dictionary) -> String:
	var top := 0.0
	for a in agirlik:
		top += float(agirlik[a])
	var z := _rng.randf() * top
	for a in agirlik:
		z -= float(agirlik[a])
		if z <= 0.0:
			return str(a)
	return str(agirlik.keys()[0]) if not agirlik.is_empty() else ""


## Türün doğacağı bölge (bolgeler.json `gemi` ağırlıkları).
func _dogum_bolgesi(t: String) -> String:
	if deniz == null or not deniz.has_method("bolge_id"):
		return ""
	var ag := {}
	for id in deniz.bolgeler.idler():
		ag[id] = float(deniz.bolgeler.bolge(id).get("gemi", {}).get(t, 0.0))
	return _agirlikli(ag)


func _kiyi_noktasi(a: Dictionary) -> Vector2:
	var r: Rect2 = (a.rect as Rect2)
	var c := r.get_center()
	for deneme in 12:
		var p := c + Vector2.from_angle(_rng.randf() * TAU) * (r.size.length() * 0.5 + _rng.randf_range(180.0, 420.0))
		p = p.clamp(Vector2(200, 200), deniz.boyut - Vector2(200, 200))
		if deniz.carpisma(p).itme == Vector2.ZERO:
			return p
	return c + Vector2(r.size.x * 0.5 + 250.0, 0)


func kisilik(k: Dictionary) -> Dictionary:
	return _veri.get("kisilikler", {}).get(str(k.get("kisilik", "temkinli")), {"savas_istegi": 0.5, "harcama": ["murettebat", "silah"], "kovalama": 1.0})


func _kayit(v: Dictionary) -> Dictionary:
	var g: Dictionary = (v.get("gemi", {}) as Dictionary).duplicate(true)
	if g.is_empty():
		g = Dukkan.yeni_gemi()
	g.renk = v.get("yelken", [0.4, 0.4, 0.4])
	g.yelken_renk = v.get("yelken", null)
	g.bayrak = v.get("bayrak", [0.1, 0.1, 0.1])
	var kv: Dictionary = v.get("kaptan", {})
	var kp := {"id": "dusman_kaptan", "ad": str(v.get("ad", "Korsan")), "sinif": "kaptan", "saldiri": float(kv.get("saldiri", 9)), "savunma": float(kv.get("savunma", 7)),
		"hiz": float(kv.get("hiz", 9)), "sadakat": 100, "can_max": float(kv.get("can_max", 190)), "can_taban": float(kv.get("can_max", 190)),
		"can": float(kv.get("can_max", 190)), "durum": "saglam", "kusanilan": (kv.get("kusanilan", {}) as Dictionary).duplicate(), "palet": "dusman", "gorunus": "m3_dusman_kaptan"}
	Dukkan.uye_yenile(kp)
	var kadro: Array = []
	for s in v.get("kadro", []):
		kadro.append(Dukkan.yeni_uye(str(s), _rng))
	Rpg.adlari_tekillestir(kadro, _rng)
	var t := str(v.get("tur", "korsan"))
	var p: Vector2 = v["_p"] if v.has("_p") else _bos_nokta(t)
	var k := {"id": str(v.get("id", "k%d" % _sonraki_no)), "ad": str(v.get("ad", "Korsan")), "kisilik": str(v.get("kisilik", "temkinli")), "tur": t,
		"altin": int(v.get("altin", 100)), "un": float(v.get("un", 10)), "gemi": g, "kaptan": kp, "kadro": kadro, "rehineler": [],
		"moral": 70.0, "govde": 100.0, "kazandi": 0, "kaybetti": 0, "yendikleri": [], "dogum": gun,
		"p": p, "hedef": p, "aci": _rng.randf() * TAU, "bekleme": 0.0, "batik": 0.0, "no": _sonraki_no, "ton": _rng.randf(),
		"renk": 1, "guc": 1, "seviye": 1}
	_sonraki_no += 1
	_seviye_guncelle(k)
	return k


const ON_EK := ["Deli", "Kanlı", "Sinsi", "Altın", "Kara", "Tek Göz", "Paslı", "Yalın", "Sisli", "Çatal", "Gümüş", "Kızıl", "Fırtına", "Tuzlu", "Kör", "Topal", "Çılgın", "Yaşlı"]
const AD_KOK := ["Poyraz", "Mercan", "Yengeç", "Diş", "Bayrak", "Rıfat", "Kanca", "Kılıç", "Hayalet", "Kuyruk", "Yele", "Balina", "Kartal", "Murat", "Zehra", "Çapa", "Dümen", "Fener"]


## Yeni doğan korsana kullanılmayan bir ad: önce yeni_adlar havuzu, sonra ön ek + kök birleşimi.
func _yeni_ad() -> String:
	var kullanilan := {}
	for k in liste:
		kullanilan[str(k.get("ad", ""))] = true
	var adlar: Array = _veri.get("yeni_adlar", [])
	while _ad_sira < adlar.size():
		var a := str(adlar[_ad_sira])
		_ad_sira += 1
		if not kullanilan.has(a):
			return a
	for deneme in 60:
		var a := "%s %s" % [ON_EK[_rng.randi() % ON_EK.size()], AD_KOK[_rng.randi() % AD_KOK.size()]]
		if not kullanilan.has(a):
			return a
	return "Korsan %d" % _sonraki_no


func _yeni_kucuk() -> Dictionary:
	var ad := _yeni_ad()
	var kis: String = ["saldirgan", "tuccar", "temkinli"][_rng.randi() % 3]
	var r := Color.from_hsv(_rng.randf(), 0.55, 0.8)
	# G15/G17: doğduğu bölgenin tehlikesi korsanın kesesini ve kadrosunu büyütür (Korsan Denizi'nde iri korsanlar)
	var bolge := _dogum_bolgesi("korsan")
	var p := _bos_nokta("korsan", bolge)
	var tehlike := float(deniz.bolgeler.bolge(bolge).get("tehlike", 1.0)) if deniz != null and bolge != "" else 1.0
	var kadro: Array = ["tayfa", ["tayfa", "topcu", "kilic_ustasi", "cerrah"][_rng.randi() % 4]]   # G17: yeni korsan iki kişiyle başlar (tekel dengesi)
	if tehlike >= 1.5:
		kadro.append(["topcu", "kilic_ustasi", "casus"][_rng.randi() % 3])
	if tehlike >= 1.9 and _rng.randf() < 0.5:
		kadro.append("tayfa")
	var v := {"id": "yeni_%d" % _sonraki_no, "ad": ad, "kisilik": kis, "yelken": [r.r, r.g, r.b], "bayrak": [r.r * 0.4, r.g * 0.4, r.b * 0.4],
		"altin": int((60 + _rng.randi() % 60) * tehlike), "un": 0, "_p": p,
		"gemi": {"sinif": "sandal" if _rng.randf() < 0.4 / tehlike else "slup", "govde": 1, "yelken": 1, "top_sayi": 1 + int(tehlike), "top_kalite": 1, "ambar": 0, "esyalar": []},
		"kaptan": {"saldiri": 8, "savunma": 6, "hiz": 9, "can_max": 170, "kusanilan": {}}, "kadro": kadro}
	istatistik.dogan += 1
	var k := _kayit(v)
	k.bekleme = GUN_SN * 4.0   # yeni doğan 4 gün kavgaya girmez (dünya dengesi)
	return k


func _bos_nokta(t := "korsan", bolge := "") -> Vector2:
	if deniz == null:
		return Vector2(_rng.randf_range(500, 9500), _rng.randf_range(500, 7000))
	# G17: türün bölge ağırlıklarına göre doğum yeri
	if deniz.has_method("bolgede_nokta"):
		if bolge == "":
			bolge = _dogum_bolgesi(t)
		if bolge != "":
			var bp: Vector2 = deniz.bolgede_nokta(bolge, _rng, deniz.baslangic_noktasi(), 1300.0)
			if bp != Vector2.INF:
				return bp
	for deneme in 200:
		var p := Vector2(_rng.randf_range(300, deniz.boyut.x - 300), _rng.randf_range(300, deniz.boyut.y - 300))
		if p.distance_to(deniz.baslangic_noktasi()) < 1300.0:
			continue
		if deniz.carpisma(p).itme == Vector2.ZERO and not deniz.limanda_mi(p):
			return p
	return deniz.boyut * 0.5


func _seviye_guncelle(k: Dictionary) -> void:
	k.seviye = clampi(1 + int(float(k.un) / 60.0), 1, MAKS_SEVIYE)
	k.guc = clampi(1 + int(guc_puani(k) / 900.0), 1, 3)   # eski 1-3 güç ölçeği (yedek düşman kurulumu için)


func aktif(k: Dictionary) -> bool:
	return float(k.get("batik", 0.0)) <= 0.0


# --- Güç ve savaş çözümü --------------------------------------------------------------------

## Korsanın savaş gücü (Match-3 ile aynı statlar: rpg.carpanlar + dukkan bonusları).
static func guc_puani(k: Dictionary) -> float:
	var kadro: Array = k.get("kadro", [])
	var ek := Dukkan.taraf_bonusu(k.kaptan, kadro, k.gemi, "bordalama")
	var c := Rpg.carpanlar(kadro, ek)
	# G21(d): kalabalık kadronun canı azalan getiriyle (ön saf 6 tam, yedekler azalan payla) — Match-3 ile aynı kural
	var can := float(k.kaptan.get("can_max", 190)) + Rpg.kadro_can_katkisi(kadro)
	var g: Dictionary = k.gemi
	var top := 1.0 + 0.04 * float(g.get("top_sayi", 0)) * float(g.get("top_kalite", 1))
	return can * float(c.A) * float(c.D) * top * (0.5 + float(k.get("govde", 100.0)) / 200.0)


## İki AI korsan arasındaki savaşın hızlı sonucu. Dönüş: {kazanan, kaybeden, ganimet, rehin, batti}
func savas_coz(a: Dictionary, b: Dictionary) -> Dictionary:
	var ga := pow(guc_puani(a), 1.5)
	var gb := pow(guc_puani(b), 1.5)
	var kazanan := a if _rng.randf() < ga / maxf(1.0, ga + gb) else b
	var kaybeden := b if kazanan == a else a
	istatistik.ai_savas += 1
	var ea: Dictionary = Rpg.veri("ekonomi").get("ai", {})
	var ganimet := int(float(kaybeden.altin) * float(ea.get("ganimet_orani", 0.4))) + int(ea.get("ganimet_taban", 20))
	kaybeden.altin = maxi(0, int(kaybeden.altin) - ganimet + 20)
	kazanan.altin = int(kazanan.altin) + ganimet
	# Zayıfı yenmek az ün getirir (tek korsanın herkesi yutup sonsuza dek büyümesini frenler)
	var oran := clampf(guc_puani(kaybeden) / maxf(1.0, guc_puani(kazanan)), 0.25, 1.0)
	kazanan.un = float(kazanan.un) + (10.0 + 5.0 * float(kaybeden.seviye)) * oran
	kazanan.kazandi = int(kazanan.kazandi) + 1
	kaybeden.kaybetti = int(kaybeden.kaybetti) + 1
	kazanan.moral = minf(100.0, float(kazanan.moral) + 8.0)
	kaybeden.moral = maxf(0.0, float(kaybeden.moral) - 12.0)
	(kazanan.yendikleri as Array).push_front(str(kaybeden.ad))
	if (kazanan.yendikleri as Array).size() > 3:
		(kazanan.yendikleri as Array).resize(3)
	# Kaybeden mürettebat: ölür, rehin düşer ya da yaralanır
	var rehin := 0
	var ambar := Dukkan.gemi_ambar(kazanan.gemi)
	for u in (kaybeden.kadro as Array).duplicate():
		var z := _rng.randf()
		if z < 0.15:
			(kaybeden.kadro as Array).erase(u)
		elif z < 0.32 and (kazanan.rehineler as Array).size() < ambar:
			(kaybeden.kadro as Array).erase(u)
			(kazanan.rehineler as Array).append(Rpg.rehin_kaydi(u, str(kaybeden.ad), int(kaybeden.guc)))
			rehin += 1
		else:
			u.durum = "yarali"
			u.can = float(u.can_max) * 0.4
	# Kazanan da hırpalanır
	kazanan.govde = maxf(20.0, float(kazanan.govde) - _rng.randf_range(8.0, 25.0))
	for u in kazanan.kadro:
		if _rng.randf() < 0.25:
			u.durum = "yarali"
			u.can = float(u.can_max) * 0.5
	kaybeden.govde = float(kaybeden.govde) - _rng.randf_range(30.0, 65.0)
	var batti: bool = float(kaybeden.govde) <= 0.0 or ((kaybeden.kadro as Array).is_empty() and _rng.randf() < 0.5)
	_seviye_guncelle(kazanan)
	if batti:
		batir(kaybeden)
		_haber("%s, %s batırdı! (+%d altın%s)" % [kazanan.ad, ek_i(str(kaybeden.ad)), ganimet, ", %d rehin" % rehin if rehin > 0 else ""], true)
	else:
		kaybeden.govde = maxf(10.0, float(kaybeden.govde))
		kaybeden.bekleme = 40.0
		kaybeden.hedef = _en_yakin_liman(kaybeden.p)
		_seviye_guncelle(kaybeden)
		_haber("%s, %s yendi; yenilen kaçtı. (+%d altın%s)" % [kazanan.ad, ek_i(str(kaybeden.ad)), ganimet, ", %d rehin" % rehin if rehin > 0 else ""], false)
	return {"kazanan": kazanan, "kaybeden": kaybeden, "ganimet": ganimet, "rehin": rehin, "batti": batti}


## Korsan batar: birkaç gün sonra yerine yeni, küçük bir korsan doğar.
func batir(k: Dictionary) -> void:
	k.batik = GUN_SN * _rng.randf_range(2.0, 4.0)
	k.bekleme = 0.0
	istatistik.batan += 1


## Batık kaydın yerine (aynı sözlük nesnesinde) yeni küçük korsan doğar.
func _dogur(k: Dictionary) -> void:
	var y := _yeni_kucuk() if korsan_mi(k) else _tur_yeni(tur(k))
	var no: int = k.no
	k.clear()
	for a in y:
		k[a] = y[a]
	k.no = no
	k.dogum = gun
	if korsan_mi(k):
		_haber("Yeni bir korsan denize açıldı: %s (%s)" % [k.ad, Dukkan.sinif(str(k.gemi.sinif)).ad], false)


# --- Gün döngüsü ------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not etkin:
		return
	for k in liste:
		if float(k.batik) > 0.0:
			k.batik = float(k.batik) - delta
			if float(k.batik) <= 0.0:
				_dogur(k)
	if _gun_asama != "":
		_gun_parcali_isle()
		return
	_sayac += delta
	if _sayac >= GUN_SN:
		_sayac = 0.0
		_gun_hiz = _gun_basla()
		_gun_asama = "gemi"
		_gun_i = 0
		_gun_parcali_isle()


func gun_isle() -> void:
	var hiz := _gun_basla()
	for k in liste:
		_gemi_gun(k, hiz)
	_karsilasmalar(0, liste.size())
	_gun_sonu()


## G22: gün sonu işi tek karede yapılınca (55 gemi + AI-AI karşılaşmaları + kuşatmalar) telefonda 30+ ms takılma
## yapıyordu. Oyun sırasında _process bunu karelere böler: kare başına ~1,5 ms bütçe, sıra kuyrukla ilerler.
## Sonuç gun_isle() ile birebir aynıdır (aynı sıra, aynı rastgele sayı akışı).
const GUN_BUTCE_US := 1500
var _gun_asama := ""     # "" | "gemi" | "karsilasma" | "son"
var _gun_i := 0
var _gun_hiz := 1.0


func _gun_parcali_isle() -> void:
	var bitis := Time.get_ticks_usec() + GUN_BUTCE_US
	while _gun_asama != "" and Time.get_ticks_usec() < bitis:
		match _gun_asama:
			"gemi":
				if _gun_i < liste.size():
					_gemi_gun(liste[_gun_i], _gun_hiz)
					_gun_i += 1
				else:
					_gun_asama = "karsilasma"
					_gun_i = 0
			"karsilasma":
				if _gun_i < liste.size():
					_karsilasmalar(_gun_i, _gun_i + 1)
					_gun_i += 1
				else:
					_gun_asama = "son"
			"son":
				_gun_asama = ""
				_gun_sonu()
				return   # gün sonu dinleyicileri (maaş, kuşatma) kendi karelerinde


func _gun_basla() -> float:
	gun += 1
	return 0.8 if kolay else 1.0   # kolay modda AI korsanlar biraz daha yavaş büyür


## Bir gemi için gün sonu (gelir/maaş/moral/isyan/onarım/alışveriş/seviye).
func _gemi_gun(k: Dictionary, hiz: float) -> void:
	if not aktif(k):
		return
	var sira := int(Dukkan.sinif(str(k.gemi.sinif)).get("sira", 1))
	var tuccar := str(k.kisilik) == "tuccar"
	# Gelir (yağma/ticaret) ve maaş
	# G11: gelir ve maaş ekonomi tablosundan (veri/ekonomi.json ai, maas) — oyuncuyla aynı maaş birimi
	var ea: Dictionary = Rpg.veri("ekonomi").get("ai", {})
	var gelir := int((float(ea.get("gelir_taban", 20)) + float(ea.get("gelir_seviye", 5)) * float(k.seviye) + float(ea.get("gelir_sinif", 4)) * sira) \
		* (float(ea.get("tuccar_carpan", 1.6)) if tuccar and korsan_mi(k) else 1.0) * float(tur_veri(k).get("gelir_carpan", 1.0)) * hiz) + _rng.randi() % 12
	var maas := int(round((k.kadro as Array).size() * (float(Rpg.veri("ekonomi").get("maas", {}).get("kisi_basina_gun", 1.0)) + float(Rpg.veri("ekonomi").get("maas", {}).get("yiyecek_kisi_gun", 0.0))))) + sira * int(ea.get("maas_sinif", 3)) \
		+ int(pow(float(k.seviye), 1.5) * float(ea.get("maas_un_kat", 2.0)))   # ünlü kaptanın tayfası daha çok ister
	k.altin = int(k.altin) + gelir - maas
	if int(k.altin) < 0:
		k.altin = 0
		k.moral = maxf(0.0, float(k.moral) - 10.0)   # maaş ödenemedi
	else:
		k.moral = minf(100.0, float(k.moral) + 1.5)
	# İsyan: moral dibe vurursa bir tayfa gemiyi terk eder (aşama D)
	if float(k.moral) < 20.0 and (k.kadro as Array).size() > 1 and _rng.randf() < 0.4:
		var giden: Dictionary = (k.kadro as Array).pop_back()
		k.moral = 35.0
		istatistik.isyan += 1
		_haber("%s gemisinde isyan! %s tayfayı terk etti." % [k.ad, giden.ad], false)
	# Onarım ve iyileşme
	k.govde = minf(100.0, float(k.govde) + 8.0)
	for u in k.kadro:
		if str(u.durum) == "yarali":
			Rpg.tedavi(u, float(u.can_max) * 0.3)
	# Limana yakınsa alışveriş
	if not korsan_mi(k):
		# G17: tüccar/donanma/balıkçı/kaçakçı alışveriş yapmaz (kârını yurduna götürür: kese tavanı 2 × başlangıç üst sınırı)
		k.altin = mini(int(k.altin), 2 * int((tur_veri(k).get("altin", [100, 300]) as Array)[1]))
		# kadrosu azaldıysa tayfa tamamlar
		var kd: Dictionary = tur_veri(k).get("kadro", {})
		if (k.kadro as Array).size() < int(kd.get("min", 1)) and int(k.altin) > 60:
			var havuz: Array = kd.get("havuz", ["tayfa"])
			(k.kadro as Array).append(Dukkan.yeni_uye(str(havuz[_rng.randi() % havuz.size()]), _rng))
			Rpg.adlari_tekillestir(k.kadro, _rng)
			k.altin = int(k.altin) - 40
	elif not demirde(k) and (deniz != null and deniz.limanda_mi(k.p) or (deniz == null and _rng.randf() < 0.3)):
		alisveris(k)   # kasabası olmayan küçük limanlar; kasabada alışveriş karaya inince (G13)
	_seviye_guncelle(k)


## AI-AI karşılaşmaları: i0 ≤ i < i1 için (j > i ile tüm çiftler — sıra gun_isle ile aynı).
func _karsilasmalar(i0: int, i1: int) -> void:
	# Karşılaşmalar (AI-AI)
	for i in range(i0, mini(i1, liste.size())):
		var a: Dictionary = liste[i]
		if not aktif(a) or float(a.bekleme) > 0.0 or demirde(a):
			continue
		for j in range(i + 1, liste.size()):
			var b: Dictionary = liste[j]
			if not aktif(b) or float(b.bekleme) > 0.0 or not aktif(a) or demirde(b):
				continue
			if (a.p as Vector2).distance_to(b.p) > SAVAS_MESAFE:
				continue
			# G17: yalnız saldırı ilişkisi olan türler çarpışır (donanma→korsan, korsan→tüccar/balıkçı/kaçakçı)
			var ab := saldirir_mi(a, b)
			var ba := saldirir_mi(b, a)
			if not ab and not ba:
				continue
			var istek := maxf(float(kisilik(a).savas_istegi) if ab else 0.0, float(kisilik(b).savas_istegi) if ba else 0.0)
			if (ab and tur(a) == "donanma") or (ba and tur(b) == "donanma"):
				istek = 0.9
			var ga := guc_puani(a)
			var gb := guc_puani(b)
			var zayif: Dictionary = a if ga < gb else b
			if maxf(ga, gb) / maxf(1.0, minf(ga, gb)) > 2.2 and _rng.randf() < 0.65:
				# Çok zayıf olan rüzgârı arkasına alıp kaçar
				zayif.bekleme = 25.0
				zayif.hedef = _en_yakin_liman(zayif.p)
				a.bekleme = maxf(float(a.bekleme), 10.0)
				b.bekleme = maxf(float(b.bekleme), 10.0)
			elif _rng.randf() < istek:
				savas_coz(a, b)
			else:
				a.bekleme = 20.0
				b.bekleme = 20.0


func _gun_sonu() -> void:
	# Nüfus dengesi: aktif korsan HEDEF'in çok altındaysa batık beklemeyi kısalt
	var aktif_say := liste.filter(func(x): return aktif(x) and korsan_mi(x)).size()
	if aktif_say < HEDEF - 3:
		for k in liste:
			if not aktif(k) and korsan_mi(k):
				k.batik = minf(float(k.batik), 1.0)
	gun_bitti.emit()


## Limanda alışveriş: kişiliğin harcama sırasıyla, dukkan.gd ile aynı fiyat ve kurallar (kolay modda %25 pahalı).
func alisveris(k: Dictionary, kasaba_no := -1) -> void:
	var carpan := 1.25 if kolay else 1.0
	var g: Dictionary = k.gemi
	# Önce rehin fidyesi ve onarım
	for r in (k.rehineler as Array).duplicate():
		k.altin = int(k.altin) + int(r.get("deger", 40))
		istatistik.fidye += 1
	(k.rehineler as Array).clear()
	# G18: karaya inilen kasabada her satıcı yalnız kendi stoğundan satar (oyuncuyla aynı fiyat ve stok)
	if kasaba_no >= 0 and kasaba_alisveris.is_valid():
		var alinan: Array = kasaba_alisveris.call(k, kasaba_no, kisilik(k).get("harcama", []))
		istatistik.alisveris += alinan.size()
		istatistik["satici_alim"] = int(istatistik.get("satici_alim", 0)) + alinan.size()
		if not alinan.is_empty():
			Rpg.adlari_tekillestir(k.kadro, _rng)
			return
	var yedek := 50
	var alinan := 0
	for istek in kisilik(k).get("harcama", []):
		if alinan >= 2:
			break
		var al := _aday(k, str(istek))
		if al.is_empty():
			continue
		var f := int(Dukkan.fiyat(al.tur, al.id, g) * carpan)
		if al.tur == "esya":
			f = int(Dukkan.esya(al.id).get("fiyat", 0) * carpan)
		if int(k.altin) - f < yedek:
			continue
		k.altin = int(k.altin) - f
		alinan += 1
		istatistik.alisveris += 1
		if al.tur == "murettebat":
			(k.kadro as Array).append(Dukkan.yeni_uye(al.id, _rng))
			Rpg.adlari_tekillestir(k.kadro, _rng)
		else:
			Dukkan.uygula(al.tur, al.id, g, k.kaptan if al.tur == "esya" else {})
		if al.tur == "sinif":
			istatistik.sinif_yukseltme += 1
			_haber("%s bir %s aldı!" % [k.ad, str(Dukkan.sinif(str(g.sinif)).ad).to_lower()], true)
		elif al.tur == "esya" and int(Dukkan.esya(al.id).get("seviye", 1)) >= 4:
			_haber("%s, %s kuşandı." % [k.ad, Dukkan.esya(al.id).ad], false)


## Kişiliğin harcama isteğine karşılık gelen bir sonraki alım (yoksa {}).
func _aday(k: Dictionary, istek: String) -> Dictionary:
	var g: Dictionary = k.gemi
	match istek:
		"silah", "zirh", "sapka", "ceket", "tilsim":
			var simdi := Dukkan.esya(str(k.kaptan.get("kusanilan", {}).get(istek, "")))
			var sv := int(simdi.get("seviye", 0))
			for e in Dukkan.esyalar([istek]):
				if int(e.seviye) == sv + 1:
					return {"tur": "esya", "id": str(e.id)}
		"sinif":
			if Dukkan.engel("sinif", "", g) == "" and (k.kadro as Array).size() >= Dukkan.gemi_kadro(g) - 1:
				return {"tur": "sinif", "id": ""}
		"murettebat":
			if Dukkan.engel("murettebat", "", g, {}, (k.kadro as Array).size()) == "":
				var s: String = ["topcu", "kilic_ustasi", "tayfa", "casus", "cerrah", "dumenci"][_rng.randi() % 6]
				return {"tur": "murettebat", "id": s}
		"top_sayi", "top_kalite", "ambar", "yelken", "govde":
			if Dukkan.engel("yukseltme", istek, g) == "":
				return {"tur": "yukseltme", "id": istek}
		_:
			if Dukkan.engel("gemi_esya", istek, g) == "":
				return {"tur": "gemi_esya", "id": istek}
	return {}


func _en_yakin_liman(p: Vector2) -> Vector2:
	if deniz == null:
		return p
	var en := p
	var mes := INF
	for a in deniz.adalar:
		if a.liman:
			var hp: Vector2 = (a.rect as Rect2).get_center() + Vector2((a.rect as Rect2).size.x * 0.5 + 160.0, 0)
			if hp.distance_to(p) < mes:
				mes = hp.distance_to(p)
				en = hp
	return en


## Yeni rota hedefi (korsanlar.gd hedefe varınca çağırır): bazen limana alışverişe, saldırganlar avlanır.
func yeni_hedef(k: Dictionary) -> Vector2:
	var p: Vector2 = k.p
	match str(tur_veri(k).get("davranis", "avci")):
		"rota":
			return _rota_hedefi(k)
		"devriye":
			return _devriye_hedefi(k)
		"kiyi":
			if deniz != null and int(k.get("ev_ada", -1)) >= 0 and int(k.ev_ada) < deniz.adalar.size():
				return _kiyi_noktasi(deniz.adalar[int(k.ev_ada)])
		"gizli":
			return _gizli_hedef(k)
	# G13: kasaba limanına yanaşma (alışveriş karada yapılır)
	if korsan_mi(k) and not kasaba_iskeleleri.is_empty() and int(k.get("son_ziyaret", -9)) < gun - 4 and (_rng.randf() < 0.25 or float(k.govde) < 50.0 or int(k.altin) > 400):
		var en := -1
		var mes := INF
		for i in kasaba_iskeleleri.size():
			var d := (kasaba_iskeleleri[i] as Vector2).distance_to(p)
			if d < mes and d < KASABA_ZIYARET_MESAFE and ziyaretciler(i).size() < LIMAN_ZIYARETCI_MAKS:
				mes = d
				en = i
		if en >= 0:
			k.hedef_kasaba = en
			return kasaba_iskeleleri[en]
	if _rng.randf() < 0.3 or float(k.govde) < 50.0 or int(k.altin) > 400:
		return _en_yakin_liman(p)
	if str(k.kisilik) == "saldirgan":
		var av: Dictionary = {}
		var en := 1800.0
		for d in liste:
			var gd := guc_puani(d)
			var gk := guc_puani(k)
			if d != k and aktif(d) and (d.p as Vector2).distance_to(p) < en and gd < gk * 1.1 and gd > gk * 0.45:
				en = (d.p as Vector2).distance_to(p)
				av = d
		if not av.is_empty():
			return av.p
	var h := p + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(400, 1200)
	if deniz != null:
		h = h.clamp(Vector2(200, 200), deniz.boyut - Vector2(200, 200))
	return h


## G17: tüccar rotası — 2500-9000 px uzaktaki bir limana (varınca ticaret kazancı).
func _rota_hedefi(k: Dictionary) -> Vector2:
	if deniz == null:
		return k.p
	var limanlar_: Array = deniz.adalar.filter(func(a): return bool(a.liman))
	var adaylar: Array = []
	for a in limanlar_:
		var d: float = (a.merkez as Vector2).distance_to(k.p)
		if d > 2500.0 and d < 9000.0:
			adaylar.append(a)
	if adaylar.is_empty():
		adaylar = limanlar_
	if adaylar.is_empty():
		return k.p
	var a: Dictionary = adaylar[_rng.randi() % adaylar.size()]
	k.hedef_liman = str(a.ad)
	return _liman_onu(a)


func _liman_onu(a: Dictionary) -> Vector2:
	return (a.iskele as Vector2) + Vector2(3.0 * 64.0 + 120.0, 32.0 + _rng.randf_range(-60.0, 60.0))


## G17: donanma devriyesi — 2500 px içindeki korsanı avlar, yoksa kendi bölgesinde dolaşır.
func _devriye_hedefi(k: Dictionary) -> Vector2:
	var p: Vector2 = k.p
	var en := 2500.0
	var av := {}
	for d in liste:
		if aktif(d) and saldirir_mi(k, d) and (d.p as Vector2).distance_to(p) < en:
			en = (d.p as Vector2).distance_to(p)
			av = d
	if not av.is_empty():
		return av.p
	if deniz != null and deniz.has_method("bolge_id"):
		var ev := str(k.get("ev_bolge", deniz.bolge_id(p)))
		for deneme in 10:
			var h := p + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(800, 2200)
			h = h.clamp(Vector2(250, 250), deniz.boyut - Vector2(250, 250))
			if deniz.bolge_id(h) == ev and deniz.carpisma(h).itme == Vector2.ZERO:
				return h
		var bp: Vector2 = deniz.bolgede_nokta(ev, _rng)
		if bp != Vector2.INF:
			return bp
	return p + Vector2.from_angle(_rng.randf() * TAU) * 800.0


## G17: kaçakçı — gizli koy ile liman arasında gidip gelir.
func _gizli_hedef(k: Dictionary) -> Vector2:
	if deniz == null:
		return k.p
	var koya := not bool(k.get("koydan", false))
	k.koydan = koya
	var adaylar: Array = []
	for a in deniz.adalar:
		if (koya and str(a.get("tur", "")) == "gizli_koy") or (not koya and bool(a.liman)):
			adaylar.append(a)
	if adaylar.is_empty():
		return _rota_hedefi(k)
	var kp: Vector2 = k.p
	adaylar.sort_custom(func(a, b): return (a.merkez as Vector2).distance_to(kp) < (b.merkez as Vector2).distance_to(kp))
	var sec: Dictionary = adaylar[_rng.randi() % mini(4, adaylar.size())]
	if koya:
		return _kiyi_noktasi(sec)
	return _liman_onu(sec)


## G13: korsan hedefe vardı — kasaba limanıysa demirler, değilse yeni rota.
func hedefe_vardi(k: Dictionary) -> Vector2:
	if str(tur_veri(k).get("davranis", "avci")) == "rota" and str(k.get("hedef_liman", "")) != "":
		# G17: tüccar limana vardı — mal sattı
		k.altin = int(k.altin) + 30 + _rng.randi() % 50
		k.hedef_liman = ""
		istatistik.ticaret = int(istatistik.get("ticaret", 0)) + 1
	var ki := int(k.get("hedef_kasaba", -1))
	k.hedef_kasaba = -1
	if ki >= 0 and ki < kasaba_iskeleleri.size() and (k.p as Vector2).distance_to(kasaba_iskeleleri[ki]) < 90.0 \
			and ziyaretciler(ki).size() < LIMAN_ZIYARETCI_MAKS:
		demirle(k, ki)
		return k.p
	return yeni_hedef(k)


func demirle(k: Dictionary, ki: int) -> void:
	k.son_kasaba = ki
	k.demir = {"kasaba": ki, "gecen": 0.0, "sure": DEMIR_SN}
	k.p = kasaba_iskeleleri[ki]
	k.hedef = k.p
	k.takipte = false
	istatistik.demir += 1


func demirde(k: Dictionary) -> bool:
	return k.has("demir") and not (k.demir as Dictionary).is_empty()


## Demirliyse süreyi işletir; süre dolunca alışveriş + yola çıkış. Dönüş: hâlâ demirli mi.
func demir_isle(k: Dictionary, dt: float) -> bool:
	if not demirde(k):
		return false
	k.demir.gecen = float(k.demir.gecen) + dt
	if float(k.demir.gecen) >= float(k.demir.sure):
		limandan_ayril(k)
		return false
	return true


func limandan_ayril(k: Dictionary) -> void:
	k.demir = {}
	k.son_ziyaret = gun
	alisveris(k, int(k.get("son_kasaba", -1)))
	istatistik.ziyaret += 1
	k.bekleme = maxf(float(k.bekleme), 8.0)
	k.hedef = yeni_hedef(k)


## Kasabada demirli (karaya inmiş) korsanlar.
func ziyaretciler(ki: int) -> Array:
	var l: Array = []
	for k in liste:
		if aktif(k) and demirde(k) and int(k.demir.kasaba) == ki:
			l.append(k)
	return l


## Kaba hareket (hızlı simülasyon ve ekran dışı): hedefe doğru seyir, varınca yeni hedef.
func konum_isle(dt: float) -> void:
	for k in liste:
		if not aktif(k):
			continue
		soyut_adim(k, dt)


## G17: SOYUT SİMÜLASYON adımı (uzaktaki gemi): düğümsüz, kovalama/saldırı kararı yok; rotada ilerler.
func soyut_adim(k: Dictionary, dt: float) -> void:
		k.bekleme = maxf(0.0, float(k.bekleme) - dt)
		if demir_isle(k, dt):
			return
		var f: Vector2 = (k.hedef as Vector2) - (k.p as Vector2)
		var adim := 60.0 * Dukkan.gemi_harita_hiz(k.gemi) * dt
		if f.length() <= adim + 30.0:
			k.p = k.hedef
			k.hedef = hedefe_vardi(k)
		else:
			k.aci = f.angle()
			k.p = (k.p as Vector2) + f.normalized() * adim
			if deniz != null:
				var c: Dictionary = deniz.carpisma(k.p)
				if c.itme != Vector2.ZERO:
					k.p = (k.p as Vector2) + c.itme
					k.hedef = yeni_hedef(k)


## Denge denemesi: gun_sayisi oyun gününü ekransız hızla simüle eder, özet istatistik döndürür.
func hizli_simule(gun_sayisi: int) -> Dictionary:
	var altin0 := toplam_altin()
	for g in gun_sayisi:
		for adim in 6:
			konum_isle(GUN_SN / 6.0)
			for k in liste:
				if float(k.batik) > 0.0:
					k.batik = float(k.batik) - GUN_SN / 6.0
					if float(k.batik) <= 0.0:
						_dogur(k)
		gun_isle()
	var sirali := siralama()
	var en: Dictionary = sirali[0] if not sirali.is_empty() else {}
	var guclar: Array = sirali.map(func(x): return guc_puani(x))
	var siniflar := {}
	for k in liste:
		if aktif(k):
			siniflar[str(k.gemi.sinif)] = int(siniflar.get(str(k.gemi.sinif), 0)) + 1
	return {"gun": gun, "en_buyuk": str(en.get("ad", "")), "en_seviye": int(en.get("seviye", 0)), "en_sinif": str(en.get("gemi", {}).get("sinif", "")),
		"en_galibiyet": int(en.get("kazandi", 0)), "aktif": sirali.size(), "siniflar": siniflar,
		"guc_max": guclar.max() if not guclar.is_empty() else 0.0, "guc_min": guclar.min() if not guclar.is_empty() else 0.0,
		"altin_once": altin0, "altin_sonra": toplam_altin(), "istatistik": istatistik.duplicate()}


## Korsanların toplam altını (enflasyon denetimi; tüccar/donanma kesesi tavanlıdır, sayılmaz).
func toplam_altin() -> int:
	var t := 0
	for k in liste:
		if korsan_mi(k):
			t += int(k.altin)
	return t


## Ün sırasına göre aktif korsanlar.
func siralama() -> Array:
	var l := liste.filter(func(x): return aktif(x) and korsan_mi(x))
	l.sort_custom(func(a, b): return float(a.un) > float(b.un))
	return l


## Türkçe belirtme hâli eki: "Kara Martı" → "Kara Martı'yı", "Demir Kanca" → "Demir Kanca'yı", "Tuzlu Diş" → "Tuzlu Diş'i".
static func ek_i(ad: String) -> String:
	var unlu := "aeıioöuü"
	var son := ""
	for i in range(ad.length() - 1, -1, -1):
		var c := ad[i].to_lower()
		if c == "I":
			c = "ı"
		if unlu.find(c) >= 0:
			son = c
			break
	var e: String = {"a": "ı", "ı": "ı", "e": "i", "i": "i", "o": "u", "u": "u", "ö": "ü", "ü": "ü"}.get(son, "i")
	var bitis := ad[ad.length() - 1].to_lower() if ad.length() > 0 else ""
	return ad + "'" + ("y" if unlu.find(bitis) >= 0 else "") + e


func _haber(metin: String, onemli: bool) -> void:
	haberler.push_front({"gun": gun, "metin": metin})
	if haberler.size() > 24:
		haberler.resize(24)
	haber.emit(metin, onemli)


# --- Oyuncuyla etkileşim -------------------------------------------------------------------------

## Oyuncu bu korsanı yendi. kalan_kadro: savaş sonundaki düşman kadrosu (ölen/baygın/rehin alınanlar düşer).
func oyuncu_yendi(k: Dictionary, rehin_adlari: Array, kalan_kadro: Array, ganimet: int) -> void:
	k.altin = maxi(0, int(k.altin) - ganimet)
	k.kaybetti = int(k.kaybetti) + 1
	var yeni: Array = []
	for u in k.kadro:
		var son: Dictionary = {}
		for c in kalan_kadro:
			if c.id == u.id:
				son = c
		if rehin_adlari.has(str(u.ad)):
			continue
		if not son.is_empty() and str(son.durum) == "olu":
			continue
		u.durum = "yarali"
		u.can = float(u.can_max) * 0.35
		yeni.append(u)
	k.kadro = yeni
	k.moral = maxf(0.0, float(k.moral) - 15.0)
	batir(k)
	var ku := float(tur_veri(k).get("kotu_un", 0))
	kotu_un = maxf(0.0, kotu_un + ku) if ku > 0.0 else maxf(0.0, kotu_un - 3.0)   # korsan batırmak kötü ünü biraz siler
	match tur(k):
		"tuccar":
			_haber("Kaptan (sen), %s yağmaladı! Donanma seni arıyor." % ek_i(str(k.ad)), true)
		"balikci":
			_haber("Kaptan (sen), zavallı %s batırdı! Halk öfkeli." % ek_i(str(k.ad)), true)
		"donanma":
			_haber("Kaptan (sen), %s batırdı! Artık donanmanın düşmanısın." % ek_i(str(k.ad)), true)
		_:
			_haber("Kaptan (sen), %s batırdı!" % ek_i(str(k.ad)), true)


## Oyuncu bu korsana yenildi ya da kaçtı.
func oyuncuyu_yendi(k: Dictionary) -> void:
	k.un = float(k.un) + 15.0
	k.altin = int(k.altin) + 40
	k.kazandi = int(k.kazandi) + 1
	(k.yendikleri as Array).push_front("Kaptan (sen)")
	if (k.yendikleri as Array).size() > 3:
		(k.yendikleri as Array).resize(3)
	_seviye_guncelle(k)
	_haber("%s seni püskürttü!" % k.ad, false)


# --- Kayıt ---------------------------------------------------------------------------------------

func kaydet() -> Dictionary:
	var l: Array = []
	for k in liste:
		var c: Dictionary = k.duplicate(true)
		c.p = [float((k.p as Vector2).x), float((k.p as Vector2).y)]
		c.hedef = [float((k.hedef as Vector2).x), float((k.hedef as Vector2).y)]
		l.append(c)
	return {"gun": gun, "haberler": haberler, "korsanlar": l, "istatistik": istatistik, "ad_sira": _ad_sira, "sonraki_no": _sonraki_no, "kotu_un": kotu_un}


func yukle(d: Dictionary) -> bool:
	var l: Array = d.get("korsanlar", [])
	if l.is_empty():
		return false
	liste.clear()
	for c in l:
		var k: Dictionary = c
		var p: Array = k.get("p", [0, 0])
		var h: Array = k.get("hedef", p)
		k.p = Vector2(float(p[0]), float(p[1]))
		k.hedef = Vector2(float(h[0]), float(h[1]))
		k.no = int(k.get("no", liste.size()))
		k.seviye = int(k.get("seviye", 1))
		k.guc = int(k.get("guc", 1))
		Rpg.adlari_tekillestir(k.get("kadro", []), _rng)
		liste.append(k)
	gun = int(d.get("gun", 0))
	haberler = d.get("haberler", [])
	var ist: Dictionary = d.get("istatistik", {})
	for a in ist:
		istatistik[a] = ist[a]
	_ad_sira = int(d.get("ad_sira", 0))
	kotu_un = float(d.get("kotu_un", 0.0))
	# G17: eski kayıt (yalnız korsanlar) → eksik türleri tamamla
	if _turler.is_empty():
		_turler = Dukkan._json("res://veri/gemi_turleri.json").get("turler", {})
	for t in _turler:
		if t == "korsan":
			continue
		var var_olan := liste.filter(func(x): return tur(x) == t).size()
		for i in maxi(0, int(_turler[t].get("hedef", 0)) - var_olan):
			liste.append(_tur_yeni(t))
	_sonraki_no = int(d.get("sonraki_no", liste.size()))
	return true


# =====================================================================================
# KORSANLAR / ÜN TABLOSU (limanda söylentici NPC'den ya da HUD tuşundan açılır)
# =====================================================================================

class KorsanTablosu extends Control:

	## G22: tam ekran ve opak — açıkken arkadaki dünya çizilmez
	var tam_ekran_opak := true
	const GG := preload("res://betikler/gemi_gorunum.gd")
	const Dk := preload("res://betikler/dukkan.gd")
	signal kapandi
	var sim: Node
	var oyuncu_ozet := {}
	var _zaman := 0.0
	var _kapat_r := Rect2()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _process(d: float) -> void:
		_zaman += d
		queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if _kapat_r.has_point(e.position) or e.position.y > size.y - 20:
				kapandi.emit()

	func _draw() -> void:
		var f := ThemeDB.fallback_font
		var g := size
		draw_rect(Rect2(Vector2.ZERO, g), Color(0.06, 0.04, 0.03, 1.0))
		draw_rect(Rect2(16, 16, g.x - 32, g.y - 32), Color(0.85, 0.65, 0.35), false, 2.0)
		draw_string(f, Vector2(36, 58), "KORSANLAR — Ün Tablosu  (gün %d)" % int(sim.gun), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 0.85, 0.45))
		_kapat_r = Rect2(Vector2(g.x - 176, 26), Vector2(140, 48))
		draw_rect(_kapat_r, Color(0.45, 0.2, 0.12))
		draw_rect(_kapat_r, Color(1, 0.85, 0.45), false, 2.0)
		draw_string(f, _kapat_r.position + Vector2(34, 33), "Kapat", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.95, 0.85))
		var basliklar := [["Kaptan", 130], ["Sv", 330], ["Gemi", 380], ["Tayfa", 520], ["Altın", 590], ["G/M", 670], ["Son yendiği", 740]]
		for b in basliklar:
			draw_string(f, Vector2(b[1], 100), b[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.85, 0.78, 0.65))
		var satirlar: Array = sim.siralama().duplicate()
		var y := 112.0
		var h := minf(46.0, (g.y - 150.0) / maxf(1.0, float(satirlar.size() + 1)))
		var oy_yazildi := false
		var sira := 1
		for k in satirlar:
			if not oy_yazildi and not oyuncu_ozet.is_empty() and float(oyuncu_ozet.get("un", 0)) >= float(k.un):
				_satir(y, h, sira, oyuncu_ozet, true)
				y += h
				sira += 1
				oy_yazildi = true
			_satir(y, h, sira, k, false)
			y += h
			sira += 1
		if not oy_yazildi and not oyuncu_ozet.is_empty():
			_satir(y, h, sira, oyuncu_ozet, true)
		# Haberler (sağ sütun)
		var hx := g.x - 360.0
		draw_rect(Rect2(hx - 12, 92, 340, g.y - 130), Color(0.15, 0.1, 0.06, 0.8))
		draw_string(f, Vector2(hx, 118), "Denizden haberler", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 0.85, 0.45))
		var hy := 146.0
		for hb in sim.haberler.slice(0, 12):
			var metin := "Gün %d: %s" % [int(hb.gun), str(hb.metin)]
			var satir_sayi := 0
			for parca in _sar(metin, 34):
				draw_string(f, Vector2(hx, hy), parca, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.93, 0.8))
				hy += 18
				satir_sayi += 1
			hy += 6
			if hy > g.y - 50:
				break

	func _sar(s: String, n: int) -> Array:
		var l: Array = []
		var satir := ""
		for k in s.split(" "):
			if (satir + " " + k).length() > n and satir != "":
				l.append(satir)
				satir = k
			else:
				satir = (satir + " " + k).strip_edges()
		if satir != "":
			l.append(satir)
		return l

	func _satir(y: float, h: float, sira: int, k: Dictionary, oyuncu: bool) -> void:
		var f := ThemeDB.fallback_font
		var r := Rect2(30, y, size.x - 410, h - 4)
		draw_rect(r, Color(0.25, 0.4, 0.2, 0.6) if oyuncu else (Color(0.2, 0.13, 0.08, 0.8) if sira % 2 == 0 else Color(0.16, 0.1, 0.06, 0.8)))
		var ty := y + h * 0.62
		var renk := Color(0.7, 1, 0.6) if oyuncu else Color(1, 0.93, 0.8)
		draw_string(f, Vector2(38, ty), "%d." % sira, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, renk)
		var gm: Dictionary = k.get("gemi", {})
		GG.ciz(self, gm, Vector2(92, y + h * 0.48), 0.0, minf(h / 60.0, 62.0 / maxf(1.0, GG.boyut(gm).x * 1.15)), _zaman, 0.0)
		draw_string(f, Vector2(130, ty), str(k.get("ad", "")), HORIZONTAL_ALIGNMENT_LEFT, 158, 17, renk)
		# Aşama C: tuttuğu liman sayısı (küçük sancak)
		var ls := int(k.get("liman_say", 0)) if oyuncu else (0 if sim == null or sim.limanlar == null else (sim.limanlar.liste as Array).filter(func(l): return str(l.korsan_id) == str(k.get("id", ""))).size())
		if ls > 0:
			var bp := Vector2(292, y + h * 0.5 - 12)
			draw_line(bp, bp + Vector2(0, 22), Color(0.4, 0.28, 0.15), 2.0)
			draw_colored_polygon(PackedVector2Array([bp, bp + Vector2(16, 4), bp + Vector2(0, 10)]), Color(1, 0.8, 0.2) if oyuncu else Color(0.9, 0.3, 0.25))
			draw_string(f, bp + Vector2(10, 22), str(ls), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, renk)
		draw_string(f, Vector2(330, ty), str(k.get("seviye", 1)), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, renk)
		draw_string(f, Vector2(380, ty), str(Dk.sinif(str(k.get("gemi", {}).get("sinif", "slup"))).ad), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, renk)
		draw_string(f, Vector2(520, ty), str((k.get("kadro", []) as Array).size()), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, renk)
		draw_string(f, Vector2(590, ty), str(int(k.get("altin", 0))), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.85, 0.4))
		draw_string(f, Vector2(670, ty), "%d/%d" % [int(k.get("kazandi", 0)), int(k.get("kaybetti", 0))], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, renk)
		var yen: Array = k.get("yendikleri", [])
		draw_string(f, Vector2(740, ty), str(yen[0]) if not yen.is_empty() else "—", HORIZONTAL_ALIGNMENT_LEFT, r.end.x - 745, 15, renk)
