extends Node2D
## Denizdeki AI korsan gemileri — YAŞAYAN DÜNYA (G7). Kayıtlar dunya_sim.gd'dedir (liste = sim.liste): her korsanın kendi
## gemisi (sınıf + eşya, katmanlı çizim gemi_gorunum.gd), kadrosu, altını ve ünü vardır; zamanla büyür.
## Bu düğüm hareketi ve çizimi yapar: oyuncuya yakın olanlar her karede, uzaktakiler 0,5 sn'de bir kaba adımla
## (telefon performansı). Saldırgan kişilik oyuncuyu daha uzaktan görür ve kovalar, tüccar pek kovalamaz.
## Yakına gelince saldiri sinyali → karşılaşma konuşması → Match-3 savaşı (korsanın O ANKİ gücüyle).

signal saldiri(korsan: Dictionary)

const V := preload("res://betikler/varlik.gd")
const GemiGorunum := preload("res://betikler/gemi_gorunum.gd")
const Dukkan := preload("res://betikler/dukkan.gd")
const ADLAR := ["Kara Martı", "Paslı Çapa", "Kızıl Dalga", "Kör Ahtapot", "Yırtık Sancak", "Tuzlu Diş", "Gece Köpeği", "Demir Kanca"]
const GORUS := 520.0
const SALDIRI_MESAFE := 150.0
const YAKIN := 1700.0            # bu mesafeden uzaktakiler seyrek güncellenir
const UZAK_ADIM := 0.5

var deniz: Node2D
var gemi: Node2D
var sim: Node                    # dunya_sim.gd
var liste: Array = []
var etkin := true                # savaş sırasında dolaşma durur
var _rng := RandomNumberGenerator.new()
var _zaman := 0.0
var _uzak_sayac := 0.0
var cizilen := 0                 # deneme: son karede çizilen korsan gemisi


func kur() -> void:
	_rng.seed = 61
	liste = sim.liste


## Savaşta yenilen korsan batar (dünya simülasyonu birkaç gün sonra yerine yenisini doğurur).
func batir(k: Dictionary) -> void:
	sim.batir(k)


func _process(delta: float) -> void:
	_zaman += delta
	if not etkin:
		queue_redraw()
		return
	_uzak_sayac += delta
	var uzak_adim := _uzak_sayac >= UZAK_ADIM
	for k in liste:
		if float(k.batik) > 0.0:
			continue
		var mesafe: float = (k.p as Vector2).distance_to(gemi.position)
		var dt := delta
		if mesafe > YAKIN:
			if not uzak_adim:
				continue
			dt = _uzak_sayac
		k.bekleme = maxf(0.0, float(k.bekleme) - dt)
		var kis: Dictionary = sim.kisilik(k)
		var gorus := GORUS * float(kis.get("kovalama", 1.0))
		var hiz := 60.0 * Dukkan.gemi_harita_hiz(k.gemi)
		if mesafe < gorus and float(k.bekleme) <= 0.0 and not deniz.limanda_mi(gemi.position):
			k.hedef = gemi.position   # kovala
			hiz = 105.0 * Dukkan.gemi_harita_hiz(k.gemi)
		elif (k.p as Vector2).distance_to(k.hedef) < 30.0:
			k.hedef = sim.yeni_hedef(k)
		var fark: Vector2 = (k.hedef as Vector2) - (k.p as Vector2)
		if fark.length() > 1.0:
			k.aci = rotate_toward(float(k.aci), fark.angle(), 1.8 * dt)
			k.p = (k.p as Vector2) + Vector2.from_angle(float(k.aci)) * hiz * dt
		var c: Dictionary = deniz.carpisma(k.p)
		if c.itme != Vector2.ZERO:
			k.p = (k.p as Vector2) + c.itme
			k.hedef = (k.p as Vector2) + Vector2.from_angle(_rng.randf() * TAU) * 300.0
		if mesafe < SALDIRI_MESAFE and float(k.bekleme) <= 0.0 and not deniz.limanda_mi(gemi.position):
			k.bekleme = 20.0
			saldiri.emit(k)
	if uzak_adim:
		_uzak_sayac = 0.0
	queue_redraw()


func gorunur_mu(k: Dictionary) -> bool:
	return float(k.batik) <= 0.0 and deniz.acik_mi(k.p)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var ekran := get_viewport_rect().size
	var kamera_merkez := gemi.position
	cizilen = 0
	for k in liste:
		if float(k.batik) > 0.0:
			continue
		if absf(k.p.x - kamera_merkez.x) > ekran.x + 200 or absf(k.p.y - kamera_merkez.y) > ekran.y + 200:
			continue   # ekran dışı: çizme (telefon performansı)
		var sis_alti: bool = not deniz.acik_mi(k.p)
		GemiGorunum.ciz(self, k.gemi, k.p, float(k.aci), 1.0, _zaman + float(k.no), 1.0 - float(k.get("govde", 100.0)) / 100.0, 0.35 if sis_alti else 1.0)
		cizilen += 1
		if sis_alti:
			continue
		var yazi_s: String = "%s (Sv %d)" % [k.ad, int(k.get("seviye", 1))]
		var gen := font.get_string_size(yazi_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var yp: Vector2 = k.p + Vector2(-gen / 2.0, -GemiGorunum.boyut(k.gemi).x * 0.55 - 20)
		draw_string_outline(font, yp, yazi_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, Color(0.25, 0.02, 0.02, 0.9))
		draw_string(font, yp, yazi_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 0.75, 0.65))
		# Kovalama uyarısı
		if k.p.distance_to(gemi.position) < GORUS and float(k.bekleme) <= 0.0:
			draw_string_outline(font, yp + Vector2(gen / 2.0 - 6, -22), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 6, Color(0, 0, 0))
			draw_string(font, yp + Vector2(gen / 2.0 - 6, -22), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 0.3, 0.2))
