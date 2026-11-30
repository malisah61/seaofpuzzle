extends Node2D
## Denizdeki AI korsan gemileri — YAŞAYAN DÜNYA (G7). Kayıtlar dunya_sim.gd'dedir (liste = sim.liste): her korsanın kendi
## gemisi (sınıf + eşya, katmanlı çizim gemi_gorunum.gd), kadrosu, altını ve ünü vardır; zamanla büyür.
## Bu düğüm hareketi ve çizimi yapar: oyuncuya yakın olanlar her karede, uzaktakiler 0,5 sn'de bir kaba adımla
## (telefon performansı). Saldırgan kişilik oyuncuyu daha uzaktan görür ve kovalar, tüccar pek kovalamaz.
## Yakına gelince saldiri sinyali → karşılaşma konuşması → Match-3 savaşı (korsanın O ANKİ gücüyle).
## G17: aynı liste tüccar, donanma, balıkçı ve kaçakçı gemilerini de taşır (sim.tur). YAKIN içindekiler TAM simüle edilir
## (kovalama, çarpışma, karşılaşma), uzaktakiler sim.soyut_adim ile 0,5 sn'de bir (düğümsüz, toplu çizimde de yok).
## Barışçıl gemiler kovalamaz; oyuncu yanlarına sokulursa (YANASMA) karşılaşma açılır ve oyuncu bordalamayı seçebilir.
## Donanma, oyuncunun kötü ünü eşiği aşınca korsan gibi kovalar.

signal saldiri(korsan: Dictionary)
## G9: korsan takibi bıraktı (neden: "uzak" | "sure" | "guvenli") → oyun "Kaçtın!" bildirir.
signal kacildi(korsan: Dictionary, neden: String)

const V := preload("res://betikler/varlik.gd")
const GemiGorunum := preload("res://betikler/gemi_gorunum.gd")
const Dukkan := preload("res://betikler/dukkan.gd")
const ADLAR := ["Kara Martı", "Paslı Çapa", "Kızıl Dalga", "Kör Ahtapot", "Yırtık Sancak", "Tuzlu Diş", "Gece Köpeği", "Demir Kanca"]
const GORUS := 520.0
const SALDIRI_MESAFE := 150.0
const YAKIN := 1700.0            # bu mesafeden uzaktakiler seyrek güncellenir
const UZAK_ADIM := 0.5
const UZAK_KARE := 8   # G22: kare başına en çok bu kadar soyut (uzak) gemi adımı
var _udt := PackedFloat32Array()   # uzak gemi başına biriken süre
## G9 takip kuralları: görüş × BIRAKMA_KAT mesafeyi aşınca, TAKIP_SURE (× kişilik) dolunca ya da oyuncu liman/kıyı
## güvenli bölgesine girince takip biter; korsan TAKIP_ARA sn yeniden kovalamaz ve kendi rotasına döner.
const BIRAKMA_KAT := 1.5
const TAKIP_SURE := 16.0
const TAKIP_ARA := 30.0
const KOVALAMA_HIZ := 150.0      # oyuncu tabanı 175 (gemi.gd): iyi rüzgar + yelken yükseltmesiyle kaçılabilir
const DOLASMA_HIZ := 60.0
const YANASMA := 120.0           # G17: barışçıl gemiye bu kadar sokulunca karşılaşma (oyuncu saldırmayı seçebilir)
const TUR_YAZI := {"korsan": Color(1, 0.75, 0.65), "tuccar": Color(1, 0.92, 0.55), "donanma": Color(0.7, 0.85, 1.0), "balikci": Color(0.92, 0.96, 1.0), "kacakci": Color(0.85, 0.7, 1.0)}

var deniz: Node2D
var gemi: Node2D
var sim: Node                    # dunya_sim.gd
var liste: Array = []
var etkin := true                # savaş sırasında dolaşma durur
var _rng := RandomNumberGenerator.new()
var _zaman := 0.0
var _uzak_sayac := 0.0
var cizilen := 0                 # deneme: son karede çizilen korsan gemisi
var tam_say := 0                 # G17: son güncellemede tam simüle edilen gemi
var soyut_say := 0               # G17: soyut (uzak) simüle edilen gemi
var gecis := {"tama": 0, "soyuta": 0}   # G17: yakın↔uzak geçişleri (deneme)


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
	var guvenli := guvenli_bolge(gemi.position)
	var tam := 0
	var soyut := 0
	if _udt.size() != liste.size():
		_udt.resize(liste.size())
	var islenen := 0
	for i in liste.size():
		var k: Dictionary = liste[i]
		if float(k.batik) > 0.0:
			continue
		var mesafe: float = (k.p as Vector2).distance_to(gemi.position)
		var dt := delta
		if mesafe > YAKIN:
			# G17: SOYUT simülasyon (uzak): yalnız rotada ilerler, kovalama/karşılaşma yok
			if bool(k.get("tam", false)):
				k.tam = false
				k.takipte = false
				gecis.soyuta += 1
			soyut += 1
			# G22: uzak gemiler hep birlikte aynı karede değil, sırayla (kare başına en çok UZAK_KARE gemi) ilerler
			_udt[i] += delta
			if _udt[i] >= UZAK_ADIM and islenen < UZAK_KARE:
				sim.soyut_adim(k, _udt[i])
				_udt[i] = 0.0
				islenen += 1
			continue
		_udt[i] = 0.0
		if not bool(k.get("tam", false)):
			k.tam = true
			gecis.tama += 1
		tam += 1
		k.bekleme = maxf(0.0, float(k.bekleme) - dt)
		if sim.demir_isle(k, dt):
			continue   # G13: limanda demirli, kaptanı karada
		var hiz := DOLASMA_HIZ * Dukkan.gemi_harita_hiz(k.gemi)
		var dusman: bool = sim.dusman_oyuncu(k) if sim.has_method("dusman_oyuncu") else true
		if not dusman:
			# G17: barışçıl gemi — kovalamaz; oyuncu sokulursa karşılaşma (bordala ya da selamla geç)
			if bool(k.get("takipte", false)):
				k.takipte = false
			if (k.p as Vector2).distance_to(k.hedef) < 30.0:
				k.hedef = sim.hedefe_vardi(k)
			_ilerle(k, hiz, dt)
			if mesafe < YANASMA and float(k.bekleme) <= 0.0:
				k.bekleme = 30.0
				saldiri.emit(k)
			continue
		k.takip_ara = maxf(0.0, float(k.get("takip_ara", 0.0)) - dt)
		if bool(k.get("takipte", false)):
			k.takip = float(k.get("takip", 0.0)) + dt
			var neden := takip_birak_nedeni(k, mesafe, guvenli)
			if neden != "":
				takibi_birak(k, neden)
			else:
				k.hedef = gemi.position
				hiz = kovalama_hizi(k)
		elif mesafe < gorus_menzili(k) and float(k.bekleme) <= 0.0 and float(k.takip_ara) <= 0.0 and not guvenli:
			k.takipte = true   # kovala
			k.takip = 0.0
			k.hedef = gemi.position
			hiz = kovalama_hizi(k)
		elif (k.p as Vector2).distance_to(k.hedef) < 30.0:
			k.hedef = sim.hedefe_vardi(k)
		_ilerle(k, hiz, dt)
		if mesafe < SALDIRI_MESAFE and float(k.bekleme) <= 0.0 and not guvenli and float(k.takip_ara) <= 0.0:
			k.bekleme = 20.0
			k.takipte = false
			saldiri.emit(k)
	tam_say = tam
	soyut_say = soyut
	sim.tam_say = tam
	sim.soyut_say = soyut
	queue_redraw()


## Tam simülasyon adımı: hedefe dön, ilerle, karaya/kayaya çarpınca sapar.
func _ilerle(k: Dictionary, hiz: float, dt: float) -> void:
	var fark: Vector2 = (k.hedef as Vector2) - (k.p as Vector2)
	if fark.length() > 1.0:
		k.aci = rotate_toward(float(k.aci), fark.angle(), 1.8 * dt)
		k.p = (k.p as Vector2) + Vector2.from_angle(float(k.aci)) * hiz * dt
	var c: Dictionary = deniz.carpisma(k.p)
	if c.itme != Vector2.ZERO:
		k.p = (k.p as Vector2) + c.itme
		k.hedef = (k.p as Vector2) + Vector2.from_angle(_rng.randf() * TAU) * 300.0


## G9: korsanın oyuncuyu fark ettiği mesafe (kişiliğe göre).
func gorus_menzili(k: Dictionary) -> float:
	return GORUS * float(sim.kisilik(k).get("kovalama", 1.0))


## G9: kovalama hızı gemi sınıfına (sandal hızlı, kalyon ağır) ve yelken yükseltmesine göre; kişilik çarpanı:
## saldırgan biraz daha hızlı, tüccar ağır.
func kovalama_hizi(k: Dictionary) -> float:
	var kis := float(sim.kisilik(k).get("kovalama", 1.0))
	return KOVALAMA_HIZ * Dukkan.gemi_harita_hiz(k.gemi) * (0.9 + 0.1 * kis)


## G9: liman çevresi ve kıyı güvenli bölgedir (korsan orada takip etmez/saldırmaz).
func guvenli_bolge(p: Vector2) -> bool:
	return deniz.limanda_mi(p)


## G9: takip bırakma nedeni; boş = takip sürüyor.
func takip_birak_nedeni(k: Dictionary, mesafe: float, guvenli: bool) -> String:
	if guvenli:
		return "guvenli"
	if mesafe > gorus_menzili(k) * BIRAKMA_KAT:
		return "uzak"
	if float(k.get("takip", 0.0)) > TAKIP_SURE * float(sim.kisilik(k).get("kovalama", 1.0)):
		return "sure"
	return ""


func takibi_birak(k: Dictionary, neden: String) -> void:
	k.takipte = false
	k.takip = 0.0
	k.takip_ara = TAKIP_ARA
	k.hedef = sim.yeni_hedef(k)
	kacildi.emit(k, neden)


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
		var t := str(k.get("tur", "korsan"))
		var yazi_s: String = "%s (Sv %d)" % [k.ad, int(k.get("seviye", 1))] if t == "korsan" or t == "donanma" else str(k.ad)
		var gen := font.get_string_size(yazi_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var yp: Vector2 = k.p + Vector2(-gen / 2.0, -GemiGorunum.boyut(k.gemi).x * 0.55 - 20)
		draw_string_outline(font, yp, yazi_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, Color(0.25, 0.02, 0.02, 0.9))
		draw_string(font, yp, yazi_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, TUR_YAZI.get(t, Color(1, 0.75, 0.65)))
		# Kovalama uyarısı
		if bool(k.get("takipte", false)):
			draw_string_outline(font, yp + Vector2(gen / 2.0 - 6, -22), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 6, Color(0, 0, 0))
			draw_string(font, yp + Vector2(gen / 2.0 - 6, -22), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 0.3, 0.2))
