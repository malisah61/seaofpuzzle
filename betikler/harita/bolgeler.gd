extends RefCounted
## DENİZ BÖLGELERİ (G15) — veri/bolgeler.json. Eski başlangıç alanı (ESKI_ALAN) her zaman "tropik";
## gerisi Voronoi çapalarıyla bölünür. Çapalar dünya tohumuyla ±1200 px oynatılır ve sınırlar düşük frekanslı
## sinüs gürültüsüyle kıvrılır: aynı tohum → aynı bölge haritası. Sorgu ucuzdur (6 çapa), yine de deniz.gd
## sonuçları 500 px'lik ızgarada önbelleğe alır (bölge tonu dokusu ve hızlı sorgu için).

const ESKI_ALAN := Rect2(0, 0, 10500, 8000)

var veri := {}
var capalar: Array = []   # [{bolge, p: Vector2}]
var _a := 0.0
var _b := 0.0


func kur(tohum: int) -> void:
	var f := FileAccess.get_file_as_string("res://veri/bolgeler.json")
	var j = JSON.parse_string(f)
	veri = j if j is Dictionary else {}
	var rng := RandomNumberGenerator.new()
	rng.seed = tohum * 7919 + 17
	capalar.clear()
	for c in veri.get("capalar", []):
		var p := Vector2(float(c.p[0]), float(c.p[1]))
		if str(c.bolge) != "tropik":
			p += Vector2(rng.randf_range(-1200, 1200), rng.randf_range(-1200, 1200))
		capalar.append({"bolge": str(c.bolge), "p": p})
	_a = rng.randf() * TAU
	_b = rng.randf() * TAU


func bolge_id(p: Vector2) -> String:
	if ESKI_ALAN.has_point(p):
		return "tropik"
	# Kıvrık sınır: sorgu noktası sinüs gürültüsüyle kaydırılır
	var q := p + Vector2(sin(p.y * 0.00031 + _a) * 900.0 + sin(p.y * 0.0011 + _b) * 250.0,
		cos(p.x * 0.00027 + _b) * 900.0 + sin(p.x * 0.0013 + _a) * 250.0)
	var en := "acik"
	var mes := INF
	for c in capalar:
		var d := q.distance_squared_to(c.p)
		if d < mes:
			mes = d
			en = c.bolge
	return en


func bolge(id: String) -> Dictionary:
	return veri.get("bolgeler", {}).get(id, {})


func ad(id: String) -> String:
	return str(bolge(id).get("ad", id))


func deger(id: String, alan: String, varsayilan := 1.0) -> float:
	return float(bolge(id).get(alan, varsayilan))


func ton(id: String) -> Color:
	var t: Array = bolge(id).get("ton", [0, 0, 0, 0])
	return Color(float(t[0]), float(t[1]), float(t[2]), float(t[3]))


func idler() -> Array:
	return veri.get("bolgeler", {}).keys()


## Ağırlıklı seçim (sözlük {anahtar: ağırlık}).
static func agirlikli(agirlik: Dictionary, rng: RandomNumberGenerator) -> String:
	var top := 0.0
	for k in agirlik:
		top += float(agirlik[k])
	var z := rng.randf() * top
	for k in agirlik:
		z -= float(agirlik[k])
		if z <= 0.0:
			return str(k)
	return str(agirlik.keys()[0]) if not agirlik.is_empty() else ""
