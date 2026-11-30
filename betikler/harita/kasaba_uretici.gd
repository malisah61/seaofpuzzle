extends RefCounted
## KASABA ÜRETİCİ (G16, 30 Kasım) — büyük açık dünyadaki yerleşim adaları için tohumlu kasaba verisi.
## Dönen sözlük veri/kasabalar.json'daki bir kasaba girdisiyle AYNI ŞEMADADIR; kasaba.gd onu doğrudan kurar:
##   {ad, merkez [x,y], boyut [w,h] (karo), tohum, tema, bolge, tur, yollar, meydan, binalar, npcler, npc_hedef, uretilen}
## Girdi (dünya kolu / deniz.gd ada kaydı): {tohum: int, tur: "koy"|"sehir"|"kale"|"gizli_koy",
##   bolge: "tropik"|"acik_okyanus"|"sisli"|"korsan"|"donanma", ad: String, merkez: Vector2}
## Kural: aynı tohum → aynı kasaba. Tema (veri/ada_temalari.json) türe ve bölgeye göre seçilir; binalar, renk tonu,
## zemin, ağaçlar, halk rolleri, satıcı türleri ve fiyat çarpanları temadan gelir. Satıcılar (G18) npcler'de
## {id, x, y, ad, satici: tür, palet} olarak durur; konuşmaları kasaba.gd diyaloglari_kaydet ile üretilir.
## Bağlarken: adanın dikdörtgeni boyut × 64 px olmalı (deniz.gd _ada w_zorla/h_zorla), iskele sağ kenarda orta satırda.

const Satici := preload("res://betikler/satici.gd")

const SATICI_SAYISI := {"sehir": 8, "kale": 6, "koy": 4, "gizli_koy": 3}
const ALETLER := {"silahci": "kilic", "zirhci": "cekic", "terzi": "kese", "kuyumcu": "kese", "tersane": "cekic", "top_dokumcu": "cekic",
	"yelkenci": "durbun", "eczaci": "kupa", "meyhaneci": "kupa", "rehin_tuccari": "kese", "tuccar": "kese"}


static func tema_sec(tur: String, bolge: String) -> String:
	var tv := Satici.tema_verisi()
	if tur == "koy" and tv.get("bolge_tema", {}).has(bolge):
		return str(tv.bolge_tema[bolge])
	return str(tv.get("tur_tema", {}).get(tur, "balikci_koyu"))


static func uret(ada: Dictionary) -> Dictionary:
	var tv := Satici.tema_verisi()
	var tohum := int(ada.get("tohum", 1))
	var tur := str(ada.get("tur", "koy"))
	if not SATICI_SAYISI.has(tur):
		tur = "koy"
	var bolge := str(ada.get("bolge", "tropik"))
	var tema_id := tema_sec(tur, bolge)
	var tema := Satici.tema(tema_id)
	var rng := RandomNumberGenerator.new()
	rng.seed = tohum * 104729 + 7
	var bo: Array = tv.get("boyutlar", {}).get(tur, [12, 9])
	var w := int(bo[0])
	var h := int(bo[1])
	# Dünya adasının kendi boyu verildiyse (G15 bağlantısı) kasaba ona oturur: ada dikdörtgeni = boyut × 64 px
	var zorla = ada.get("boyut", null)
	if zorla is Array and zorla.size() == 2:
		w = clampi(int(zorla[0]), 8, 18)
		h = clampi(int(zorla[1]), 6, 12)
	var yol_y := int(floor(h / 2.0))
	var cx := int(floor(w / 2.0))
	var ad := str(ada.get("ad", ""))
	if ad == "":
		var adlar: Array = tv.get("kasaba_adlari", ["Martı"])
		ad = "%s %s" % [str(adlar[rng.randi() % adlar.size()]), str(tema.get("unvan", "Köyü"))]
	var m = ada.get("merkez", Vector2.ZERO)
	var merkez: Array = [float(m.x), float(m.y)] if m is Vector2 else [float(m[0]), float(m[1])]
	var yollar: Array = [[1, yol_y, w - 2, 1]]
	if h - yol_y - 2 >= 2:
		yollar.append([mini(cx + 2, w - 3), yol_y + 1, 1, h - yol_y - 2])
	var meydan: Array = [cx - 1, yol_y - 1, 3, 3]
	# Satıcı yuvaları: yolun üstü (meydan sütunları hariç), sonra yolun altı
	var ust: Array = []
	var x := 1.9
	while x <= w - 1.8:
		if x < cx - 1.4 or x > cx + 2.4:
			ust.append(Vector2(x, yol_y - 0.6))
		x += 2.6
	var alt: Array = []
	if h >= 8:
		x = 2.2
		while x <= w - 2.0:
			if absf(x - (cx + 2.5)) > 1.2:
				alt.append(Vector2(x, yol_y + 2.4))
			x += 2.8
	var yuvalar: Array = ust + alt
	var saticilar: Array = (tema.get("saticilar", ["meyhaneci", "tuccar"]) as Array).duplicate()
	var n_sat: int = mini(int(SATICI_SAYISI[tur]), mini(saticilar.size(), yuvalar.size()))
	var binalar: Array = []
	var npcler: Array = []
	var sb: Dictionary = tv.get("satici_binalari", {})
	var sa: Dictionary = tv.get("satici_adlari", {})
	for i in n_sat:
		var st := str(saticilar[i])
		var y: Vector2 = yuvalar[i]
		var bil: Array = sb.get(st, ["yapi_18", ""])
		binalar.append({"gorsel": str(bil[0]), "ad": str(bil[1]), "x": snappedf(y.x, 0.1), "y": snappedf(y.y, 0.1), "olcek": snappedf(rng.randf_range(0.95, 1.12), 0.01)})
		var adlar: Array = sa.get(st, ["Satıcı"])
		npcler.append({"id": "s%d_%s" % [tohum, st], "x": snappedf(y.x, 0.1), "y": snappedf(y.y + 0.9, 0.1), "ad": str(adlar[rng.randi() % adlar.size()]),
			"satici": st, "palet": _palet(rng, st)})
	# Konutlar: alt sıra (yoldan uzak) + kalan üst yuvalar
	var konut: Array = tema.get("konut", ["yapi_18"])
	var kx := 1.6
	var alt_y := float(h) - 1.2
	if alt.is_empty() or h - (yol_y + 2.4) >= 2.6:
		while kx <= w - 1.6:
			if absf(kx - (cx + 2.5)) > 1.0:
				binalar.append({"gorsel": str(konut[rng.randi() % konut.size()]), "ad": "", "x": snappedf(kx, 0.1), "y": snappedf(alt_y, 0.1), "olcek": snappedf(rng.randf_range(0.85, 1.0), 0.01)})
			kx += rng.randf_range(2.6, 3.3)
	for i in range(n_sat, yuvalar.size()):
		if rng.randf() < 0.6:
			var y: Vector2 = yuvalar[i]
			binalar.append({"gorsel": str(konut[rng.randi() % konut.size()]), "ad": "", "x": snappedf(y.x, 0.1), "y": snappedf(y.y, 0.1), "olcek": snappedf(rng.randf_range(0.85, 1.0), 0.01)})
	return {"ad": ad, "merkez": merkez, "boyut": [w, h], "tohum": tohum, "tema": tema_id, "bolge": bolge, "tur": tur, "uretilen": true,
		"yollar": yollar, "meydan": meydan, "binalar": binalar, "npcler": npcler,
		"npc_hedef": int(tv.get("npc_hedef", {}).get(tur, 10)), "koylu": 0}


static func _palet(rng: RandomNumberGenerator, tur: String) -> Dictionary:
	var r := func(s: float, v: float) -> Array:
		var c := Color.from_hsv(rng.randf(), s, v)
		return [snappedf(c.r, 0.01), snappedf(c.g, 0.01), snappedf(c.b, 0.01)]
	var tenler := [[0.96, 0.8, 0.64], [0.9, 0.7, 0.54], [0.78, 0.57, 0.42], [0.62, 0.44, 0.31]]
	var saclar := [[0.1, 0.08, 0.06], [0.35, 0.2, 0.08], [0.82, 0.82, 0.8], [0.55, 0.25, 0.1]]
	var etek := rng.randf() < 0.4
	return {"ten": tenler[rng.randi() % tenler.size()], "sac": saclar[rng.randi() % saclar.size()], "gomlek": r.call(0.2, 0.92), "yelek": r.call(0.6, 0.6),
		"pantolon": r.call(0.35, 0.38), "sapka": r.call(0.6, 0.7), "sapka_tur": ["yok", "bandana", "fes", "uckose"][rng.randi() % 4],
		"sakal": not etek and rng.randf() < 0.5, "alet": str(ALETLER.get(tur, "kese")), "etek": etek}
