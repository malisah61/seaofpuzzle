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
		# G19: kaptan gemi içinde tayfaya görev yeri verdiyse sınıfın yerine o geçer
		var gy := str(u.get("gorev_yeri", ""))
		if gy == "top":
			yer[u.id] = "top:%d" % topcu_no
			topcu_no += 1
			continue
		if gy in ["dumen", "direk", "revir", "ambar", "nobet"]:
			yer[u.id] = {"dumen": "dumen", "direk": "gozcu", "revir": "revir", "ambar": "ambar", "nobet": "pruva"}[gy]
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

	## G22: tam ekran ve opak — açıkken arkadaki dünya çizilmez
	var tam_ekran_opak := true
	## İZOMETRİK GÜVERTE (kullanıcı isteği, 29 Kasım: "geminin içi böyle olsun" — Puzzle Pirates güverte görünümü).
	## Gemi çapraz üstten görülür: kıç sol altta, pruva sağ üstte. İki kat: ÜST GÜVERTE (dümen, direkler, toplar ve
	## topçular, sandıklar, kaptan, tayfa, pruvada kılıç ustası, direk tepesinde gözcü) ve ALT KAT (kaptan kamarası,
	## revir yatakları, ambar ve rehine kafesi). İki katman: zemin (gövde, tahtalar, küpeşte) bir kez; nesneler ve
	## karakterler ekran Y'sine göre sıralı. Kişiler görev yerlerinde dolaşır (basit boşta animasyonu).
	const GG := preload("res://betikler/gemi_gorunum.gd")
	const Kar := preload("res://betikler/karakter.gd")
	const KG := preload("res://betikler/karakter_gorunum.gd")
	const Dk := preload("res://betikler/dukkan.gd")
	const RpgS := preload("res://betikler/durum/rpg.gd")
	const UZUNLUK := [520.0, 680.0, 840.0, 1000.0]
	const GENISLIK := [200.0, 240.0, 280.0, 320.0]
	const Hareket := preload("res://betikler/gemi_ici_hareket.gd")
	## G19: bir oyun saati kaç gerçek saniye (gemide bir gün 6 dakika)
	const SAAT_SN := 15.0
	const YURU := 70.0           # gemi birimi / sn
	const KOS := 190.0           # savaş alarmında koşu
	const MERDIVEN_SN := 0.35    # merdivende inip çıkma süresi
	const HAMAK := 4
	const GOREV_YERLERI := [["top", "Top"], ["dumen", "Dümen"], ["direk", "Direk/Gözcü"], ["revir", "Revir"], ["ambar", "Ambar"], ["nobet", "Nöbet"]]
	const REPLIK := {
		"topcu": ["Barut kuru, gülleler istif, kaptan!", "Bir işaret ver, borda ateşi açayım!", "Bu topun sesi yedi adadan duyulur."],
		"dumenci": ["Rüzgâr pupadan, rota sağlam.", "Dümen bende, gönlün rahat olsun.", "Şu bulutları sevmedim kaptan, fırtına kokuyor."],
		"cerrah": ["Revir temiz, sargılar hazır.", "Yaralı getirin, dikerim.", "Biraz rom... dezenfekte için tabii."],
		"casus": ["Ambarda fare var, kulakları da var.", "Rakip geminin kilitlerini bilirim.", "Sessiz ol kaptan, gölgeler dinliyor."],
		"kilic_ustasi": ["Pruvada nöbetteyim, kimse geçemez.", "Kılıcım bilendi, bordaya hazırım!", "Bir düello, bir şarkı... ikisi de bende."],
		"tayfa": ["Güverteyi fırçaladım, ayna gibi!", "Halatlar sıkı, yelkenler dolu.", "Akşama balık çorbası varmış!"],
	}
	const KOTU_MORAL := ["Maaşlar ne zaman kaptan?", "Tayfa homurdanıyor... rom da bitti.", "Bu gidişle isyan çıkar, benden söylemesi."]
	signal kapandi

	var gemi: Dictionary = {}
	var kaptan: Dictionary = {}
	var kadro: Array = []
	var rehineler: Array = []
	var kat := 0                 # 0 = üst güverte, 1 = alt kat (görünen kat; kaptanı izler)
	var saydam := 1.0            # geçiş: kat değişince kısa kararma
	var moral := 70.0
	var saat := 8.0              # G19: gemideki saat (rutin buna göre)
	var alarm_acik := false
	var alarm_t := 0.0
	var hareket = Hareket.new()  # yol bulma (AStarGrid2D, kat başına bir ızgara)
	var cizim_sirasi: Array = [] # deneme: son çizimin [y, tür, id] sırası
	var _zaman := 0.0
	var _secili := ""
	var _menu := ""              # "" | "gorev" (görev yeri seçimi açık)
	var _replik := ""
	var _yerler := {}            # id -> {uv, kat, istasyon, etkinlik, yol, hedef_kat, hedef_uv, kos, yukari, sabit, vardiya, no, varis, ...}
	var _rutin_sayac := 0.0
	var _kapat_r := Rect2()
	var _kat_r := Rect2()
	var _alarm_r := Rect2()
	var _yedek_r := Rect2()
	var _gorev_r := Rect2()
	var _yer_r: Array = []       # [[Rect2, görev yeri]]
	var _L := 680.0
	var _W := 240.0
	var _olcek := 1.0
	var _merkez := Vector2(640, 410)
	var cizilen_karakter := 0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func kur(g: Dictionary, kp: Dictionary, kd: Array, rh: Array) -> void:
		gemi = g
		kaptan = kp
		kadro = kd
		rehineler = rh
		_yerlesim()

	## Gemi koordinatı (u: kıçtan pruvaya 0..L, v: iskele -W/2 .. sancak +W/2) → ekran (izometrik).
	func iso(u: float, v: float, z := 0.0) -> Vector2:
		var x := u - _L * 0.5
		return _merkez + Vector2((x + v) * 0.866, (-x + v) * 0.5) * _olcek - Vector2(0, z * _olcek)

	## Ekran noktası → güverte (z = 0) üzerindeki gemi koordinatı (iso'nun tersi; dokunma için).
	func ekrandan_uv(p: Vector2) -> Vector2:
		var q := (p - _merkez) / _olcek
		var a := q.x / 0.866      # x + v
		var b := q.y / 0.5        # v - x
		return Vector2((a - b) * 0.5 + _L * 0.5, (a + b) * 0.5)

	## Güverte kenarının u'daki yarı genişliği (pruvada daralır).
	func _yari(u: float) -> float:
		var t := u / _L
		if t < 0.06:
			return _W * 0.5 * (0.82 + 3.0 * t)
		if t > 0.68:
			return _W * 0.5 * maxf(0.0, 1.0 - pow((t - 0.68) / 0.32, 1.6))
		return _W * 0.5

	# --- Yerleşim: engeller, yol bulma ızgarası, kişilerin ilk yeri -------------------------
	func _top_sayi() -> int:
		return maxi(1, int(ceil(int(gemi.get("top_sayi", 2)) / 2.0)))

	func _direk_u(i: int) -> float:
		return _L * (0.5 if _direk_sayisi() == 1 else (0.3 + 0.32 * float(i) / float(_direk_sayisi() - 1)))

	func _sandik_ust(i: int) -> Vector2:
		return Vector2(_L * (0.06 + 0.05 * (i % 3)), _W * (0.3 - 0.11 * (i / 3)))

	func _sandik_alt(i: int) -> Vector2:
		return Vector2(_L * (0.56 + 0.04 * (i % 3)), -_W * (0.25 - 0.1 * (i / 3)))

	func merdiven_uv() -> Vector2:
		return Vector2(_L * 0.38, -_W * 0.06)

	func _kazan_uv() -> Vector2:
		return Vector2(_L * 0.6, _W * 0.3)

	func _hamak_uv(i: int) -> Vector2:
		return Vector2(_L * (0.29 + 0.055 * (i % HAMAK)), -_W * 0.27)

	func _hareket_kur() -> void:
		var ust: Array = []
		var tn := _top_sayi()
		for i in tn:
			var u := _L * (0.22 + 0.46 * (i + 0.5) / tn)
			for yan in [-1.0, 1.0]:
				ust.append({"m": Vector2(u, yan * _yari(u) * 0.78), "r": 26.0})
		ust.append({"m": Vector2(_L * 0.08, 0), "r": 24.0})                 # dümen
		for i in _direk_sayisi():
			ust.append({"m": Vector2(_direk_u(i), 0), "r": 18.0})           # direkler
		ust.append({"m": Vector2(_L * 0.14, -_W * 0.3), "r": 30.0})         # hazine
		for i in 2 + (3 if GG.esyali(gemi, "sandiklar") else 0):
			ust.append({"m": _sandik_ust(i), "r": 18.0})
		var alt: Array = []
		for i in 3:
			alt.append({"m": Vector2(_L * (0.33 + 0.08 * i), _W * 0.28), "r": 30.0})   # revir yatakları
		alt.append({"m": Vector2(_L * 0.72, _W * 0.1), "r": 48.0})          # rehine kafesi
		alt.append({"m": Vector2(_L * 0.13, 0), "r": 34.0})                 # kaptan masası
		for i in 4 + int(gemi.get("ambar", 0)):
			alt.append({"m": _sandik_alt(i), "r": 18.0})
		for i in 3:
			alt.append({"m": Vector2(_L * (0.8 + 0.04 * i), -_W * 0.05), "r": 16.0})  # barut fıçıları
		alt.append({"m": _kazan_uv(), "r": 18.0})
		var duvar: Array = []
		for bu in [0.25, 0.52, 0.78]:
			duvar.append({"u": _L * bu, "kapi": 30.0})
		hareket.kur(_L, _W, _yari, ust, alt, duvar, merdiven_uv())

	func _yerlesim() -> void:
		var ekran := size if size.x > 100 else Vector2(1280, 720)
		var sira := clampi(int(Dk.sinif(str(gemi.get("sinif", "slup"))).get("sira", 1)), 0, 3)
		_L = UZUNLUK[sira]
		_W = GENISLIK[sira]
		_olcek = minf(1.0, minf((ekran.x - 80.0) / ((_L + _W) * 0.866), (ekran.y - 150.0) / ((_L + _W) * 0.5 + 70.0)))
		_merkez = Vector2(ekran.x * 0.5, ekran.y * 0.5 + 45.0)
		_kapat_r = Rect2(Vector2(ekran.x - 170, 20), Vector2(150, 54))
		_kat_r = Rect2(Vector2(ekran.x - 380, 20), Vector2(196, 54))
		_alarm_r = Rect2(Vector2(ekran.x - 380, 80), Vector2(360, 44))
		_hareket_kur()
		_yerler.clear()
		var ist := GG.istasyonlar(kadro)
		var no := 0
		for u in kadro:
			if not ist.has(u.id):
				continue
			_yerler[u.id] = {"uv": Vector2.ZERO, "istasyon": ist[u.id], "kat": 0, "faz": randf() * TAU, "bekle": randf_range(0.5, 3.0),
				"yol": PackedVector2Array(), "hedef_kat": 0, "hedef_uv": Vector2.ZERO, "hedef_yukari": false, "etkinlik": "", "kos": false,
				"yukari": false, "sabit": ist[u.id] == "revir_yatak", "vardiya": no % 3, "no": no, "varis": 0.0, "merdiven": 0.0, "emir": 0.0, "alarmli": false}
			no += 1
		# İlk açılışta herkes o saatteki işinin başında (yürümeden)
		for id in _yerler:
			var y: Dictionary = _yerler[id]
			var k := _etkinlik_konum(id, _etkinlik(y))
			y.etkinlik = k.etkinlik
			y.kat = k.kat
			y.uv = k.uv
			y.hedef_kat = k.kat
			y.hedef_uv = k.uv
			y.yukari = k.yukari
			y.hedef_yukari = k.yukari
			y.ev = k.uv
		var kuv := Vector2(_L * 0.17, _W * 0.22)
		_yerler["kaptan"] = {"uv": kuv, "ev": kuv, "istasyon": "kaptan", "kat": 0, "faz": 0.0, "bekle": 2.0, "yol": PackedVector2Array(),
			"hedef_kat": 0, "hedef_uv": kuv, "hedef_yukari": false, "etkinlik": "kaptan", "kos": false, "yukari": false, "sabit": false,
			"vardiya": 0, "no": -1, "varis": 0.0, "merdiven": 0.0, "emir": 0.0, "alarmli": false}

	## Herkesi o saatteki işinin yerine anında koyar (açılış, denemeler, önizleme).
	func yerlestir_simdi() -> void:
		for id in _yerler:
			if id == "kaptan":
				continue
			var y: Dictionary = _yerler[id]
			var k := _etkinlik_konum(id, _etkinlik(y))
			y.etkinlik = k.etkinlik
			y.kat = k.kat
			y.uv = k.uv
			y.ev = k.uv
			y.hedef_kat = k.kat
			y.hedef_uv = k.uv
			y.yukari = k.yukari
			y.hedef_yukari = k.yukari
			y.yol = PackedVector2Array()
			y.merdiven = 0.0
			y.varis = _zaman

	func _direk_sayisi() -> int:
		return int(Dk.sinif(str(gemi.get("sinif", "slup"))).get("direk", 1))

	func istasyon(id: String) -> String:
		return str(_yerler.get(id, {}).get("istasyon", ""))

	## Bir görev yerinin konumu; aynı yere düşen ikinci, üçüncü kişi yana kayar.
	func _istasyon_konum(id: String) -> Dictionary:
		var y: Dictionary = _yerler[id]
		var st: String = y.istasyon
		var ayni := 0
		for d in _yerler.values():
			if d.istasyon == st and int(d.no) < int(y.no):
				ayni += 1
		var kay := Vector2(-_L * 0.04, _W * 0.1) * ayni
		var uv := Vector2(_L * 0.4, 0)
		var k := 0
		var yukari := false
		if st.begins_with("top:"):
			var i := int(st.substr(4))
			var tn := _top_sayi()
			var yan := -1.0 if i % 2 == 0 else 1.0
			uv = Vector2(_L * (0.22 + 0.46 * ((i / 2) % tn + 0.5) / tn), yan * _W * 0.24)
		elif st == "dumen":
			uv = Vector2(_L * 0.11, 0) + kay
		elif st == "gozcu":
			uv = Vector2(_direk_u(0) if _direk_sayisi() == 1 else _L * 0.6, 0)
			yukari = ayni == 0
			if not yukari:
				uv += Vector2(-_L * 0.05, _W * 0.08 * ayni)
		elif st == "pruva":
			uv = Vector2(_L * 0.8, 0) + Vector2(-_L * 0.04, _W * 0.08) * ayni
		elif st == "revir":
			uv = Vector2(_L * 0.42, -_W * 0.1) + Vector2(_L * 0.03, 0) * ayni
			k = 1
		elif st == "revir_yatak":
			uv = Vector2(_L * (0.33 + 0.08 * ayni), _W * 0.28)
			k = 1
		elif st == "ambar":
			uv = Vector2(_L * 0.62, _W * 0.05) + Vector2(-_L * 0.03, 0) * ayni
			k = 1
		else:
			var i := int(st.substr(8))
			uv = Vector2(_L * (0.3 + 0.08 * (i % 5)), (_W * 0.08) * (1.0 if i % 2 == 0 else -1.0))
		return {"etkinlik": "gorev", "kat": k, "uv": uv, "yukari": yukari}

	## G19 günlük rutin: saat ve vardiyaya göre ne yapıyor? (uyku, yemek, görev, dolaşma, nöbet)
	func _etkinlik(y: Dictionary) -> String:
		if y.sabit:
			return "yatak"
		if alarm_acik and y.alarmli:
			return "gorev"
		if float(y.emir) > 0.0:
			return "gorev"
		var h := fmod(saat + float(y.vardiya) * 0.5, 24.0)
		if h < 5.0 or h >= 22.5:
			return "uyku"
		if h < 6.0 or (h >= 12.0 and h < 13.0) or (h >= 18.0 and h < 19.0):
			return "yemek"
		if h >= 19.0 and h < 21.0:
			return "dolas"
		if h >= 21.0:
			return "nobet" if int(y.vardiya) == 0 else "dolas"
		return "gorev"

	func _etkinlik_konum(id: String, et: String) -> Dictionary:
		var y: Dictionary = _yerler[id]
		var no := int(y.no)
		match et:
			"gorev", "yatak":
				var k := _istasyon_konum(id)
				k.etkinlik = et
				return k
			"yemek":
				# kazanın kafesten uzak yarısında halka olur
				return {"etkinlik": et, "kat": 1, "uv": _kazan_uv() + Vector2.from_angle(deg_to_rad(60.0 + 50.0 * (no % 5))) * (56.0 + 26.0 * (no / 5)), "yukari": false}
			"uyku":
				return {"etkinlik": et, "kat": 1, "uv": _hamak_uv(no) + Vector2(0, 26.0 * (no / HAMAK)), "yukari": false}
			"nobet":
				return {"etkinlik": et, "kat": 0, "uv": Vector2(_L * (0.74 + 0.03 * (no % 3)), _W * 0.1 * ((no % 2) * 2 - 1)), "yukari": false}
		# dolaşma: üst güvertede rastgele bir nokta
		var u := randf_range(_L * 0.2, _L * 0.72)
		return {"etkinlik": "dolas", "kat": 0, "uv": Vector2(u, randf_range(-1.0, 1.0) * _yari(u) * 0.6), "yukari": false}

	## Kişiyi hedefe yürüt (gerekirse merdivenden kat değiştirir). kos = savaş alarmı koşusu.
	func _git(id: String, k: Dictionary, kos := false) -> void:
		var y: Dictionary = _yerler[id]
		y.etkinlik = k.etkinlik
		y.hedef_kat = int(k.kat)
		y.hedef_uv = k.uv
		y.hedef_yukari = bool(k.get("yukari", false))
		y.kos = kos
		y.yukari = false
		y.varis = -1.0
		y.merdiven = 0.0
		if int(y.kat) == int(k.kat):
			y.yol = hareket.yol(y.kat, y.uv, k.uv)
		else:
			y.yol = hareket.yol(y.kat, y.uv, merdiven_uv())

	func _vardi(id: String, y: Dictionary) -> void:
		if int(y.kat) != int(y.hedef_kat):
			y.merdiven = MERDIVEN_SN
			return
		y.yukari = y.hedef_yukari
		y.ev = y.uv
		if float(y.varis) < 0.0:
			y.varis = _zaman

	func _yuru(id: String, y: Dictionary, delta: float) -> void:
		if float(y.merdiven) > 0.0:
			y.merdiven -= delta
			if y.merdiven <= 0.0:
				y.kat = y.hedef_kat
				y.uv = merdiven_uv()
				y.yol = hareket.yol(y.kat, y.uv, y.hedef_uv)
				if id == "kaptan":
					_gorunen_kat(int(y.kat))
				if y.yol.is_empty():
					_vardi(id, y)
			return
		if y.yol.size() > 0:
			var kalan := (KOS if y.kos else YURU) * (1.3 if id == "kaptan" else 1.0) * delta
			while kalan > 0.0 and y.yol.size() > 0:
				var h: Vector2 = y.yol[0]
				var d: float = (y.uv as Vector2).distance_to(h)
				if d <= kalan:
					y.uv = h
					kalan -= d
					y.yol.remove_at(0)
				else:
					y.uv = (y.uv as Vector2).move_toward(h, kalan)
					kalan = 0.0
			if y.yol.is_empty():
				_vardi(id, y)
		elif float(y.varis) < 0.0:
			_vardi(id, y)
		elif id != "kaptan" and y.etkinlik in ["gorev", "dolas", "nobet"] and not y.yukari and not y.istasyon.begins_with("top:"):
			# görev yerinde küçük gezinme (engel içine girmeden)
			y.bekle -= delta
			if y.bekle <= 0.0:
				y.bekle = randf_range(1.5, 4.0)
				var h: Vector2 = y.ev + Vector2(randf_range(-20, 20), randf_range(-14, 14))
				if hareket.gecilir(y.kat, h):
					y.yol = PackedVector2Array([h])

	func _gorunen_kat(k: int) -> void:
		if kat == k:
			return
		kat = k
		saydam = 0.0
		if _secili != "" and _secili != "kaptan" and int(_yerler.get(_secili, {}).get("kat", -1)) != kat:
			_secili = ""
			_menu = ""

	## Eski "kat değiştir" (anında): görünen kat değişir, kaptan o katın merdiven başına geçer.
	func kat_degistir() -> void:
		kat = 1 - kat
		saydam = 0.0
		_secili = ""
		_menu = ""
		var y: Dictionary = _yerler.get("kaptan", {})
		if not y.is_empty():
			y.kat = kat
			y.hedef_kat = kat
			y.uv = merdiven_uv() + Vector2(24, 0)
			y.hedef_uv = y.uv
			y.yol = PackedVector2Array()
			y.merdiven = 0.0

	## G19: "Alt Kata İn / Güverteye Çık": kaptan merdivene yürür, iner/çıkar; görünüm onu izler.
	func kata_git() -> void:
		var y: Dictionary = _yerler["kaptan"]
		_git("kaptan", {"etkinlik": "kaptan", "kat": 1 - int(y.kat), "uv": merdiven_uv() + Vector2(24, 0)})
		_secili = ""
		_menu = ""

	## G19: kaptanı gemi koordinatındaki bir noktaya yürüt (kendi katında).
	func kaptan_yurut(uv: Vector2) -> void:
		var y: Dictionary = _yerler["kaptan"]
		_git("kaptan", {"etkinlik": "kaptan", "kat": int(y.kat), "uv": uv})

	func kaptan_hedefi() -> Vector2:
		var y: Dictionary = _yerler["kaptan"]
		return y.yol[y.yol.size() - 1] if y.yol.size() > 0 else y.uv

	## G19: tayfaya dokunuldu → seçilir, durur; kaptan yanına yürür ve konuşma balonu açılır.
	func sec(id: String) -> void:
		_secili = id
		_menu = ""
		_replik = ""
		if id == "kaptan" or not _yerler.has(id):
			return
		var y: Dictionary = _yerler[id]
		_replik = _replik_sec(id)
		if not y.sabit and not y.yukari:
			y.yol = PackedVector2Array()
			y.etkinlik = "konus"
			y.varis = 0.0
		var kp: Dictionary = _yerler["kaptan"]
		if int(kp.kat) == int(y.kat):
			var yon: Vector2 = ((kp.uv as Vector2) - (y.uv as Vector2))
			yon = yon.normalized() if yon.length() > 1.0 else Vector2(-1, 0)
			kaptan_yurut((y.uv as Vector2) + yon * 36.0)

	func _replik_sec(id: String) -> String:
		var u := _uye(id)
		var y: Dictionary = _yerler[id]
		if y.sabit:
			return "Ah... yaram sızlıyor kaptan. Cerrah ilgileniyor."
		if y.etkinlik == "uyku":
			return "Hı... ne? Uyuyordum kaptan! Hemen kalkıyorum."
		if y.etkinlik == "yemek":
			return "Afiyetle kaptan! Kazanda balık çorbası var."
		var liste: Array = KOTU_MORAL if moral < 35.0 else REPLIK.get(str(u.get("sinif", "tayfa")), REPLIK.tayfa)
		return liste[(int(y.no) + int(_zaman)) % liste.size()]

	## G19: kaptanın verdiği görev yeri (top, dümen, direk, revir, ambar, nöbet). Kalıcı (u.gorev_yeri), 3 oyun saati rutin dışı orada çalışır.
	func gorev_ver(id: String, yer: String) -> void:
		var u := _uye(id)
		if u.is_empty() or id == "kaptan" or not _yerler.has(id) or _yerler[id].sabit:
			return
		u["gorev_yeri"] = yer
		var ist := GG.istasyonlar(kadro)
		for i2 in _yerler:
			if ist.has(i2) and not _yerler[i2].sabit:
				_yerler[i2].istasyon = ist[i2]
		_yerler[id].emir = SAAT_SN * 3.0
		for i2 in _yerler:
			if i2 != "kaptan" and (i2 == id or _yerler[i2].etkinlik == "gorev") and not _yerler[i2].sabit:
				_git(i2, _etkinlik_konum(i2, "gorev"), alarm_acik)
		_secili = ""
		_menu = ""

	## G19 savaş alarmı: savaş kadrosu görev yerlerine KOŞAR. alarm_suresi() herkes varınca süreyi verir.
	func alarm() -> void:
		alarm_acik = true
		alarm_t = _zaman
		var liste := savas_listesi()
		for id in _yerler:
			var y: Dictionary = _yerler[id]
			y.alarmli = false
			if id == "kaptan" or y.sabit or not liste.has(_uye(id)):
				continue
			y.alarmli = true
			_git(id, _etkinlik_konum(id, "gorev"), true)

	func alarm_bitir() -> void:
		alarm_acik = false
		for y in _yerler.values():
			y.alarmli = false
			y.kos = false

	## Alarmdaki herkes görev yerine vardıysa geçen süre (sn), yoksa -1.
	func alarm_suresi() -> float:
		var en := 0.0
		for y in _yerler.values():
			if not y.alarmli:
				continue
			if float(y.varis) < 0.0 or int(y.kat) != int(y.hedef_kat) or y.yol.size() > 0:
				return -1.0
			en = maxf(en, float(y.varis) - alarm_t)
		return en

	func yedek_degistir(id: String) -> bool:
		var u := _uye(id)
		if u.is_empty() or id == "kaptan":
			return false
		u.yedek = not u.get("yedek", false)
		return u.yedek

	func savas_listesi() -> Array:
		return kadro.filter(func(u): return RpgS.ayakta(u) and not u.get("yedek", false)).slice(0, RpgS.on_saf_kapasitesi(str(gemi.get("sinif", "slup"))))   # G21(d): ön saf (en çok 6); oyun.savas_kadrosu() ile aynı

	func _ayakta() -> int:
		return kadro.filter(func(u): return RpgS.ayakta(u)).size()

	func _uye(id: String) -> Dictionary:
		if id == "kaptan":
			return kaptan
		for u in kadro:
			if u.id == id:
				return u
		return {}

	func _process(delta: float) -> void:
		_zaman += delta
		saydam = move_toward(saydam, 1.0, delta * 3.0)
		if not alarm_acik:
			saat = fmod(saat + delta / SAAT_SN, 24.0)
		_rutin_sayac -= delta
		var rutin := _rutin_sayac <= 0.0
		if rutin:
			_rutin_sayac = 1.0
		for id in _yerler:
			var y: Dictionary = _yerler[id]
			if y.sabit:
				continue
			if id != "kaptan":
				if float(y.emir) > 0.0:
					y.emir -= delta
				if rutin and not (id == _secili and y.etkinlik == "konus"):
					var et := _etkinlik(y)
					if et != y.etkinlik or (et == "dolas" and y.yol.is_empty() and randf() < 0.25):
						_git(id, _etkinlik_konum(id, et), alarm_acik and y.alarmli)
			_yuru(id, y, delta)
		queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		# Dokunmatik ekran fareye çevrilir (Godot varsayılanı): ikisi de buradan geçer.
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			dokun(e.position)

	## Ekrana dokunma/tıklama (denemeler de bunu çağırır).
	func dokun(p: Vector2) -> void:
		if _kapat_r.has_point(p):
			kapandi.emit()
			return
		if _kat_r.has_point(p):
			kata_git()
			return
		if _alarm_r.has_point(p):
			if alarm_acik:
				alarm_bitir()
			else:
				alarm()
			return
		if _secili != "":
			if _yedek_r.has_point(p):
				yedek_degistir(_secili)
				return
			if _gorev_r.has_point(p):
				_menu = "" if _menu == "gorev" else "gorev"
				return
			for r in _yer_r:
				if (r[0] as Rect2).has_point(p):
					gorev_ver(_secili, r[1])
					return
		var en := ""
		var en_d := 34.0
		for id in _yerler:
			var y: Dictionary = _yerler[id]
			if int(y.kat) == kat and float(y.merdiven) <= 0.0:
				var d := _ekran(y).distance_to(p + Vector2(0, 30))
				if d < en_d:
					en_d = d
					en = id
		if en != "":
			sec(en)
			return
		_secili = ""
		_menu = ""
		var mu := merdiven_uv()
		if iso(mu.x, mu.y).distance_to(p) < 36.0 * maxf(_olcek, 0.7):
			kata_git()
			return
		var y: Dictionary = _yerler["kaptan"]
		if int(y.kat) != kat:
			return
		kaptan_yurut(ekrandan_uv(p))

	func _ekran(y: Dictionary) -> Vector2:
		if y.yukari:
			return iso(y.uv.x, y.uv.y, 300.0 + 30.0 * _direk_sayisi())
		return iso(y.uv.x, y.uv.y)

	# --- Çizim ---------------------------------------------------------------------------
	func _guverte_noktalari(z: float) -> PackedVector2Array:
		var p := PackedVector2Array()
		var n := 24
		for i in n + 1:
			var u := _L * float(i) / n
			p.append(iso(u, -_yari(u), z))
		for i in range(n, -1, -1):
			var u := _L * float(i) / n
			p.append(iso(u, _yari(u), z))
		return p

	func _draw() -> void:
		var ekran := size
		var f := ThemeDB.fallback_font
		# Deniz (alt kattaysa karanlık ambar havası)
		draw_rect(Rect2(Vector2.ZERO, ekran), Color(0.2, 0.47, 0.68) if kat == 0 else Color(0.08, 0.06, 0.05))
		if kat == 0:
			for i in 14:
				var y0 := fmod(i * 61.0 + _zaman * 12.0, ekran.y)
				draw_line(Vector2(fmod(i * 173.0, ekran.x), y0), Vector2(fmod(i * 173.0, ekran.x) + 40, y0 - 10), Color(1, 1, 1, 0.18), 2.0)
		var renk: Color = GG._renk(gemi.get("renk"), Color(0.7, 0.15, 0.12))
		# --- ZEMİN KATMANI: gövde yanları (izleyiciye bakan sancak ve kıç), güverte tahtaları, küpeşte ---
		var H := 46.0
		var n := 24
		for i in n:
			var u0 := _L * float(i) / n
			var u1 := _L * float(i + 1) / n
			var q := PackedVector2Array([iso(u0, _yari(u0)), iso(u1, _yari(u1)), iso(u1, _yari(u1), -H), iso(u0, _yari(u0), -H)])
			draw_colored_polygon(q, Color(0.42, 0.24, 0.12))
			draw_line(q[3], q[2], renk.darkened(0.2), 5.0 * _olcek)
		var kic := PackedVector2Array([iso(0, -_yari(0)), iso(0, _yari(0)), iso(0, _yari(0), -H), iso(0, -_yari(0), -H)])
		draw_colored_polygon(kic, Color(0.36, 0.2, 0.1))
		for i in 3:
			var fp := iso(0, -_yari(0) * 0.5 + _yari(0) * 0.5 * i, -H * 0.45)
			draw_rect(Rect2(fp - Vector2(9, 8) * _olcek, Vector2(18, 14) * _olcek), Color(1, 0.85, 0.45, 0.8))   # kıç pencereleri
		var guverte := _guverte_noktalari(0.0)
		draw_colored_polygon(guverte, Color(0.86, 0.7, 0.5) if kat == 0 else Color(0.5, 0.38, 0.26))
		# Tahta çizgileri (boylamasına)
		for j in range(-6, 7):
			var v := _W * 0.5 * j / 6.5
			var pts := PackedVector2Array()
			for i in n + 1:
				var u := _L * float(i) / n
				if absf(v) <= _yari(u) - 2.0:
					pts.append(iso(u, v))
			if pts.size() > 1:
				draw_polyline(pts, Color(0.55, 0.4, 0.26, 0.55), 1.2)
		for i in range(1, 16):
			var u := _L * i / 16.0
			var yy := _yari(u) - 2.0
			if yy > 10.0:
				draw_line(iso(u, -yy if i % 2 == 0 else 0.0), iso(u, yy if i % 2 == 0 else 0.0), Color(0.55, 0.4, 0.26, 0.35), 1.0)
		if kat == 1:
			_alt_kat_zemin(f)
		# --- NESNE KATMANI: Y-sıralı ---
		var nesneler: Array = []
		var tn := maxi(1, int(ceil(int(gemi.get("top_sayi", 2)) / 2.0)))
		var kr: Color = GG.KALITE_RENK[clampi(int(gemi.get("top_kalite", 1)) - 1, 0, 2)]
		if kat == 0:
			for i in tn:
				for yan in [-1.0, 1.0]:
					var u := _L * (0.22 + 0.46 * (i + 0.5) / tn)
					var p := iso(u, yan * _yari(u) * 0.78)
					nesneler.append([p.y, "top", p, kr, yan])
			nesneler.append([iso(_L * 0.08, 0).y, "dumen", iso(_L * 0.08, 0)])
			for i in _direk_sayisi():
				var mu := _L * (0.5 if _direk_sayisi() == 1 else (0.3 + 0.32 * float(i) / float(_direk_sayisi() - 1)))
				nesneler.append([iso(mu, 0).y, "direk", mu, i])
			nesneler.append([iso(_L * 0.14, -_W * 0.3).y, "hazine", iso(_L * 0.14, -_W * 0.3)])
			nesneler.append([iso(_L * 0.38, -_W * 0.06).y, "ambar_kapagi", iso(_L * 0.38, -_W * 0.06)])
			var sandik := 2 + (3 if GG.esyali(gemi, "sandiklar") else 0)
			for i in sandik:
				var sp := iso(_L * (0.06 + 0.05 * (i % 3)), _W * (0.3 - 0.11 * (i / 3)))
				nesneler.append([sp.y, "sandik", sp])
			if GG.esyali(gemi, "fener"):
				nesneler.append([iso(0, 0).y, "fener", iso(_L * 0.01, 0, H * 0.1)])
		else:
			for i in 3:
				var yp := iso(_L * (0.33 + 0.08 * i), _W * 0.28)
				nesneler.append([yp.y - 1, "yatak", yp])
			nesneler.append([iso(_L * 0.72, _W * 0.1).y - 2, "kafes", iso(_L * 0.72, _W * 0.1)])
			nesneler.append([iso(_L * 0.13, 0).y, "masa", iso(_L * 0.13, 0)])
			for i in 4 + int(gemi.get("ambar", 0)):
				var sp := iso(_L * (0.56 + 0.04 * (i % 3)), -_W * (0.25 - 0.1 * (i / 3)))
				nesneler.append([sp.y, "sandik", sp])
			for i in 3:
				var bp := iso(_L * (0.8 + 0.04 * i), -_W * 0.05)
				nesneler.append([bp.y, "fici", bp])
		if kat == 1:
			# G19: hamaklar (uyku), aşçı kazanı (yemek), merdiven (üst kata)
			for i in HAMAK:
				var hp := iso(_hamak_uv(i).x, _hamak_uv(i).y)
				nesneler.append([hp.y - 3, "hamak", hp])
			var kz := iso(_kazan_uv().x, _kazan_uv().y)
			nesneler.append([kz.y, "kazan", kz])
		var mu := merdiven_uv()
		if kat == 1:
			nesneler.append([iso(mu.x, mu.y).y - 4, "merdiven", iso(mu.x, mu.y)])
		# G19: kaptanın yürüme hedefi işareti (zeminde, kişilerin altında)
		var kp: Dictionary = _yerler.get("kaptan", {})
		if not kp.is_empty() and kp.yol.size() > 0 and int(kp.kat) == kat:
			var hu: Vector2 = kp.yol[kp.yol.size() - 1]
			var hp := iso(hu.x, hu.y)
			draw_set_transform(hp, 0, Vector2(1, 0.5))
			var nab := 1.0 + 0.15 * sin(_zaman * 8.0)
			draw_arc(Vector2.ZERO, 20 * _olcek * nab, 0, TAU, 24, Color(1, 0.9, 0.3, 0.95), 3.0)
			draw_arc(Vector2.ZERO, 10 * _olcek * nab, 0, TAU, 16, Color(1, 0.9, 0.3, 0.6), 2.0)
			draw_set_transform(Vector2.ZERO)
		for id in _yerler:
			var y: Dictionary = _yerler[id]
			if y.kat == kat and float(y.merdiven) <= 0.0:
				# Y-sıralama: ayağının ekran y'si; direk tepesindeki gözcü direğin üstüne çizilir
				nesneler.append([iso(y.uv.x, y.uv.y).y + (2.0 if y.yukari else 0.0), "kisi", id])
		if kat == 1:
			for i in rehineler.size():
				var rp := iso(_L * (0.69 + 0.03 * (i % 3)), _W * (0.05 + 0.08 * (i / 3)))
				nesneler.append([rp.y, "rehine", rp, i])
		nesneler.sort_custom(func(a, b): return a[0] < b[0])
		cizilen_karakter = 0
		cizim_sirasi.clear()
		for o in nesneler:
			cizim_sirasi.append([o[0], o[1], o[2] if o[1] in ["kisi", "direk"] else ""])
			_nesne_ciz(o)
		# Küpeşte (izleyiciye yakın taraf) en önde: kırmızı korkuluk ve babalar
		if kat == 0:
			var ray := PackedVector2Array()
			for i in n + 1:
				var u := _L * float(i) / n
				ray.append(iso(u, _yari(u), 22.0))
				if i % 2 == 0:
					draw_line(iso(u, _yari(u)), iso(u, _yari(u), 22.0), Color(0.55, 0.12, 0.08), 3.0 * _olcek)
			draw_polyline(ray, renk, 5.0 * _olcek)
		if saydam < 1.0:
			draw_rect(Rect2(Vector2.ZERO, ekran), Color(0, 0, 0, 1.0 - saydam))
		_ust_bilgi(f)

	func _alt_kat_zemin(f: Font) -> void:
		# Bölmeler: kaptan kamarası | revir | ambar | barut
		for bol in [[0.25, "Kaptan Kamarası", 0.12], [0.52, "Revir", 0.38], [0.78, "Ambar", 0.64], [1.0, "Barut", 0.86]]:
			var u: float = _L * bol[0]
			if bol[0] < 1.0:
				# Bölme duvarı; ortada kapı aralığı (G19: tayfa içinden geçer)
				var y := _yari(u)
				draw_line(iso(u, -y), iso(u, -30.0), Color(0.3, 0.18, 0.09), 6.0 * _olcek)
				draw_line(iso(u, 30.0), iso(u, y), Color(0.3, 0.18, 0.09), 6.0 * _olcek)
			var tp := iso(_L * bol[2], -_yari(_L * bol[2]) * 0.82) + Vector2(10, 0)
			draw_string_outline(f, tp + Vector2(-40, -6), bol[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0, 0, 0, 0.8))
			draw_string(f, tp + Vector2(-40, -6), bol[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.9, 0.7))
		for i in 6:
			var lp := iso(_L * (0.1 + 0.16 * i), 0, 0)
			draw_circle(lp, 60.0 * _olcek, Color(1, 0.8, 0.4, 0.07 + 0.02 * sin(_zaman * 3.0 + i)))   # fener ışığı

	func _vakit_adi() -> String:
		if saat < 5.0 or saat >= 22.5:
			return "gece (tayfa uyuyor)"
		if saat < 6.0 or (saat >= 12.0 and saat < 13.0) or (saat >= 18.0 and saat < 19.0):
			return "yemek vakti"
		if saat >= 19.0:
			return "akşam (dolaşma, nöbet)"
		return "çalışma vakti"

	func _ust_bilgi(f: Font) -> void:
		var s := Dk.sinif(str(gemi.get("sinif", "slup")))
		var baslik := "%s — %s  ·  Ön saf %d/%d · Tayfa %d/%d (ayakta %d)  ·  Rehin %d/%d" % [str(s.get("ad", "")), "Üst Güverte" if kat == 0 else "Alt Kat",
			savas_listesi().size(), RpgS.on_saf_kapasitesi(str(gemi.get("sinif", "slup"))), kadro.size(), Dk.gemi_kadro(gemi), _ayakta(), rehineler.size(), Dk.gemi_ambar(gemi)]
		draw_rect(Rect2(12, 12, maxf(f.get_string_size(baslik, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x, 560.0) + 28, 72), Color(0.08, 0.05, 0.03, 0.78))
		draw_string(f, Vector2(24, 46), baslik, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 0.9, 0.6))
		var saat_yazi := "Saat %02d:%02d · %s" % [int(saat), int(fmod(saat, 1.0) * 60.0), "SAVAŞ ALARMI!" if alarm_acik else _vakit_adi()]
		draw_string(f, Vector2(24, 72), "Yürümek için güverteye, konuşmak için tayfaya dokun  ·  " + saat_yazi, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 0.95, 0.85) if not alarm_acik else Color(1, 0.5, 0.4))
		for r in [[_kat_r, "Alt Kata İn" if kat == 0 else "Güverteye Çık", Color(0.2, 0.35, 0.5)], [_kapat_r, "Kapat", Color(0.45, 0.2, 0.12)],
				[_alarm_r, "Alarmı Kes" if alarm_acik else "Savaş Alarmı", Color(0.6, 0.1, 0.08) if alarm_acik else Color(0.42, 0.16, 0.1)]]:
			draw_rect(r[0], r[2])
			draw_rect(r[0], Color(1, 0.85, 0.45), false, 2.0)
			var w := f.get_string_size(r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
			draw_string(f, (r[0] as Rect2).position + Vector2(((r[0] as Rect2).size.x - w) / 2.0, (r[0] as Rect2).size.y * 0.5 + 9.0), r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.95, 0.85))
		_yedek_r = Rect2()
		if _secili != "" and _yerler.has(_secili):
			var u := _uye(_secili)
			# Balon kişinin yanında (üstünü örtmesin): sağa sığmazsa sola
			var kp_e: Vector2 = _ekran(_yerler[_secili])
			var yp: Vector2 = kp_e + Vector2(46, -120)
			if yp.x + 400 > size.x:
				yp.x = kp_e.x - 46 - 400
			yp.x = clampf(yp.x, 10, size.x - 340)
			yp.y = clampf(yp.y, 132, size.y - 200)
			var dur: String = {"saglam": "Sağlam", "yarali": "Yaralı", "baygin": "Baygın", "olu": "Ölü"}.get(str(u.get("durum", "saglam")), "")
			var satir := "%s · %s · Can %d/%d · %s" % [str(u.get("ad", "Kaptan")), RpgS.sinif_adi(str(u.get("sinif", "kaptan"))), int(u.get("can", 0)), int(u.get("can_max", 0)), dur]
			var w := f.get_string_size(satir, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 20
			draw_rect(Rect2(yp, Vector2(w, 30)), Color(0.1, 0.06, 0.03, 0.92))
			draw_string(f, yp + Vector2(10, 21), satir, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.92, 0.7))
			var alt_y := 34.0
			if _replik != "" and _secili != "kaptan":
				# G19 konuşma balonu
				var rw := f.get_string_size("“" + _replik + "”", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 24
				var br := Rect2(yp + Vector2(0, 34), Vector2(rw, 32))
				draw_rect(br, Color(1, 0.97, 0.88, 0.96))
				draw_rect(br, Color(0.3, 0.18, 0.08), false, 2.0)
				draw_string(f, br.position + Vector2(12, 22), "“" + _replik + "”", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.2, 0.12, 0.05))
				alt_y += 38.0
			_gorev_r = Rect2()
			_yer_r.clear()
			if _secili != "kaptan" and RpgS.ayakta(u):
				_yedek_r = Rect2(yp + Vector2(0, alt_y), Vector2(150, 36))
				draw_rect(_yedek_r, Color(0.2, 0.35, 0.5, 0.95))
				draw_rect(_yedek_r, Color(1, 0.85, 0.45), false, 2.0)
				draw_string(f, _yedek_r.position + Vector2(12, 25), "Savaşa al" if u.get("yedek", false) else "Yedeğe ayır", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.95, 0.85))
				if not _yerler[_secili].sabit:
					_gorev_r = Rect2(yp + Vector2(158, alt_y), Vector2(170, 36))
					draw_rect(_gorev_r, Color(0.25, 0.42, 0.2, 0.95))
					draw_rect(_gorev_r, Color(1, 0.85, 0.45), false, 2.0)
					draw_string(f, _gorev_r.position + Vector2(12, 25), "Görev yerine git", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.95, 0.85))
					if _menu == "gorev":
						for i in GOREV_YERLERI.size():
							var r := Rect2(yp + Vector2((i % 3) * 112, alt_y + 42 + (i / 3) * 40), Vector2(106, 34))
							var secili_mi: bool = str(u.get("gorev_yeri", "")) == GOREV_YERLERI[i][0]
							draw_rect(r, Color(0.35, 0.22, 0.1, 0.96) if not secili_mi else Color(0.6, 0.45, 0.12, 0.96))
							draw_rect(r, Color(1, 0.85, 0.45), false, 2.0)
							draw_string(f, r.position + Vector2(8, 23), GOREV_YERLERI[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.95, 0.85))
							_yer_r.append([r, GOREV_YERLERI[i][0]])

	func _nesne_ciz(n: Array) -> void:
		var k := _olcek
		match n[1]:
			"top":
				var p: Vector2 = n[2]
				var yan: float = n[4]
				var dis := (iso(0, yan * 40.0) - iso(0, 0)).normalized()
				draw_colored_polygon(PackedVector2Array([p + Vector2(-16, -2) * k, p + Vector2(16, -10) * k, p + Vector2(20, 2) * k, p + Vector2(-12, 10) * k]), Color(0.45, 0.28, 0.13))
				draw_circle(p + Vector2(-10, 6) * k, 5.0 * k, Color(0.25, 0.15, 0.07))
				draw_circle(p + Vector2(12, -2) * k, 5.0 * k, Color(0.25, 0.15, 0.07))
				draw_line(p - dis * 14.0 * k + Vector2(0, -8) * k, p + dis * 30.0 * k + Vector2(0, -8) * k, n[3], 13.0 * k)
				draw_circle(p - dis * 16.0 * k + Vector2(0, -8) * k, 7.0 * k, n[3])
				draw_line(p - dis * 10.0 * k + Vector2(0, -12) * k, p + dis * 26.0 * k + Vector2(0, -12) * k, Color(1, 1, 1, 0.25), 3.0 * k)
				for g in 3:
					draw_circle(p - dis * 26.0 * k + Vector2(g * 7 - 7, 10) * k, 3.5 * k, Color(0.15, 0.15, 0.17))   # gülle yığını
			"dumen":
				var p: Vector2 = n[2]
				draw_line(p, p + Vector2(0, -34) * k, Color(0.45, 0.25, 0.1), 7.0 * k)
				var m := p + Vector2(0, -46) * k
				draw_arc(m, 20 * k, 0, TAU, 18, Color(0.6, 0.15, 0.1), 5.0 * k)
				for i in 8:
					var a := TAU * i / 8.0 + sin(_zaman * 0.6) * 0.3
					draw_line(m, m + Vector2.from_angle(a) * 27 * k, Color(0.62, 0.35, 0.14), 3.0 * k)
					draw_circle(m + Vector2.from_angle(a) * 28 * k, 3.0 * k, Color(0.62, 0.35, 0.14))
				draw_circle(m, 5 * k, Color(0.85, 0.7, 0.3))
			"direk":
				var mu: float = n[2]
				var dib := iso(mu, 0)
				var tepe := iso(mu, 0, 320.0 + 30.0 * _direk_sayisi())
				draw_line(dib + Vector2(6, 2) * k, tepe + Vector2(6, 2) * k, Color(0, 0, 0, 0.2), 16.0 * k)
				draw_line(dib, tepe, Color(0.55, 0.35, 0.16), 16.0 * k)
				draw_line(dib + Vector2(-4, 0) * k, tepe + Vector2(-4, 0) * k, Color(0.7, 0.5, 0.26), 4.0 * k)
				for halka in 4:
					draw_line(dib + (tepe - dib) * (0.15 + 0.2 * halka) + Vector2(-8, 0) * k, dib + (tepe - dib) * (0.15 + 0.2 * halka) + Vector2(8, 0) * k, Color(0.8, 0.7, 0.45), 3.0 * k)
				# Halatlar küpeşteye
				for yan in [-1.0, 1.0]:
					draw_line(iso(mu, 0, 260.0), iso(mu - _L * 0.06, yan * _yari(mu - _L * 0.06), 20.0), Color(0.85, 0.75, 0.5, 0.8), 1.5)
				if n[3] == 0 and (GG.esyali(gemi, "gozcu_sepeti") or _yerler.values().any(func(v): return v.istasyon == "gozcu")):
					draw_set_transform(tepe + Vector2(0, 40) * k, 0, Vector2(1, 0.5))
					draw_circle(Vector2.ZERO, 30 * k, Color(0.45, 0.28, 0.12))
					draw_set_transform(Vector2.ZERO)
					draw_rect(Rect2(tepe + Vector2(-30, 26) * k, Vector2(60, 16) * k), Color(0.5, 0.3, 0.12))
				if n[3] == 0:
					var br: Color = GG._renk(gemi.get("bayrak"), Color(0.1, 0.1, 0.12))
					var d := sin(_zaman * 5.0) * 6.0
					draw_colored_polygon(PackedVector2Array([tepe, tepe + Vector2(-70, d - 6) * k, tepe + Vector2(-70, 34 + d) * k, tepe + Vector2(0, 40) * k]), br)
					draw_circle(tepe + Vector2(-35, 17 + d * 0.5) * k, 8 * k, Color(0.95, 0.95, 0.9))
			"hazine":
				var p: Vector2 = n[2]
				draw_rect(Rect2(p + Vector2(-26, -26) * k, Vector2(52, 30) * k), Color(0.55, 0.3, 0.12))
				draw_rect(Rect2(p + Vector2(-26, -26) * k, Vector2(52, 30) * k), Color(0.3, 0.15, 0.05), false, 2.0)
				for i in 9:
					draw_circle(p + Vector2(-20 + (i % 5) * 10, -30 - (i / 5) * 6) * k, 5.0 * k, Color(1, 0.84, 0.25))
					draw_circle(p + Vector2(-21 + (i % 5) * 10, -31 - (i / 5) * 6) * k, 2.0 * k, Color(1, 1, 0.8))
			"ambar_kapagi":
				var p: Vector2 = n[2]
				var q := PackedVector2Array([p + Vector2(-34, 0) * k, p + Vector2(0, -20) * k, p + Vector2(34, 0) * k, p + Vector2(0, 20) * k])
				draw_colored_polygon(q, Color(0.32, 0.2, 0.1))
				for i in 4:
					draw_line(p + Vector2(-26 + i * 14, -4 - i * 3) * k, p + Vector2(-12 + i * 14, 8 - i * 3) * k, Color(0.2, 0.12, 0.05), 2.0)
				draw_string(ThemeDB.fallback_font, p + Vector2(-26, 34) * k, "merdiven", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 0.95, 0.8, 0.8))
			"sandik":
				var p: Vector2 = n[2]
				draw_colored_polygon(PackedVector2Array([p + Vector2(-14, -8) * k, p + Vector2(0, -16) * k, p + Vector2(14, -8) * k, p + Vector2(0, 0) * k]), Color(0.75, 0.55, 0.3))
				draw_colored_polygon(PackedVector2Array([p + Vector2(-14, -8) * k, p + Vector2(0, 0) * k, p + Vector2(0, 16) * k, p + Vector2(-14, 8) * k]), Color(0.55, 0.38, 0.18))
				draw_colored_polygon(PackedVector2Array([p + Vector2(14, -8) * k, p + Vector2(0, 0) * k, p + Vector2(0, 16) * k, p + Vector2(14, 8) * k]), Color(0.45, 0.3, 0.14))
			"fici":
				var p: Vector2 = n[2]
				draw_rect(Rect2(p + Vector2(-12, -30) * k, Vector2(24, 30) * k), Color(0.5, 0.3, 0.14))
				draw_set_transform(p + Vector2(0, -30) * k, 0, Vector2(1, 0.45))
				draw_circle(Vector2.ZERO, 12 * k, Color(0.62, 0.42, 0.2))
				draw_set_transform(Vector2.ZERO)
				draw_line(p + Vector2(-12, -20) * k, p + Vector2(12, -20) * k, Color(0.3, 0.3, 0.32), 2.0)
				draw_line(p + Vector2(-12, -8) * k, p + Vector2(12, -8) * k, Color(0.3, 0.3, 0.32), 2.0)
			"fener":
				var p: Vector2 = n[2]
				var a := 0.6 + 0.3 * sin(_zaman * 4.0)
				draw_circle(p, 50 * k, Color(1, 0.8, 0.3, 0.15 * a))
				draw_circle(p, 10 * k, Color(1, 0.85, 0.4))
			"yatak":
				var p: Vector2 = n[2]
				draw_colored_polygon(PackedVector2Array([p + Vector2(-36, 0) * k, p + Vector2(-4, -18) * k, p + Vector2(36, 2) * k, p + Vector2(4, 20) * k]), Color(0.55, 0.36, 0.18))
				draw_colored_polygon(PackedVector2Array([p + Vector2(-30, -3) * k, p + Vector2(-4, -16) * k, p + Vector2(28, 0) * k, p + Vector2(4, 14) * k]), Color(0.93, 0.93, 0.88))
			"hamak":
				var p: Vector2 = n[2]
				draw_line(p + Vector2(-40, -22) * k, p + Vector2(-40, 4) * k, Color(0.4, 0.25, 0.12), 3.0)
				draw_line(p + Vector2(40, -2) * k, p + Vector2(40, 24) * k, Color(0.4, 0.25, 0.12), 3.0)
				var ag := PackedVector2Array()
				for i in 9:
					var t := i / 8.0
					ag.append(p + Vector2(-40 + 80 * t, -22 + 20 * t + sin(t * PI) * 14) * k)
				draw_polyline(ag, Color(0.85, 0.78, 0.6), 7.0 * k)
			"kazan":
				var p: Vector2 = n[2]
				draw_circle(p + Vector2(0, 2) * k, 16 * k, Color(1, 0.5, 0.1, 0.5 + 0.2 * sin(_zaman * 7.0)))   # ateş
				draw_rect(Rect2(p + Vector2(-16, -24) * k, Vector2(32, 22) * k), Color(0.2, 0.2, 0.22))
				draw_set_transform(p + Vector2(0, -24) * k, 0, Vector2(1, 0.45))
				draw_circle(Vector2.ZERO, 16 * k, Color(0.75, 0.55, 0.3))
				draw_set_transform(Vector2.ZERO)
				for i in 2:
					var b := fmod(_zaman * 0.8 + i * 0.5, 1.0)
					draw_circle(p + Vector2(-4 + i * 8, -30 - b * 26) * k, (4 + b * 4) * k, Color(1, 1, 1, 0.35 * (1.0 - b)))
			"merdiven":
				var p: Vector2 = n[2]
				var tepe := p + Vector2(0, -90) * k
				for yan in [-12.0, 12.0]:
					draw_line(p + Vector2(yan, 0) * k, tepe + Vector2(yan, 0) * k, Color(0.5, 0.32, 0.15), 4.0 * k)
				for i in 6:
					var s := p + (tepe - p) * (0.1 + 0.16 * i)
					draw_line(s + Vector2(-12, 0) * k, s + Vector2(12, 0) * k, Color(0.62, 0.42, 0.2), 3.0 * k)
				draw_rect(Rect2(tepe + Vector2(-26, -10) * k, Vector2(52, 12) * k), Color(1, 0.9, 0.6, 0.25))   # yukarıdan süzülen ışık
				draw_string(ThemeDB.fallback_font, p + Vector2(-30, 22) * k, "merdiven", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 0.95, 0.8, 0.8))
			"kafes":
				var p: Vector2 = n[2]
				draw_colored_polygon(PackedVector2Array([p + Vector2(-60, 0) * k, p + Vector2(0, -34) * k, p + Vector2(60, 0) * k, p + Vector2(0, 34) * k]), Color(0.12, 0.1, 0.1, 0.4))
			"masa":
				var p: Vector2 = n[2]
				draw_colored_polygon(PackedVector2Array([p + Vector2(-40, -10) * k, p + Vector2(0, -32) * k, p + Vector2(40, -10) * k, p + Vector2(0, 12) * k]), Color(0.5, 0.3, 0.15))
				draw_colored_polygon(PackedVector2Array([p + Vector2(-16, -16) * k, p + Vector2(0, -25) * k, p + Vector2(18, -15) * k, p + Vector2(2, -6) * k]), Color(0.92, 0.86, 0.68))
			"rehine":
				var p: Vector2 = n[2]
				var rh: Dictionary = rehineler[n[3]].get("uyeden", {})
				Kar.ciz(self, "", p, Vector2(-0.3, 1), 0.0, false, 0.95 * k, _zaman + n[3], "", str(rh.get("palet", "dusman_tayfa")), float(rh.get("ton", 0.2)))
				draw_line(p + Vector2(-8, -12) * k, p + Vector2(8, -12) * k, Color(0.65, 0.65, 0.7), 2.5)
				cizilen_karakter += 1
				# önündeki parmaklıklar
				for i in 3:
					draw_line(p + Vector2(-14 + i * 14, -66) * k, p + Vector2(-14 + i * 14, 6) * k, Color(0.35, 0.35, 0.4), 3.0)
			"kisi":
				var id: String = n[2]
				var y: Dictionary = _yerler[id]
				var u := _uye(id)
				var p := _ekran(y)
				var palet: String = KG.gorunum(u, id == "kaptan").palet
				var yuruyor: bool = y.yol.size() > 0
				var yon := Vector2(0.3, 1)
				if yuruyor:
					var sonraki: Vector2 = y.yol[0]
					var fark := iso(sonraki.x, sonraki.y) - iso(y.uv.x, y.uv.y)
					if fark.length() > 0.5:
						yon = fark.normalized()
				var uyuyor: bool = y.etkinlik == "uyku" and not yuruyor and float(y.varis) >= 0.0
				if y.istasyon == "revir_yatak" or uyuyor:
					KG.yatik_ciz(self, u, p + Vector2(4, -8) * k, 1.1 * k, false, id == "kaptan")
					if str(u.get("durum", "")) == "baygin" or uyuyor:
						var z := fmod(_zaman + y.faz, 2.0)
						draw_string(ThemeDB.fallback_font, p + Vector2(-16 + z * 4, -30 - z * 8), "zZ", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 1.0 - z * 0.45))
				else:
					KG.ciz(self, u, p, yon, _zaman * (16.0 if y.kos else 9.0) if yuruyor else 0.0, yuruyor, 1.35 * k, _zaman + y.faz, "", id == "kaptan")   # G12
					if y.etkinlik == "yemek" and not yuruyor:
						draw_circle(p + Vector2(12, -34) * k, 7 * k, Color(0.55, 0.35, 0.18))   # çorba kâsesi
						draw_circle(p + Vector2(12, -36) * k, 5 * k, Color(0.95, 0.8, 0.45))
					if y.kos and yuruyor:
						draw_string(ThemeDB.fallback_font, p + Vector2(14, -70) * k, "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.3, 0.2))
					if id == "kaptan":
						KG.kaydet("gemi_ici", u, true)
					if y.istasyon.begins_with("top:") and sin(_zaman * 2.0 + y.faz) > 0.9:
						draw_circle(p + Vector2(30, -50) * k, 6 * k, Color(0.9, 0.9, 0.9, 0.6))
				cizilen_karakter += 1
				var ad := str(u.get("ad", "Kaptan")) if id != "kaptan" else "Kaptan"
				var f := ThemeDB.fallback_font
				var w := f.get_string_size(ad, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
				var ap := p + Vector2(-w / 2.0, -84 * k)
				draw_string_outline(f, ap, ad, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0.05, 0.03, 0.02))
				draw_string(f, ap, ad, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.88, 0.45) if not u.get("yedek", false) else Color(0.7, 0.7, 0.8))
				if u.get("yedek", false):
					draw_string(f, ap + Vector2(0, -16), "YEDEK", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.8, 0.8, 0.95))
				if id == _secili:
					draw_set_transform(p, 0, Vector2(1, 0.5))
					draw_arc(Vector2.ZERO, 26 * k, 0, TAU, 22, Color(1, 0.9, 0.4), 3.0)
					draw_set_transform(Vector2.ZERO)
