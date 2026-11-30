extends RefCounted
## SATICI (G18, 30 Kasım) — HER SATICI YALNIZ KENDİ MALINI SATAR.
## Silahçı silah, zırhçı zırh, terzi kıyafet/şapka, kuyumcu tılsım, tersane ustası gemi/gövde/ambar/onarım, top dökümcüsü
## toplar, yelkenci yelken ve donanım, şifacı iksir/tedavi, meyhaneci tayfa + söylenti, rehin tüccarı rehin alım-satımı,
## tüccar ticaret malları. Veri: veri/satici_stok.json (türler, havuzlar, hizmetler, NPC eşlemesi) + veri/ada_temalari.json
## (tema fiyat/kategori çarpanları). Her satıcının KENDİ stok kaydı vardır (oyun.durum.saticilar[npc_id], kayda yazılır):
##   {tur, npc, tema, bolge, tohum, donem, stok: {"esya:celik_pala": 2, "hizmet:onarim": -1, ...}}
## Stok tohumla kurulur (aynı satıcı + aynı dönem → aynı stok), 'yenile_gun' günde bir tazelenir. Fiyatlar ada temasına
## ve deniz bölgesine göre değişir; bazı ürünler yalnız bazı temalarda/bölgelerde bulunur.
## Mantık saf (static): oyuncu (oyun.gd) ve AI korsanlar (ai_alisveris) aynı stok ve fiyatla alır.

const Dukkan := preload("res://betikler/dukkan.gd")
const Ticaret := preload("res://betikler/ticaret.gd")

static var _veri := {}
static var _tema := {}


static func veri() -> Dictionary:
	if _veri.is_empty():
		_veri = Dukkan._json("res://veri/satici_stok.json")
	return _veri


static func tema_verisi() -> Dictionary:
	if _tema.is_empty():
		_tema = Dukkan._json("res://veri/ada_temalari.json")
	return _tema


static func tema(id: String) -> Dictionary:
	return tema_verisi().get("temalar", {}).get(id, tema_verisi().get("temalar", {}).get("balikci_koyu", {}))


static func turler() -> Dictionary:
	return veri().get("turler", {})


static func tur_adi(tur: String) -> String:
	return str(turler().get(tur, {}).get("ad", "Satıcı"))


static func sekme_adi(tur: String) -> String:
	return str(turler().get(tur, {}).get("sekme", "Mallar"))


static func hizmet(id: String) -> Dictionary:
	return veri().get("hizmetler", {}).get(id, {})


## NPC satıcı mı, hangi tür? Önce veri/satici_stok.json 'npc' eşlemesi, sonra kasaba verisindeki npcler[].satici.
static func npc_turu(npc_id: String, kasaba_veri: Dictionary = {}) -> String:
	var e: Dictionary = veri().get("npc", {}).get(npc_id, {})
	if not e.is_empty():
		return str(e.get("tur", ""))
	for n in kasaba_veri.get("npcler", []):
		if str(n.get("id", "")) == npc_id:
			return str(n.get("satici", ""))
	return ""


## Satıcının stok kaydını verir (yoksa kurar, süresi geçtiyse tazeler).
static func kayit(saticilar: Dictionary, npc_id: String, tur: String, tema_id: String, bolge: String, gun: int, tohum := 1) -> Dictionary:
	var k: Dictionary = saticilar.get(npc_id, {})
	if k.is_empty() or str(k.get("tur", "")) != tur:
		k = {"tur": tur, "npc": npc_id, "tema": tema_id, "bolge": bolge, "tohum": tohum, "donem": -1, "stok": {}}
		saticilar[npc_id] = k
	yenile(k, gun)
	return k


static func donem(gun: int) -> int:
	return int(floor(float(gun) / float(maxi(1, int(veri().get("yenile_gun", 3))))))


## Gün geçtiyse stoğu tazeler. Tazelendiyse true.
static func yenile(k: Dictionary, gun: int) -> bool:
	var d := donem(gun)
	if int(k.get("donem", -1)) == d:
		return false
	k.donem = d
	stok_kur(k)
	return true


static func havuz(tur: String, npc_id: String) -> Array:
	var l: Array = (turler().get(tur, {}).get("havuz", []) as Array).duplicate()
	l.append_array(veri().get("npc", {}).get(npc_id, {}).get("ek", []))
	return l


## Stoğu tohum + dönemle kurar: tema/bölge kısıtları, bulunma olasılığı, adet aralığı.
static func stok_kur(k: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s|%d|%d" % [str(k.npc), int(k.get("tohum", 1)), int(k.get("donem", 0))])
	var stok := {}
	for s in havuz(str(k.tur), str(k.npc)):
		var temalar: Array = s.get("temalar", [])
		var bolgeler: Array = s.get("bolgeler", [])
		if not temalar.is_empty() and not temalar.has(str(k.tema)):
			continue
		if not bolgeler.is_empty() and not bolgeler.has(str(k.bolge)):
			continue
		if rng.randf() > float(s.get("olasilik", 1.0)):
			continue
		var a: Array = s.get("adet", [1, 1])
		var adet := -1 if int(a[0]) < 0 else rng.randi_range(int(a[0]), int(a[1]))
		var anah := str(s.k)
		if anah == "mal:*":
			for m in Ticaret.mallar():
				stok["mal:" + str(m.id)] = -1
			continue
		if adet == 0:
			continue
		stok[anah] = adet
	k.stok = stok


## "esya:celik_pala" → ["esya", "celik_pala"]
static func ayir(anah: String) -> Array:
	var i := anah.find(":")
	return [anah.substr(0, i), anah.substr(i + 1)] if i >= 0 else [anah, ""]


static func kategori(anah: String) -> String:
	var p := ayir(anah)
	if p[0] == "esya":
		return "esya_" + str(Dukkan.esya(str(p[1])).get("yuva", ""))
	return str(p[0])


## Tema × bölge × kategori fiyat çarpanı.
static func carpan(k: Dictionary, anah: String) -> float:
	var t := tema(str(k.get("tema", "")))
	var c := float(t.get("fiyat", 1.0)) * float(veri().get("bolge_carpani", {}).get(str(k.get("bolge", "")), 1.0))
	c *= float(t.get("kategori", {}).get(kategori(anah), 1.0))
	return c


## Satıcıdaki fiyat. mal için liman_no/gun ticaret fiyatı (Ticaret.alis) temel alınır.
static func fiyat(k: Dictionary, anah: String, g: Dictionary, liman_no := 0, gun := 0) -> int:
	var p := ayir(anah)
	var taban := 0
	match str(p[0]):
		"hizmet":
			taban = int(hizmet(str(p[1])).get("fiyat", 0))
		"mal":
			taban = Ticaret.alis(str(p[1]), liman_no, gun)
		_:
			taban = Dukkan.fiyat(str(p[0]), str(p[1]), g)
	return int(round(float(taban) * carpan(k, anah)))


static func adet(k: Dictionary, anah: String) -> int:
	return int(k.get("stok", {}).get(anah, 0))


static func var_mi(k: Dictionary, anah: String) -> bool:
	var a := adet(k, anah)
	return a == -1 or a > 0


static func dus(k: Dictionary, anah: String) -> void:
	var a := adet(k, anah)
	if a > 0:
		k.stok[anah] = a - 1


## Satıcının gösterilecek satırları (havuz sırasıyla): [{k, tur, id, adet}] — tükenenler de (adet 0) görünür.
static func satirlar(k: Dictionary) -> Array:
	var l: Array = []
	for anah in k.get("stok", {}):
		var p := ayir(str(anah))
		l.append({"k": str(anah), "tur": p[0], "id": p[1], "adet": int(k.stok[anah])})
	return l


## Satıcının sattığı ürün türleri (deneme: silahçıda zırh yok vb.)
static func kategoriler(k: Dictionary) -> Array:
	var l: Array = []
	for anah in k.get("stok", {}):
		var c := kategori(str(anah))
		if not l.has(c):
			l.append(c)
	return l


## G13 + G18: AI korsan limandaki bir satıcıdan alışveriş eder (yalnız o satıcının stoğundan, aynı fiyatla).
## istekler: kişiliğin harcama sırası (dunya_sim.kisilik(k).harcama: silah|zirh|sapka|ceket|tilsim|sinif|murettebat|
## top_sayi|top_kalite|ambar|yelken|govde|<gemi eşyası id>). Dönüş: alınanlar [{k, fiyat}].
static func ai_alisveris(korsan: Dictionary, k: Dictionary, istekler: Array, rng: RandomNumberGenerator, kolay := false, yedek := 50, en_cok := 2) -> Array:
	var alinan: Array = []
	var g: Dictionary = korsan.get("gemi", {})
	var oran := 1.25 if kolay else 1.0
	for istek in istekler:
		if alinan.size() >= en_cok:
			break
		var anah := _ai_aday(korsan, k, str(istek), rng)
		if anah == "":
			continue
		var f := int(fiyat(k, anah, g) * oran)
		if int(korsan.get("altin", 0)) - f < yedek:
			continue
		var p := ayir(anah)
		korsan.altin = int(korsan.altin) - f
		dus(k, anah)
		if p[0] == "murettebat":
			if not korsan.has("kadro"):
				korsan.kadro = []
			(korsan.kadro as Array).append(Dukkan.yeni_uye(str(p[1]), rng))
		else:
			Dukkan.uygula(str(p[0]), str(p[1]), g, korsan.get("kaptan", {}) if p[0] == "esya" else {})
		alinan.append({"k": anah, "fiyat": f})
	return alinan


static func _ai_aday(korsan: Dictionary, k: Dictionary, istek: String, rng: RandomNumberGenerator) -> String:
	var g: Dictionary = korsan.get("gemi", {})
	match istek:
		"silah", "zirh", "sapka", "ceket", "tilsim":
			var simdi := Dukkan.esya(str(korsan.get("kaptan", {}).get("kusanilan", {}).get(istek, "")))
			var sv := int(simdi.get("seviye", 0))
			var en := ""
			var en_sv := 99
			for anah in k.get("stok", {}):
				var p := ayir(str(anah))
				if p[0] != "esya" or not var_mi(k, str(anah)):
					continue
				var e := Dukkan.esya(str(p[1]))
				if str(e.get("yuva", "")) == istek and int(e.seviye) > sv and int(e.seviye) < en_sv:
					en = str(anah)
					en_sv = int(e.seviye)
			return en
		"sinif":
			if var_mi(k, "sinif:") and Dukkan.engel("sinif", "", g) == "" and (korsan.get("kadro", []) as Array).size() >= Dukkan.gemi_kadro(g) - 1:
				return "sinif:"
		"murettebat":
			if Dukkan.engel("murettebat", "", g, {}, (korsan.get("kadro", []) as Array).size()) != "":
				return ""
			var adaylar: Array = []
			for anah in k.get("stok", {}):
				if str(anah).begins_with("murettebat:") and var_mi(k, str(anah)):
					adaylar.append(str(anah))
			return "" if adaylar.is_empty() else str(adaylar[rng.randi() % adaylar.size()])
		"top_sayi", "top_kalite", "ambar", "yelken", "govde":
			var anah := "yukseltme:" + istek
			if var_mi(k, anah) and Dukkan.engel("yukseltme", istek, g) == "":
				return anah
		_:
			var anah := "gemi_esya:" + istek
			if var_mi(k, anah) and Dukkan.engel("gemi_esya", istek, g) == "":
				return anah
	return ""
