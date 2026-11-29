extends RefCounted
## GEMİ GÖRÜNÜMÜ (G6) — katmanlı, parçalı gemi çizimi ve gemi İÇ SAHNESİ.
## Gemi verisi (oyuncu: oyun.durum.gemi, AI korsan: dunya_sim kaydı .gemi) dukkan.gd şemasındadır:
##   {sinif: sandal|slup|brigantin|kalyon, govde, yelken, top_sayi, top_kalite, ambar, esyalar: [...], renk, bayrak}
## Katmanlar (alttan üste): gölge → gövde (sınıfa göre boy/şekil, gövde seviyesiyle büyür) → zırh kaplama → güverte
## → ambar sandıkları / revir → toplar (top_sayi kadar, kaliteye göre renk) → mahmuz → direkler + yelkenler
## (sınıfın direk sayısı, yelken seviyesine göre kumaş) → gözcü sepeti → bayrak/sancak → fener (parlar).
## Eşya takılınca ilgili katman açılır; sınıf yükselince gemi büyür. Sprite Atölye'den varliklar/uretilen/gemiler/
## <sinif>.png (tepeden, pruva sağa) gelirse gövde katmanı yerine o çizilir, diğer katmanlar üstüne biner.
## İç sahne (GemiIc): yandan kesit — üst güverte, top güvertesi, alt kat (kaptan kamarası, revir, ambar). Mürettebat
## görev yerinde (topçu topta, dümenci dümende, cerrah revirde, gözcü direkte, casus ambarda...), baygın/yaralılar revirde
## yatar, rehineler ambarda kafeste. İki katman: zemin (gövde, kat, duvar) bir kez; nesneler + karakterler Y-sıralı.

const V := preload("res://betikler/varlik.gd")
const Dukkan := preload("res://betikler/dukkan.gd")
const Karakter := preload("res://betikler/karakter.gd")
const Rpg := preload("res://betikler/durum/rpg.gd")

const AHSAP := Color(0.52, 0.33, 0.18)
const AHSAP_KOYU := Color(0.3, 0.18, 0.09)
const GUVERTE := Color(0.78, 0.6, 0.38)
const KALITE_RENK := [Color(0.16, 0.16, 0.18), Color(0.72, 0.5, 0.22), Color(0.92, 0.76, 0.25)]
const YELKEN_RENK := [Color(0.86, 0.8, 0.66), Color(0.93, 0.9, 0.8), Color(0.98, 0.97, 0.93), Color(1, 1, 1)]


static func _renk(v, varsayilan: Color) -> Color:
	if v is Color:
		return v
	if v is Array and (v as Array).size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]))
	return varsayilan


static func esyali(g: Dictionary, id: String) -> bool:
	return (g.get("esyalar", []) as Array).has(id)


## Geminin dünya boyu (uzunluk, genişlik) px: sınıf boyu × gövde seviyesi (her seviye +%4).
static func boyut(g: Dictionary) -> Vector2:
	var s := Dukkan.sinif(str(g.get("sinif", "slup")))
	var b: Array = s.get("boy", [92, 32])
	var k := 1.0 + 0.04 * (float(g.get("govde", 1)) - 1.0)
	return Vector2(float(b[0]), float(b[1])) * k


# =====================================================================================
# TEPEDEN (deniz haritası) — pruva +X yönünde; ci.draw_set_transform ile döndürülür
# =====================================================================================

## p: dünya noktası, aci: yön (radyan, 0 = sağ), hasar_oran: 0 (sağlam) .. 1 (batık), ton: renk tonu (AI korsan)
static func ciz(ci: CanvasItem, g: Dictionary, p: Vector2, aci: float, olcek := 1.0, zaman := 0.0, hasar_oran := 0.0, saydam := 1.0) -> void:
	var b := boyut(g) * olcek
	var L := b.x
	var W := b.y
	var sall := sin(zaman * 2.0 + p.x * 0.01) * 0.035
	var a := Color(1, 1, 1, saydam)
	# Gölge
	ci.draw_set_transform(p + Vector2(5, 7) * olcek, aci + sall, Vector2.ONE)
	ci.draw_colored_polygon(_govde_noktalari(L, W), Color(0, 0, 0, 0.22 * saydam))
	ci.draw_set_transform(p, aci + sall, Vector2.ONE)
	var karar := Color(1, 1, 1).lerp(Color(0.55, 0.5, 0.48), hasar_oran)
	var u := V.uretilen("gemiler/%s.png" % str(g.get("sinif", "slup")))
	if u != null:
		ci.draw_texture_rect(u, Rect2(-L / 2.0, -W / 2.0 * 1.15, L, W * 1.15), false, karar * a)
	else:
		# Gövde: dış kaplama + renk şeridi + güverte tahtaları
		var dis := _govde_noktalari(L, W)
		ci.draw_colored_polygon(dis, AHSAP_KOYU * karar * a)
		var serit := _govde_noktalari(L * 0.95, W * 0.86)
		ci.draw_colored_polygon(serit, _renk(g.get("renk"), Color(0.25, 0.45, 0.8)).darkened(0.15) * karar * a)
		var ic := _govde_noktalari(L * 0.88, W * 0.72)
		ci.draw_colored_polygon(ic, GUVERTE * karar * a)
		var ad := maxi(3, int(W / 7.0))
		for i in range(1, ad):
			var y := -W * 0.36 + W * 0.72 * float(i) / ad
			ci.draw_line(Vector2(-L * 0.4, y), Vector2(L * 0.3, y), Color(0.55, 0.4, 0.24, 0.6 * saydam), 1.0)
		# Kıç kasarası (büyük gemilerde yükseltilmiş arka güverte)
		if int(Dukkan.sinif(str(g.get("sinif", "slup"))).get("sira", 1)) >= 2:
			ci.draw_rect(Rect2(-L * 0.44, -W * 0.3, L * 0.16, W * 0.6), Color(0.68, 0.5, 0.3) * karar * a)
			ci.draw_rect(Rect2(-L * 0.44, -W * 0.3, L * 0.16, W * 0.6), AHSAP_KOYU * a, false, 1.5)
	# Zırh kaplama: metal şerit + perçinler
	if esyali(g, "zirh_kaplama"):
		ci.draw_polyline(_kapali(_govde_noktalari(L * 1.02, W * 1.04)), Color(0.62, 0.65, 0.72, saydam), maxf(2.0, W * 0.09))
		for i in 8:
			var t := -0.38 + 0.76 * i / 7.0
			for s in [-1.0, 1.0]:
				ci.draw_circle(Vector2(L * t, s * W * 0.5), maxf(1.2, W * 0.035), Color(0.85, 0.87, 0.9, saydam))
	# Ambar sandıkları ve ambar kapağı
	if esyali(g, "sandiklar"):
		for i in 3:
			var cp := Vector2(-L * 0.18 + i * W * 0.24, W * (0.12 if i % 2 == 0 else -0.14))
			var cs := W * 0.2
			ci.draw_rect(Rect2(cp - Vector2(cs, cs) / 2.0, Vector2(cs, cs)), Color(0.62, 0.42, 0.2, saydam))
			ci.draw_rect(Rect2(cp - Vector2(cs, cs) / 2.0, Vector2(cs, cs)), Color(0.3, 0.18, 0.08, saydam), false, 1.2)
			ci.draw_line(cp - Vector2(cs, 0) / 2.0, cp + Vector2(cs, 0) / 2.0, Color(0.3, 0.18, 0.08, saydam), 1.0)
	if int(g.get("ambar", 0)) > 0:
		ci.draw_rect(Rect2(Vector2(L * 0.05, -W * 0.14), Vector2(W * 0.28, W * 0.28)), Color(0.35, 0.22, 0.1, saydam))
		ci.draw_rect(Rect2(Vector2(L * 0.05, -W * 0.14), Vector2(W * 0.28, W * 0.28)), Color(0.2, 0.12, 0.05, saydam), false, 1.5)
	if esyali(g, "revir_takimi"):
		var rp := Vector2(-L * 0.3, 0)
		ci.draw_rect(Rect2(rp - Vector2(5, 5) * olcek, Vector2(10, 10) * olcek), Color(0.95, 0.95, 0.92, saydam))
		ci.draw_rect(Rect2(rp - Vector2(1.2, 4) * olcek, Vector2(2.4, 8) * olcek), Color(0.85, 0.15, 0.15, saydam))
		ci.draw_rect(Rect2(rp - Vector2(4, 1.2) * olcek, Vector2(8, 2.4) * olcek), Color(0.85, 0.15, 0.15, saydam))
	# Toplar: iki bordaya dağıtılır, namlu dışa bakar
	var tn := int(g.get("top_sayi", 0))
	var kr: Color = KALITE_RENK[clampi(int(g.get("top_kalite", 1)) - 1, 0, 2)]
	for i in tn:
		var s := -1.0 if i % 2 == 0 else 1.0
		var sira := i / 2
		var adet := int(ceil(tn / 2.0))
		var x := -L * 0.3 + L * 0.58 * (float(sira) + 0.5) / maxf(1.0, float(adet))
		var tp := Vector2(x, s * W * 0.4)
		ci.draw_rect(Rect2(tp + Vector2(-3, -2.5 if s < 0 else -1.5) * olcek, Vector2(6, 4) * olcek), Color(0.35, 0.22, 0.1, saydam))
		ci.draw_line(tp, tp + Vector2(0, s * W * 0.22), kr * Color(1, 1, 1, saydam), maxf(2.5, 3.4 * olcek))
	# Pruva mahmuzu
	if esyali(g, "mahmuz"):
		ci.draw_colored_polygon(PackedVector2Array([Vector2(L * 0.48, -W * 0.08), Vector2(L * 0.66, 0), Vector2(L * 0.48, W * 0.08)]), Color(0.7, 0.72, 0.78, saydam))
	# Direkler ve yelkenler (sınıfın direk sayısı; yelken seviyesi kumaşı iyileştirir)
	var dn := int(Dukkan.sinif(str(g.get("sinif", "slup"))).get("direk", 1))
	var yl := clampi(int(g.get("yelken", 1)) - 1, 0, 3)
	var yr: Color = _renk(g.get("yelken_renk"), YELKEN_RENK[yl])
	var ruzgar := 1.0 + 0.06 * sin(zaman * 1.7 + p.y * 0.01)
	for i in dn:
		var mx := L * (0.1 if dn == 1 else (0.2 - 0.36 * float(i) / float(dn - 1)))
		var yg := W * (1.55 - 0.1 * i) * ruzgar          # seren boyu: yelken bordadan taşar
		var derin := W * 0.42                            # rüzgârla şişkinlik (pruvaya doğru)
		var yelken := PackedVector2Array()
		for k in 11:
			var t := -1.0 + 2.0 * k / 10.0
			yelken.append(Vector2(mx + derin * (1.0 - t * t), t * yg / 2.0))
		for k in range(10, -1, -1):
			var t := -1.0 + 2.0 * k / 10.0
			yelken.append(Vector2(mx - derin * 0.12 + derin * 0.18 * (1.0 - t * t), t * yg / 2.0))
		# gölge, kumaş, ışık (sol üstten) ve seren
		ci.draw_set_transform(p + Vector2(6, 8).rotated(0.0), aci + sall, Vector2.ONE)
		ci.draw_colored_polygon(yelken, Color(0, 0, 0, 0.16 * saydam))
		ci.draw_set_transform(p, aci + sall, Vector2.ONE)
		ci.draw_colored_polygon(yelken, yr * karar * Color(1, 1, 1, saydam))
		var isik := PackedVector2Array()
		for k in 6:
			var t := -1.0 + 1.0 * k / 5.0
			isik.append(Vector2(mx + derin * 0.75 * (1.0 - t * t), t * yg / 2.0 * 0.95))
		for k in range(5, -1, -1):
			var t := -1.0 + 1.0 * k / 5.0
			isik.append(Vector2(mx + derin * 0.25 * (1.0 - t * t), t * yg / 2.0 * 0.95))
		ci.draw_colored_polygon(isik, Color(1, 1, 1, 0.28 * saydam))
		ci.draw_polyline(yelken, yr.darkened(0.35) * Color(1, 1, 1, saydam), maxf(1.0, olcek * 1.2))
		if yl >= 3:
			ci.draw_line(Vector2(mx + derin * 0.55, -yg * 0.42), Vector2(mx + derin * 0.55, yg * 0.42), _renk(g.get("renk"), Color(0.25, 0.45, 0.8)), maxf(2.0, W * 0.07))
		elif yl == 0:
			ci.draw_rect(Rect2(Vector2(mx + derin * 0.3, yg * 0.12), Vector2(W * 0.18, W * 0.2)), Color(0.72, 0.62, 0.45, saydam))   # yamalı bez
		ci.draw_line(Vector2(mx, -yg / 2.0 - 2.0), Vector2(mx, yg / 2.0 + 2.0), AHSAP_KOYU * Color(1, 1, 1, saydam), maxf(2.0, 2.6 * olcek))
		ci.draw_circle(Vector2(mx, 0), maxf(2.5, W * 0.09), AHSAP_KOYU * Color(1, 1, 1, saydam))
		if i == 0 and esyali(g, "gozcu_sepeti"):
			ci.draw_arc(Vector2(mx, 0), W * 0.2, 0, TAU, 14, Color(0.45, 0.28, 0.12, saydam), maxf(2.0, W * 0.07))
	# Bayrak (kıç direğinde): sancak takılıysa büyük kurukafalı
	var br := _renk(g.get("bayrak"), Color(0.1, 0.1, 0.12))
	var bp := Vector2(-L * 0.46, 0)
	var dal := sin(zaman * 6.0 + p.x) * 2.0
	var bb := W * (0.5 if esyali(g, "sancak") else 0.3)
	ci.draw_line(bp, bp + Vector2(-W * 0.12, 0), AHSAP_KOYU * Color(1, 1, 1, saydam), 1.5)
	ci.draw_colored_polygon(PackedVector2Array([bp + Vector2(-W * 0.1, -bb * 0.4), bp + Vector2(-W * 0.1 - bb, -bb * 0.4 + dal), bp + Vector2(-W * 0.1 - bb, bb * 0.4 + dal), bp + Vector2(-W * 0.1, bb * 0.4)]), br * Color(1, 1, 1, saydam))
	if esyali(g, "sancak"):
		ci.draw_circle(bp + Vector2(-W * 0.1 - bb * 0.5, dal * 0.5), bb * 0.14, Color(0.95, 0.95, 0.9, saydam))
	# Fener (kıçta, parlar)
	if esyali(g, "fener"):
		var fp := Vector2(-L * 0.5, 0)
		var parla := 0.55 + 0.25 * sin(zaman * 4.0)
		ci.draw_circle(fp, W * 0.5, Color(1, 0.8, 0.3, 0.16 * parla * saydam))
		ci.draw_circle(fp, W * 0.13, Color(1, 0.85, 0.4, saydam))
	ci.draw_set_transform(Vector2.ZERO)


static func _govde_noktalari(L: float, W: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(L * 0.5, 0), Vector2(L * 0.34, -W * 0.42), Vector2(L * 0.1, -W * 0.5), Vector2(-L * 0.38, -W * 0.48),
		Vector2(-L * 0.5, -W * 0.36), Vector2(-L * 0.5, W * 0.36), Vector2(-L * 0.38, W * 0.48), Vector2(L * 0.1, W * 0.5),
		Vector2(L * 0.34, W * 0.42)])


static func _kapali(p: PackedVector2Array) -> PackedVector2Array:
	var k := p.duplicate()
	k.append(p[0])
	return k


## Çizimde açık olan katmanların listesi (deneme için): "govde", "top:N", "direk:N", "zirh", "fener", ...
static func katmanlar(g: Dictionary) -> Array:
	var l: Array = ["govde", "guverte", "top:%d" % int(g.get("top_sayi", 0)), "direk:%d" % int(Dukkan.sinif(str(g.get("sinif", "slup"))).get("direk", 1)), "bayrak"]
	var harita := {"zirh_kaplama": "zirh", "fener": "fener", "sancak": "sancak", "sandiklar": "sandik", "gozcu_sepeti": "gozcu", "revir_takimi": "revir", "mahmuz": "mahmuz"}
	for e in g.get("esyalar", []):
		if harita.has(e):
			l.append(harita[e])
	return l


# =====================================================================================
# YANDAN (savaş ekranı ve iç sahne dışı) — pruva yon yönünde (+1 sağ, -1 sol), p su hattı ortası
# =====================================================================================

static func yan_ciz(ci: CanvasItem, g: Dictionary, p: Vector2, olcek := 1.0, yon := 1.0, zaman := 0.0, hasar_oran := 0.0) -> void:
	var b := boyut(g) * olcek
	var L := b.x
	var H := b.y * 0.9
	var sall := sin(zaman * 1.8) * 0.03
	ci.draw_set_transform(p, sall * yon, Vector2(yon, 1))
	var karar := Color(1, 1, 1).lerp(Color(0.55, 0.5, 0.48), hasar_oran)
	# Gövde profili
	var govde := PackedVector2Array([Vector2(-L * 0.5, -H * 0.55), Vector2(L * 0.42, -H * 0.4), Vector2(L * 0.52, -H * 0.62),
		Vector2(L * 0.36, H * 0.15), Vector2(-L * 0.38, H * 0.3), Vector2(-L * 0.5, -H * 0.1)])
	ci.draw_colored_polygon(govde, AHSAP * karar)
	ci.draw_polyline(_kapali(govde), AHSAP_KOYU, 2.0)
	ci.draw_line(Vector2(-L * 0.49, -H * 0.35), Vector2(L * 0.45, -H * 0.24), _renk(g.get("renk"), Color(0.25, 0.45, 0.8)), maxf(2.0, H * 0.12))
	if esyali(g, "zirh_kaplama"):
		ci.draw_line(Vector2(-L * 0.42, H * 0.08), Vector2(L * 0.36, -H * 0.02), Color(0.66, 0.68, 0.75), maxf(2.0, H * 0.18))
	# Top delikleri
	var tn := int(ceil(int(g.get("top_sayi", 0)) / 2.0))
	var kr: Color = KALITE_RENK[clampi(int(g.get("top_kalite", 1)) - 1, 0, 2)]
	for i in tn:
		var x := -L * 0.32 + L * 0.62 * (float(i) + 0.5) / maxf(1.0, float(tn))
		ci.draw_rect(Rect2(Vector2(x - H * 0.08, -H * 0.14), Vector2(H * 0.16, H * 0.14)), Color(0.08, 0.05, 0.03))
		ci.draw_line(Vector2(x, -H * 0.07), Vector2(x, -H * 0.07) + Vector2(H * 0.05, H * 0.02), kr, maxf(1.5, H * 0.08))
	if esyali(g, "mahmuz"):
		ci.draw_colored_polygon(PackedVector2Array([Vector2(L * 0.38, H * 0.0), Vector2(L * 0.62, H * 0.06), Vector2(L * 0.36, H * 0.14)]), Color(0.7, 0.72, 0.78))
	# Direkler + yelkenler
	var dn := int(Dukkan.sinif(str(g.get("sinif", "slup"))).get("direk", 1))
	var yl := clampi(int(g.get("yelken", 1)) - 1, 0, 3)
	var yr: Color = _renk(g.get("yelken_renk"), YELKEN_RENK[yl])
	for i in dn:
		var mx := L * (0.05 if dn == 1 else (0.22 - 0.44 * float(i) / float(dn - 1)))
		var boy := H * (2.6 - 0.25 * absf(float(i) - (dn - 1) / 2.0))
		ci.draw_line(Vector2(mx, -H * 0.5), Vector2(mx, -H * 0.5 - boy), AHSAP_KOYU, maxf(2.0, H * 0.08))
		var sw := L * (0.26 if dn == 1 else 0.2)
		var sk := sin(zaman * 1.5 + i) * sw * 0.04
		for kat in 2:
			var y0 := -H * 0.6 - boy * (0.12 + 0.45 * kat)
			var yh := boy * 0.38
			var gen := sw * (1.0 - 0.25 * kat)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(mx - gen / 2.0, y0 - yh), Vector2(mx + gen / 2.0, y0 - yh),
				Vector2(mx + gen / 2.0 + sk + gen * 0.08, y0), Vector2(mx - gen / 2.0 + sk + gen * 0.08, y0)]), yr * karar)
		if i == 0 and esyali(g, "gozcu_sepeti"):
			ci.draw_rect(Rect2(Vector2(mx - H * 0.2, -H * 0.5 - boy - H * 0.05), Vector2(H * 0.4, H * 0.2)), Color(0.45, 0.28, 0.12))
	# Bayrak
	var mx0 := L * (0.05 if dn == 1 else 0.22)
	var top_y := -H * 0.5 - H * 2.6
	var bb := H * (0.55 if esyali(g, "sancak") else 0.35)
	var dal := sin(zaman * 6.0) * bb * 0.12
	ci.draw_colored_polygon(PackedVector2Array([Vector2(mx0, top_y), Vector2(mx0 - bb * 1.4, top_y + dal), Vector2(mx0 - bb * 1.4, top_y + bb + dal), Vector2(mx0, top_y + bb)]),
		_renk(g.get("bayrak"), Color(0.1, 0.1, 0.12)))
	if esyali(g, "sancak"):
		ci.draw_circle(Vector2(mx0 - bb * 0.7, top_y + bb * 0.45 + dal * 0.5), bb * 0.22, Color(0.95, 0.95, 0.9))
	if esyali(g, "fener"):
		var parla := 0.6 + 0.3 * sin(zaman * 4.0)
		ci.draw_circle(Vector2(-L * 0.5, -H * 0.75), H * 0.45, Color(1, 0.8, 0.3, 0.18 * parla))
		ci.draw_circle(Vector2(-L * 0.5, -H * 0.75), H * 0.12, Color(1, 0.85, 0.4))
	ci.draw_set_transform(Vector2.ZERO)


# =====================================================================================
# İÇ SAHNE — yandan kesit, üst kat saydamlaşır, mürettebat görev yerinde
# =====================================================================================

## Mürettebatın görev yerleri (istasyon adı). Sınıf → istasyon; ikinci dümenci gözcü olur.
static func istasyonlar(kadro: Array) -> Dictionary:
	var yer := {}
	var topcu_no := 0
	var dumenci_var := false
	var tayfa_no := 0
	for u in kadro:
		var d := str(u.get("durum", "saglam"))
		if d == "olu" or d == "esir":
			continue
		if d == "baygin" or (d == "yarali" and float(u.get("can", 0)) < float(u.get("can_max", 1)) * 0.35):
			yer[u.id] = "revir_yatak"
			continue
		match str(u.sinif):
			"topcu":
				yer[u.id] = "top:%d" % topcu_no
				topcu_no += 1
			"dumenci":
				yer[u.id] = "gozcu" if dumenci_var else "dumen"
				dumenci_var = true
			"cerrah":
				yer[u.id] = "revir"
			"casus":
				yer[u.id] = "ambar"
			"kilic_ustasi":
				yer[u.id] = "pruva"
			_:
				yer[u.id] = "guverte:%d" % tayfa_no
				tayfa_no += 1
	return yer


class GemiIc extends Control:
	const GG := preload("res://betikler/gemi_gorunum.gd")
	const Kar := preload("res://betikler/karakter.gd")
	const Dk := preload("res://betikler/dukkan.gd")
	const RpgS := preload("res://betikler/durum/rpg.gd")
	signal kapandi

	var gemi: Dictionary = {}
	var kaptan: Dictionary = {}
	var kadro: Array = []
	var rehineler: Array = []
	var saydam := 1.0          # dış kaplama saydamlığı (açılışta 1 → 0.12: üst kat/borda saydamlaşır)
	var _zaman := 0.0
	var _secili := ""
	var _yerler := {}          # id -> {p, istasyon, kat, faz}
	var _kapat_r := Rect2()
	var _yedek_r := Rect2()      # seçili mürettebat için "Yedeğe al / Savaşa al" tuşu (Aşama B kadro seçimi)
	var _govde_r := Rect2()
	var cizilen_karakter := 0  # deneme: son karede çizilen karakter sayısı

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	## Kadro/rehine değişince çağrılır: istasyonlar yeniden dağıtılır.
	func kur(g: Dictionary, kp: Dictionary, kd: Array, rh: Array) -> void:
		gemi = g
		kaptan = kp
		kadro = kd
		rehineler = rh
		_yerlesim()

	func _yerlesim() -> void:
		var ekran := size if size.x > 100 else Vector2(1280, 720)
		var sira := int(Dk.sinif(str(gemi.get("sinif", "slup"))).get("sira", 1))
		var L: float = [560.0, 760.0, 920.0, 1060.0][clampi(sira, 0, 3)]
		L = minf(L, ekran.x - 80)
		var H := 360.0 + 40.0 * sira
		_govde_r = Rect2(Vector2((ekran.x - L) / 2.0, ekran.y - H - 40), Vector2(L, H))
		_yerler.clear()
		var ist := GG.istasyonlar(kadro)
		var r := _govde_r
		var ust_y := r.position.y + r.size.y * 0.2
		var top_y := r.position.y + r.size.y * 0.52
		var alt_y := r.position.y + r.size.y * 0.84
		var tn := maxi(1, int(ceil(int(gemi.get("top_sayi", 2)) / 2.0)))
		for u in kadro:
			if not ist.has(u.id):
				continue
			var s: String = ist[u.id]
			var p := Vector2.ZERO
			var kat := 0
			if s.begins_with("top:"):
				var i := int(s.substr(4)) % tn
				p = Vector2(r.position.x + r.size.x * (0.3 + 0.5 * (i + 0.5) / tn) - 26, top_y)
				kat = 1
			elif s == "dumen":
				p = Vector2(r.position.x + r.size.x * 0.13, ust_y)
			elif s == "gozcu":
				p = Vector2(r.position.x + r.size.x * 0.55, r.position.y - 150.0 - 20.0 * sira)
				kat = -1
			elif s == "revir" or s == "revir_yatak":
				var yatak := 0
				for v in _yerler.values():
					if v.istasyon == "revir_yatak":
						yatak += 1
				p = Vector2(r.position.x + r.size.x * (0.4 + (0.07 * yatak if s == "revir_yatak" else -0.04)), alt_y)
				kat = 2
			elif s == "ambar":
				p = Vector2(r.position.x + r.size.x * 0.66, alt_y)
				kat = 2
			elif s == "pruva":
				p = Vector2(r.position.x + r.size.x * 0.82, ust_y)
			else:
				var i := int(s.substr(8))
				p = Vector2(r.position.x + r.size.x * (0.32 + 0.11 * (i % 5)), ust_y + 6.0 * (i % 2))
			_yerler[u.id] = {"p": p, "ev": p, "istasyon": s, "kat": kat, "faz": randf() * TAU, "hedef": p, "bekle": randf_range(0.5, 3.0)}
		_yerler["kaptan"] = {"p": Vector2(r.position.x + r.size.x * 0.2, alt_y), "ev": Vector2(r.position.x + r.size.x * 0.2, alt_y), "istasyon": "kamara", "kat": 2, "faz": 0.0,
			"hedef": Vector2(r.position.x + r.size.x * 0.2, alt_y), "bekle": 2.0}
		_kapat_r = Rect2(Vector2(ekran.x - 170, 20), Vector2(150, 54))

	## Üyenin şu anki istasyonu ("" yoksa). Deneme ve önizleme için.
	func istasyon(id: String) -> String:
		return str(_yerler.get(id, {}).get("istasyon", ""))

	func _process(delta: float) -> void:
		_zaman += delta
		saydam = move_toward(saydam, 0.12, delta * 1.6)
		# Basit boşta animasyonu: istasyon çevresinde kısa dolaşma (yatanlar ve gözcü yerinde kalır)
		for id in _yerler:
			var y: Dictionary = _yerler[id]
			if y.istasyon in ["revir_yatak", "gozcu"]:
				continue
			y.bekle -= delta
			if y.bekle <= 0.0:
				var men := 26.0 if y.istasyon.begins_with("guverte") or y.istasyon == "kamara" else 10.0
				y.hedef = y.ev + Vector2(randf_range(-men, men), 0)
				y.bekle = randf_range(1.5, 4.0)
			y.p = y.p.move_toward(y.hedef, delta * 28.0)
		queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if _kapat_r.has_point(e.position):
				kapandi.emit()
				return
			if _secili != "" and _yedek_r.has_point(e.position):
				yedek_degistir(_secili)
				return
			_secili = ""
			for id in _yerler:
				if (_yerler[id].p as Vector2).distance_to(e.position + Vector2(0, 24)) < 30.0:
					_secili = id

	func _draw() -> void:
		var ekran := size
		var f := ThemeDB.fallback_font
		# Gökyüzü + deniz
		draw_rect(Rect2(Vector2.ZERO, ekran), Color(0.55, 0.78, 0.92))
		draw_rect(Rect2(0, ekran.y * 0.55, ekran.x, ekran.y * 0.45), Color(0.2, 0.45, 0.66))
		var r := _govde_r
		var sira := int(Dk.sinif(str(gemi.get("sinif", "slup"))).get("sira", 1))
		# --- ZEMİN KATMANI: kesit gövde, katlar, odalar, direkler ---
		var govde := PackedVector2Array([r.position, Vector2(r.end.x + 40, r.position.y - 10), Vector2(r.end.x - 30, r.end.y - 40),
			Vector2(r.position.x + 60, r.end.y), Vector2(r.position.x - 10, r.position.y + r.size.y * 0.5)])
		draw_colored_polygon(govde, Color(0.24, 0.15, 0.08))
		var ic := PackedVector2Array()
		var mrk := r.get_center()
		for v in govde:
			ic.append(mrk + (v - mrk) * 0.94)
		draw_colored_polygon(ic, Color(0.42, 0.28, 0.16))
		var katlar := [0.2, 0.52, 0.84]
		for k in katlar.size():
			var y: float = r.position.y + r.size.y * katlar[k]
			draw_rect(Rect2(r.position.x + 10, y, r.size.x - 20, 10), Color(0.62, 0.45, 0.26))
			draw_rect(Rect2(r.position.x + 10, y + 10, r.size.x - 20, 4), Color(0.2, 0.12, 0.06))
		for i in 7:
			var x := r.position.x + r.size.x * (0.08 + 0.14 * i)
			draw_line(Vector2(x, r.position.y + r.size.y * 0.24), Vector2(x, r.end.y - 30), Color(0.3, 0.19, 0.1, 0.6), 4.0)
		# Odalar (alt kat): kaptan kamarası | revir | ambar | barut/erzak
		var alt_ust := r.position.y + r.size.y * 0.56
		var alt_h := r.size.y * 0.28
		var odalar := [["Kaptan Kamarası", 0.06, 0.28, Color(0.5, 0.2, 0.18, 0.35)], ["Revir", 0.3, 0.56, Color(0.85, 0.9, 0.85, 0.22)],
			["Ambar", 0.58, 0.86, Color(0.3, 0.22, 0.12, 0.4)], ["Barut", 0.88, 0.97, Color(0.15, 0.12, 0.1, 0.4)]]
		for o in odalar:
			var orr := Rect2(r.position.x + r.size.x * o[1], alt_ust, r.size.x * (o[2] - o[1]), alt_h)
			draw_rect(orr, o[3])
			draw_line(Vector2(orr.end.x, orr.position.y), Vector2(orr.end.x, orr.end.y), Color(0.25, 0.15, 0.07), 5.0)
			draw_string_outline(f, orr.position + Vector2(8, 20), o[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.7))
			draw_string(f, orr.position + Vector2(8, 20), o[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 0.92, 0.75))
		draw_string_outline(f, Vector2(r.position.x + 18, r.position.y + r.size.y * 0.52 - 8), "Top Güvertesi", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.7))
		draw_string(f, Vector2(r.position.x + 18, r.position.y + r.size.y * 0.52 - 8), "Top Güvertesi", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 0.92, 0.75))
		# Direkler (üst güverteden yukarı) ve yelkenler
		var dn := int(Dk.sinif(str(gemi.get("sinif", "slup"))).get("direk", 1))
		var yl := clampi(int(gemi.get("yelken", 1)) - 1, 0, 3)
		for i in dn:
			var mx := r.position.x + r.size.x * (0.55 if dn == 1 else (0.3 + 0.5 * float(i) / float(dn - 1)))
			var tepe := r.position.y - 200.0 - 20.0 * sira
			draw_line(Vector2(mx, r.position.y + r.size.y * 0.2), Vector2(mx, tepe), Color(0.3, 0.18, 0.08), 9.0)
			var sw := r.size.x * (0.3 if dn == 1 else 0.2)
			for kat in 2:
				var y0 := tepe + 30 + kat * 80
				draw_rect(Rect2(mx - sw / 2.0, y0, sw * (1.0 - 0.2 * kat), 62), GG.YELKEN_RENK[yl] * Color(1, 1, 1, 0.9))
			if i == 0 and (GG.esyali(gemi, "gozcu_sepeti") or _yerler.values().any(func(v): return v.istasyon == "gozcu")):
				draw_rect(Rect2(Vector2(mx - 28, tepe + 12), Vector2(56, 22)), Color(0.45, 0.28, 0.12))
		# Bayrak
		var bx := r.position.x + r.size.x * (0.55 if dn == 1 else 0.3)
		var bty := r.position.y - 200.0 - 20.0 * sira
		draw_colored_polygon(PackedVector2Array([Vector2(bx, bty), Vector2(bx - 70, bty + sin(_zaman * 5) * 6), Vector2(bx - 70, bty + 40), Vector2(bx, bty + 40)]),
			GG._renk(gemi.get("bayrak"), Color(0.1, 0.1, 0.12)))
		# --- NESNE KATMANI (Y-sıralı): toplar, dümen, yataklar, kafes, sandıklar, karakterler ---
		var nesneler: Array = []
		var top_y := r.position.y + r.size.y * 0.52
		var tn := maxi(1, int(ceil(int(gemi.get("top_sayi", 2)) / 2.0)))
		var kr: Color = GG.KALITE_RENK[clampi(int(gemi.get("top_kalite", 1)) - 1, 0, 2)]
		for i in tn:
			nesneler.append([top_y - 1, "top", Vector2(r.position.x + r.size.x * (0.3 + 0.5 * (i + 0.5) / tn), top_y), kr])
		nesneler.append([r.position.y + r.size.y * 0.2 - 1, "dumen", Vector2(r.position.x + r.size.x * 0.1, r.position.y + r.size.y * 0.2)])
		var alt_y := r.position.y + r.size.y * 0.84
		for i in 3:
			nesneler.append([alt_y - 2, "yatak", Vector2(r.position.x + r.size.x * (0.4 + 0.07 * i), alt_y)])
		nesneler.append([alt_y - 2, "kafes", Vector2(r.position.x + r.size.x * 0.76, alt_y)])
		nesneler.append([alt_y - 2, "masa", Vector2(r.position.x + r.size.x * 0.13, alt_y)])
		var sandik := 2 + (3 if GG.esyali(gemi, "sandiklar") else 0) + int(gemi.get("ambar", 0))
		for i in sandik:
			nesneler.append([alt_y - 3, "sandik", Vector2(r.position.x + r.size.x * (0.6 + 0.03 * (i % 4)) , alt_y - 22 * (i / 4))])
		if GG.esyali(gemi, "fener"):
			nesneler.append([r.position.y, "fener", Vector2(r.position.x + 6, r.position.y + 6)])
		for id in _yerler:
			var y: Dictionary = _yerler[id]
			nesneler.append([(y.p as Vector2).y, "kisi", id])
		nesneler.sort_custom(func(a, b): return a[0] < b[0])
		cizilen_karakter = 0
		for n in nesneler:
			_nesne_ciz(n)
		# Rehineler ambarda kafeste / zincirli
		for i in rehineler.size():
			var rp := Vector2(r.position.x + r.size.x * 0.73 + 22 * (i % 3), alt_y - 2 - 6 * (i / 3))
			var rh: Dictionary = rehineler[i].get("uyeden", {})
			Kar.ciz(self, "", rp, Vector2(-0.3, 1), 0.0, false, 0.85, _zaman + i, "", str(rh.get("palet", "dusman_tayfa")), float(rh.get("ton", 0.2)))
			cizilen_karakter += 1
			draw_line(rp + Vector2(-6, -14), rp + Vector2(6, -14), Color(0.6, 0.6, 0.65), 2.0)
		# Kafes parmaklıkları rehinelerin önünde
		var kp := Vector2(r.position.x + r.size.x * 0.76, alt_y)
		for i in 7:
			draw_line(kp + Vector2(-60 + i * 20, -70), kp + Vector2(-60 + i * 20, 4), Color(0.35, 0.35, 0.4), 3.0)
		draw_rect(Rect2(kp + Vector2(-64, -74), Vector2(128, 6)), Color(0.35, 0.35, 0.4))
		# Dış borda kaplaması: açılışta opak, sonra saydamlaşır (üst kat kalkar, içerisi görünür)
		if saydam > 0.13:
			draw_colored_polygon(ic, Color(0.5, 0.32, 0.18, saydam))
			for i in 8:
				var y := r.position.y + r.size.y * (0.1 + 0.11 * i)
				draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(0.3, 0.18, 0.09, saydam), 2.0)
		# Başlık, seçili kişi, kapat
		var s := Dk.sinif(str(gemi.get("sinif", "slup")))
		var baslik := "%s — %s  ·  Savaş kadrosu %d/%d (ayakta %d)  ·  Rehin %d/%d" % [str(s.get("ad", "")), "Gemi İçi", savas_listesi().size(), Dk.gemi_kadro(gemi), _ayakta(), rehineler.size(), Dk.gemi_ambar(gemi)]
		draw_rect(Rect2(12, 12, f.get_string_size(baslik, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 28, 74), Color(0.08, 0.05, 0.03, 0.72))
		draw_string_outline(f, Vector2(24, 48), baslik, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 7, Color(0.1, 0.06, 0.03))
		draw_string(f, Vector2(24, 48), baslik, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 0.9, 0.6))
		draw_string_outline(f, Vector2(24, 76), "Kişiye dokun: adı ve durumu", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(0.1, 0.06, 0.03))
		draw_string(f, Vector2(24, 76), "Kişiye dokun: adı, durumu; savaş kadrosuna al ya da yedeğe ayır", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.95, 0.85))
		# Yedekler: başlarında "YEDEK" rozeti
		for u in kadro:
			if u.get("yedek", false) and _yerler.has(u.id):
				var yp2: Vector2 = _yerler[u.id].p + Vector2(-22, -66)
				draw_rect(Rect2(yp2, Vector2(46, 18)), Color(0.2, 0.2, 0.25, 0.9))
				draw_string(f, yp2 + Vector2(4, 14), "YEDEK", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.85, 0.85, 0.95))
		draw_rect(_kapat_r, Color(0.45, 0.2, 0.12, 0.95))
		draw_rect(_kapat_r, Color(1, 0.85, 0.45), false, 2.0)
		draw_string(f, _kapat_r.position + Vector2(36, 36), "Kapat", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 0.95, 0.85))
		if _secili != "" and _yerler.has(_secili):
			var u := _uye(_secili)
			var yp: Vector2 = _yerler[_secili].p + Vector2(-90, -110)
			var satir := "%s · %s · Can %d/%d · %s" % [str(u.get("ad", "Kaptan")), RpgS.sinif_adi(str(u.get("sinif", "kaptan"))), int(u.get("can", 0)), int(u.get("can_max", 0)), {"saglam": "Sağlam", "yarali": "Yaralı", "baygin": "Baygın", "olu": "Ölü"}.get(str(u.get("durum", "saglam")), "")]
			var w := f.get_string_size(satir, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 20
			draw_rect(Rect2(yp, Vector2(w, 30)), Color(0.1, 0.06, 0.03, 0.9))
			draw_string(f, yp + Vector2(10, 21), satir, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.92, 0.7))
			_yedek_r = Rect2()
			if _secili != "kaptan" and RpgS.ayakta(u):
				_yedek_r = Rect2(yp + Vector2(0, 34), Vector2(150, 36))
				draw_rect(_yedek_r, Color(0.2, 0.35, 0.5, 0.95))
				draw_rect(_yedek_r, Color(1, 0.85, 0.45), false, 2.0)
				draw_string(f, _yedek_r.position + Vector2(12, 25), "Savaşa al" if u.get("yedek", false) else "Yedeğe ayır", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.95, 0.85))

	## Kadro seçimi: üye savaşa girer mi (yedek değilse ve kapasite içindeyse). Dönüş: yeni yedek durumu.
	func yedek_degistir(id: String) -> bool:
		var u := _uye(id)
		if u.is_empty() or id == "kaptan":
			return false
		u.yedek = not u.get("yedek", false)
		return u.yedek

	## Savaşa girecekler (oyun.savas_kadrosu ile aynı kural): ayakta, yedek değil, ilk kapasite kadar.
	func savas_listesi() -> Array:
		return kadro.filter(func(u): return RpgS.ayakta(u) and not u.get("yedek", false)).slice(0, Dk.gemi_kadro(gemi))

	func _ayakta() -> int:
		return kadro.filter(func(u): return RpgS.ayakta(u)).size()

	func _uye(id: String) -> Dictionary:
		if id == "kaptan":
			return kaptan
		for u in kadro:
			if u.id == id:
				return u
		return {}

	func _nesne_ciz(n: Array) -> void:
		match n[1]:
			"top":
				var p: Vector2 = n[2]
				draw_rect(Rect2(p + Vector2(-22, -14), Vector2(36, 14)), Color(0.4, 0.25, 0.12))
				draw_circle(p + Vector2(-14, -2), 6, Color(0.2, 0.12, 0.06))
				draw_circle(p + Vector2(8, -2), 6, Color(0.2, 0.12, 0.06))
				draw_line(p + Vector2(-16, -18), p + Vector2(30, -20), n[3], 11.0)
				draw_circle(p + Vector2(-18, -18), 7, n[3])
			"dumen":
				var p: Vector2 = n[2]
				draw_line(p, p + Vector2(0, -34), Color(0.35, 0.2, 0.1), 6.0)
				draw_arc(p + Vector2(0, -44), 18, 0, TAU, 16, Color(0.5, 0.3, 0.12), 4.0)
				for i in 8:
					var a := TAU * i / 8.0 + _zaman * 0.3
					draw_line(p + Vector2(0, -44), p + Vector2(0, -44) + Vector2.from_angle(a) * 24, Color(0.5, 0.3, 0.12), 2.5)
			"yatak":
				var p: Vector2 = n[2]
				draw_rect(Rect2(p + Vector2(-26, -14), Vector2(52, 12)), Color(0.55, 0.38, 0.2))
				draw_rect(Rect2(p + Vector2(-24, -20), Vector2(48, 7)), Color(0.92, 0.92, 0.86))
			"kafes":
				var p: Vector2 = n[2]
				draw_rect(Rect2(p + Vector2(-64, -70), Vector2(128, 72)), Color(0.12, 0.1, 0.1, 0.35))
			"masa":
				var p: Vector2 = n[2]
				draw_rect(Rect2(p + Vector2(-40, -26), Vector2(80, 8)), Color(0.5, 0.3, 0.15))
				draw_line(p + Vector2(-34, -18), p + Vector2(-34, 0), Color(0.4, 0.24, 0.1), 4.0)
				draw_line(p + Vector2(34, -18), p + Vector2(34, 0), Color(0.4, 0.24, 0.1), 4.0)
				draw_rect(Rect2(p + Vector2(-20, -34), Vector2(26, 8)), Color(0.9, 0.85, 0.7))   # harita
			"sandik":
				var p: Vector2 = n[2]
				draw_rect(Rect2(p + Vector2(-10, -20), Vector2(20, 20)), Color(0.62, 0.42, 0.2))
				draw_rect(Rect2(p + Vector2(-10, -20), Vector2(20, 20)), Color(0.3, 0.18, 0.08), false, 1.5)
			"fener":
				var p: Vector2 = n[2]
				var a := 0.6 + 0.3 * sin(_zaman * 4.0)
				draw_circle(p, 40, Color(1, 0.8, 0.3, 0.15 * a))
				draw_circle(p, 9, Color(1, 0.85, 0.4))
			"kisi":
				var id: String = n[2]
				var y: Dictionary = _yerler[id]
				var u := _uye(id)
				var p: Vector2 = y.p
				var giy := Dk.giyim(u)
				var palet := str(u.get("palet", "korsan"))
				if id == "kaptan":
					palet = "korsan"
				var yuruyor: bool = (y.hedef as Vector2).distance_to(p) > 1.0
				var yon := Vector2(signf((y.hedef as Vector2).x - p.x), 0.4) if yuruyor else Vector2(0.2, 1)
				if y.istasyon == "revir_yatak":
					# Yatan yaralı: yatakta, üstünde battaniye, başında sargı; baygınsa üstünde "zZ"
					var pal: Dictionary = Kar.PALETLER.get(palet, Kar.PALETLER["korsan"])
					var yb := p + Vector2(0, -22)
					draw_rect(Rect2(yb + Vector2(-16, -5), Vector2(30, 10)), pal.gomlek)
					draw_circle(yb + Vector2(-20, -2), 7.5, pal.ten)
					draw_arc(yb + Vector2(-20, -3), 7.0, PI * 1.1, PI * 1.9, 8, Color(0.95, 0.95, 0.95), 3.0)
					draw_rect(Rect2(yb + Vector2(-6, -6), Vector2(30, 12)), Color(0.55, 0.2, 0.2))
					if str(u.get("durum", "")) == "baygin":
						var z := fmod(_zaman, 2.0)
						draw_string(ThemeDB.fallback_font, yb + Vector2(-18 + z * 4, -14 - z * 8), "zZ", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 1.0 - z * 0.45))
				else:
					var ip := p
					if y.istasyon == "gozcu":
						ip.y += sin(_zaman * 1.2 + y.faz) * 2.0
					Kar.ciz(self, "", ip, yon, _zaman * 9.0 if yuruyor else 0.0, yuruyor, 1.15, _zaman + y.faz, "", palet, float(u.get("ton", 0.0)), giy)
					if y.istasyon.begins_with("top:") and sin(_zaman * 2.0 + y.faz) > 0.92:
						draw_circle(p + Vector2(38, -40), 5, Color(0.9, 0.9, 0.9, 0.6))   # top temizleme dumanı
				cizilen_karakter += 1
				if id == _secili:
					draw_arc(p, 20, 0, TAU, 20, Color(1, 0.9, 0.4), 2.0)
