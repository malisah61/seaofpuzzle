extends Node2D
## Sea of Puzzle — ana oyun.
## Denizde joystick ya da dokunulan yere yelken açılır; gemi istasyonları (Yelken, Tamir, Pompa, Top) puzzle ile çalışır.
## Kasaba adalarında gemiden inilir: korsan joystick'le yürür, NPC'lerle konuşur (dallanan diyalog, dostluk, görevler),
## eşleştirme (Candy Crush tarzı) ve tetris mini oyunları oynanır. Korsanla karşılaşınca konuşma penceresinden
## dövüş türü seçilir. Durum user://kayit.json'a kaydedilir.
## TÜM SAVAŞLAR eş zamanlı Match-3 dövüşüyle yapılır (betikler/savas/savas_yoneticisi.gd, TASARIM.md):
## karşılaşmada "Bordala" (kaptan + mürettebat) ya da "Kaptan düellosu" seçilir.
## Komut satırı: -- --onizleme=klasor  (ekran görüntüsü alır)  |  -- --deneme  (kısa çalışma testi)

const DUNYA := Vector2(24000, 18000)   # G15: büyük açık dünya (eski 10000x7500 = başlangıç bölgesi Tropik Sığlar)
const KasabaBetik := preload("res://betikler/kasaba.gd")
const KasabaUretici := preload("res://betikler/harita/kasaba_uretici.gd")
const DiyalogBetik := preload("res://betikler/diyalog.gd")
const KAYIT := "user://kayit.json"
const KORSAN_HIZ := 165.0
const VARSAYILAN_DOSTLUK := {"hatice": 45.0, "riza": 40.0, "kaptan": 50.0, "falci": 40.0, "selim": 35.0, "efe": 55.0, "komutan": 30.0,
	"ferhat": 40.0, "yusuf": 45.0, "nuri": 40.0, "nazli": 40.0, "sevda": 35.0,
	"piri": 45.0, "leyla": 50.0, "hizir": 40.0, "kemal": 45.0, "zeki": 35.0}
const DenizBetik := preload("res://betikler/deniz.gd")
const SisBetik := preload("res://betikler/sis.gd")
const HazineBetik := preload("res://betikler/hazineler.gd")
const GemiBetik := preload("res://betikler/gemi.gd")
const ArayuzBetik := preload("res://betikler/arayuz.gd")
const SesBetik := preload("res://betikler/ses_yoneticisi.gd")
const KorsanBetik := preload("res://betikler/korsanlar.gd")
const SavasBetik := preload("res://betikler/savas/savas_yoneticisi.gd")
const Rpg := preload("res://betikler/durum/rpg.gd")
const Motor := preload("res://betikler/savas/match3_motoru.gd")
const AI := preload("res://betikler/savas/murettebat_ai.gd")
const Match3Deneme := preload("res://betikler/savas/match3_deneme.gd")
const CanavarBetik := preload("res://betikler/canavarlar.gd")
const BaskinBetik := preload("res://betikler/puzzle/baskin.gd")
const Dukkan := preload("res://betikler/dukkan.gd")
const DukkanEkrani := preload("res://betikler/dukkan_ekrani.gd")
const GemiGorunum := preload("res://betikler/gemi_gorunum.gd")
const DunyaSim := preload("res://betikler/dunya_sim.gd")
const LimanBetik := preload("res://betikler/liman.gd")
const SansOyunu := preload("res://betikler/sans_oyunu.gd")
const Ticaret := preload("res://betikler/ticaret.gd")
const DenemeG8 := preload("res://betikler/deneme_g8.gd")
const DenemeG15 := preload("res://betikler/deneme_g15.gd")
const Satici := preload("res://betikler/satici.gd")
const DenemeG16 := preload("res://betikler/deneme_g16.gd")
const V := preload("res://betikler/varlik.gd")
const Karakter := preload("res://betikler/karakter.gd")
const Isitici := preload("res://betikler/isitici.gd")
const PUZZLELER := {
	"yelken": preload("res://betikler/puzzle/yelken.gd"),
	"tamir": preload("res://betikler/puzzle/tamir.gd"),
	"pompa": preload("res://betikler/puzzle/pompa.gd"),
	"top": preload("res://betikler/puzzle/top.gd"),
}

var deniz: Node2D
var sis: Node2D
var hazineler: Node2D
var gemi: Node2D
var kamera: Camera2D
var arayuz: CanvasLayer
var altin := 0
var acik_istasyon := ""
var _paneller := {}
var _carpisma_bekleme := 0.0
var _limanda := false
var ses: Node
var korsanlar: Node2D
var savas: Control
var savasta := false
var _savas_korsan: Dictionary = {}
var son_savas_sonucu := ""
var canavarlar: Node2D
var son_savas_raporu := {}
# Kara, kasaba ve konuşma (çekirdek durum)
var kasabalar: Array = []
var diyalog: CanvasLayer
var durum := {"dostluk": {}, "gorev": {}, "murettebat": {}, "rehineler": [], "moral": 70.0,
	"gemi": {}, "sandik": [], "un": 0.0, "zafer": 0, "yenilgi": 0, "kargo": {}, "saticilar": {}}
# G3/G6/G7: dükkân, gemi içi, korsanlar tablosu ve yaşayan dünya
var sim: Node
var dukkan_ekrani: Control
var gemi_ici: Control
var korsan_tablosu: Control
var limanlar: Node2D             # Aşama C: liman sahipliği, vergi, garnizon, kuşatma (betikler/liman.gd)
var liman_ekrani: Control
var dukkan_alim: Array = []      # limandan açılan tayfa dükkânında kiralanabilir sınıflar (boş = hepsi)
var _liman_kontrol := 0.0
var _yakin_liman: Dictionary = {}
var _savas_npc := ""             # karada NPC ile düello (talim) sonrası konuşmaya dönülür
var _rng := RandomNumberGenerator.new()
var savas_dusman_kadrosu: Array = []
var son_ipucu := Vector2.ZERO
var karada := false
var korsan_kara := {"p": Vector2.ZERO, "yon": Vector2.DOWN, "adim": 0.0, "yuruyor": false}
var aktif_kasaba: Node2D
var _eylem := ""
var _yakin_npc := ""
var _mini_oyun := {}            # açık mini oyun: {tur: korsan|dostane|tetris, npc, kazan, kaybet, rakip}
var baskin: Control             # denizde ya da meyhanede açılan eşleştirme baskını
var _karsilasma: Dictionary = {}
var test_modu := false
var _kayit_sayac := 0.0
var son_mini_sonuc := ""
## G15: kasaba verisi olan adalar (sıra = kasaba no = sim.kasaba_iskeleleri sırası). Tembel kasabalar (kasaba_uretici
## ile üretilen) yalnız gemi yakındayken düğüm olarak kurulur; uzaklaşınca silinir (karaya çıkılan asla silinmez).
var kasaba_adalari: Array = []
var _tembel_kasaba := {}         # kasaba no → KasabaBetik
var _tembel_sayac := 0.0
var _son_bolge := ""
const TEMBEL_KUR := 4200.0
const TEMBEL_SIL := 7000.0


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.3, 0.6, 0.8))   # G1: kamera kenarında bile siyah değil deniz rengi
	# G22: 120/180/240 Hz ekranlı telefonlarda 60 FPS'e sabitle (ısınma ve kare düşmesi olmasın; 60'ın katı olduğu için
	# V-Sync ile pürüzsüz). 90/144 Hz ekranda sınır konmaz (katı olmadığından takılmalı görünürdü).
	if OS.has_feature("mobile"):
		var hz := DisplayServer.screen_get_refresh_rate()
		if hz > 100.0 and absf(hz / 60.0 - roundf(hz / 60.0)) < 0.05:
			Engine.max_fps = 60
	_dokulari_on_yukle()
	Karakter.sayfalari_on_yukle()   # G22: tüm sprite sayfaları arka planda (ilk çizimde takılma olmasın)
	add_child(Isitici.new())   # G22: yazı tipi glifleri karelere bölünerek ısıtılır
	_rng.randomize()
	ses = SesBetik.new()
	add_child(ses)
	var su := ColorRect.new()
	su.size = DUNYA
	var mat := ShaderMaterial.new()
	mat.shader = load("res://betikler/su.gdshader")
	su.material = mat
	su.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(su)

	deniz = DenizBetik.new()
	add_child(deniz)
	deniz.tohum = _dunya_tohumu()   # G15: kayıttaki tohum (yoksa yeni oyunda rastgele, denemede sabit)
	deniz.kasaba_uretici = kasaba_verisi_uret   # G15+G16: yerleşim adaları karaya çıkılabilir kasaba olur
	deniz.olustur(DUNYA)

	for a in deniz.adalar:
		if a.kasaba != null:
			kasaba_adalari.append(a)
			if not a.get("tembel", false):
				var k := KasabaBetik.new()
				add_child(k)
				k.kur(a.kasaba, a, self)
				kasabalar.append(k)

	hazineler = HazineBetik.new()
	hazineler.deniz = deniz
	add_child(hazineler)

	gemi = GemiBetik.new()
	durum.gemi = Dukkan.yeni_gemi()
	gemi.veri = durum.gemi
	gemi.position = deniz.baslangic_noktasi()
	gemi.hasar_aldi.connect(_hasar_aldi)
	add_child(gemi)

	sim = DunyaSim.new()
	add_child(sim)
	sim.kur(deniz)
	# G13: AI korsanların kasaba limanlarındaki demir yerleri (oyuncunun yanaşma noktasının biraz altı)
	for i in kasabalar.size():
		kasabalar[i].no = kasaba_adalari.find(kasabalar[i].ada)
	for a in kasaba_adalari:
		sim.kasaba_iskeleleri.append((a.iskele as Vector2) + Vector2(3.0 * 64.0 + 60.0, 32.0) + Vector2(150, 200))
	sim.kolay = Rpg.zorluk == "kolay"
	sim.kasaba_alisveris = ai_kasaba_alisverisi   # G18: AI korsanlar satıcı stoğundan alır
	sim.haber.connect(_haber)
	sim.gun_bitti.connect(_gun_bitti_maas)
	limanlar = LimanBetik.new()
	add_child(limanlar)
	limanlar.kur(deniz, sim)
	limanlar.kolay = sim.kolay
	sim.limanlar = limanlar
	korsanlar = KorsanBetik.new()
	korsanlar.deniz = deniz
	korsanlar.gemi = gemi
	korsanlar.sim = sim
	korsanlar.kur()
	korsanlar.saldiri.connect(karsilasma)
	korsanlar.kacildi.connect(_takipten_kacildi)
	add_child(korsanlar)

	canavarlar = CanavarBetik.new()
	canavarlar.deniz = deniz
	canavarlar.gemi = gemi
	canavarlar.kur()
	canavarlar.saldiri.connect(karsilasma)
	add_child(canavarlar)

	sis = SisBetik.new()
	sis.deniz = deniz
	sis.z_index = 20
	add_child(sis)

	kamera = Camera2D.new()
	kamera.position_smoothing_enabled = true
	kamera.position_smoothing_speed = 6.0
	kamera.limit_left = 0
	kamera.limit_top = 0
	kamera.limit_right = int(DUNYA.x)
	kamera.limit_bottom = int(DUNYA.y)
	add_child(kamera)
	kamera.position = gemi.position
	kamera.make_current()

	arayuz = ArayuzBetik.new()
	add_child(arayuz)
	arayuz.kur(self)
	arayuz.istasyon_secildi.connect(istasyon_ac)
	arayuz.eylem_basildi.connect(eylem_bas)
	arayuz.menu_secildi.connect(menu_ac)

	diyalog = DiyalogBetik.new()
	diyalog.oyun = self
	add_child(diyalog)
	diyalog.etki_istendi.connect(_etki)
	diyalog.oyun_istendi.connect(_mini_oyun_ac)
	diyalog.kapandi.connect(_diyalog_kapandi)

	deniz.kesfet(gemi.position)
	sis.yenile()
	deniz.parca_guncelle(gemi.position, get_viewport_rect().size, 0.0, true)
	murettebat_hazirla()
	arayuz.bildir("Joystick ile yelken aç! Kasabaya yanaşınca karaya çık.")

	var argumanlar := OS.get_cmdline_user_args()
	for a in argumanlar:
		if a == "--deneme" or a == "--dunya" or a == "--denge" or a == "--ekonomi" or a == "--performans" or a.begins_with("--onizleme="):
			test_modu = true
	sim.etkin = not test_modu   # denemeler simülasyonu elle ilerletir
	if not test_modu:
		kayit_yukle()
		ses.muzik("deniz")
	for a in argumanlar:
		if a.begins_with("--onizleme="):
			_onizleme(a.trim_prefix("--onizleme="))
		elif a == "--deneme":
			_test()
		elif a == "--dunya":
			_dunya_denemesi()   # yalnız 100 günlük dünya dengesi (hızlı ayar için)
		elif a == "--denge":
			preload("res://betikler/deneme_g20.gd").denge(self)   # G21: uzun AI-AI savaş simülasyonları
		elif a == "--ekonomi":
			_ekonomi_denemesi()   # G21(b): 20 saatlik ekonomi + G15/G16/G18 bağlantı denemeleri
		elif a == "--performans":
			_performans_denemesi()   # G22: kare süresi ölçümü (ortalama, %1 düşük, en kötü kare, spike)


func _performans_denemesi() -> void:
	await get_tree().process_frame
	var P := preload("res://betikler/performans.gd")
	var r: Array = await P.calistir(self)
	print(P.yazdir("G22 performans (" + RenderingServer.get_video_adapter_name() + ")", r))
	print("PERFORMANS DENEMESİ BİTTİ")
	get_tree().quit()


func _ekonomi_denemesi() -> void:
	await get_tree().process_frame
	await preload("res://betikler/deneme_g21.gd").calistir(self)
	print("EKONOMİ DENEMESİ BİTTİ")
	get_tree().quit()


## G15: dünya tohumu — kayıtta varsa o (aynı dünya), yoksa yeni oyunda rastgele; deneme/önizlemede sabit.
func _dunya_tohumu() -> int:
	for a in OS.get_cmdline_user_args():
		if a == "--deneme" or a == "--dunya" or a == "--ekonomi" or a == "--performans" or a.begins_with("--onizleme="):
			return DenizBetik.VARSAYILAN_TOHUM
	if FileAccess.file_exists(KAYIT):
		var d = JSON.parse_string(FileAccess.get_file_as_string(KAYIT))
		if d is Dictionary:
			var h = d.get("harita", {})
			if h is Dictionary and h.has("tohum"):
				return int(h.tohum)
			return DenizBetik.VARSAYILAN_TOHUM   # eski kayıt: tohumsuz dünya = varsayılan
	return randi() & 0x7fffffff


## G15: tembel kasabaları gemi yaklaşınca kurar, uzaklaşınca siler (telefon belleği).
func tembel_kasabalar_guncelle() -> void:
	var merkez := kamera_noktasi()
	for i in kasaba_adalari.size():
		var a: Dictionary = kasaba_adalari[i]
		if not a.get("tembel", false):
			continue
		var d := (a.merkez as Vector2).distance_to(merkez)
		if d < TEMBEL_KUR and not _tembel_kasaba.has(i):
			var k := KasabaBetik.new()
			add_child(k)
			move_child(k, deniz.get_index() + 1)   # gemilerin ve sisin altında çizilsin
			k.kur(a.kasaba, a, self)
			k.no = i
			kasabalar.append(k)
			_tembel_kasaba[i] = k
		elif d > TEMBEL_SIL and _tembel_kasaba.has(i):
			var k: Node2D = _tembel_kasaba[i]
			if k == aktif_kasaba and karada:
				continue
			if k == aktif_kasaba:
				aktif_kasaba = null
			kasabalar.erase(k)
			_tembel_kasaba.erase(i)
			k.queue_free()


## G15: yeni bölgeye girince kısa bildirim (ad + tehlike).
func _bolge_bildir() -> void:
	if karada or savasta:
		return
	var b: String = deniz.bolge_id(gemi.position)
	if b != _son_bolge:
		if _son_bolge != "":
			var bv: Dictionary = deniz.bolgeler.bolge(b)
			var t := float(bv.get("tehlike", 1.0))
			arayuz.bildir("%s — tehlike %s" % [str(bv.get("ad", b)), "düşük" if t < 1.2 else ("orta" if t < 1.6 else "YÜKSEK")])
		_son_bolge = b


## G15+G16 bağlantısı: dünya adasına tohumlu kasaba verisi (kasaba_uretici). Ada dikdörtgeni kasabanın boyutudur;
## 8x6 karodan küçük eski liman adaları karaya çıkılamayan iskele limanı olarak kalır.
func kasaba_verisi_uret(a: Dictionary) -> Dictionary:
	var r: Rect2 = a.rect
	var w := int(round(r.size.x / 64.0))
	var h := int(round(r.size.y / 64.0))
	if w < 8 or h < 6:
		return {}
	var girdi := {"tohum": int(a.get("tohum", 1)), "tur": str(a.get("tur", "koy")), "bolge": str(a.get("bolge", "tropik")),
		"ad": str(a.ad), "merkez": r.get_center(), "boyut": [w, h]}
	var kv := KasabaUretici.uret(girdi)
	kv["ad"] = str(a.ad)   # haritadaki adla aynı
	return kv


func panel_genisligi() -> float:
	return 560.0 if acik_istasyon != "" or baskin != null else 0.0


func istasyon_ac(ad: String) -> void:
	if savasta or baskin != null or ekran_acik():
		return   # savaş ya da taş oyunu sürerken istasyon değiştirilemez
	if acik_istasyon == ad:
		istasyon_kapat()
		return
	if acik_istasyon != "":
		_paneller[acik_istasyon].visible = false
	ses.cal("ac", -8.0)
	if not _paneller.has(ad):
		var p: Control = PUZZLELER[ad].new()
		p.gemi = gemi
		p.katki.connect(_katki)
		p.kapat_istendi.connect(istasyon_kapat)
		arayuz.add_child(p)
		_paneller[ad] = p
	_paneller[ad].visible = true
	acik_istasyon = ad
	arayuz.istasyon_vurgula(ad)


func istasyon_kapat() -> void:
	if acik_istasyon != "":
		_paneller[acik_istasyon].visible = false
	acik_istasyon = ""
	arayuz.istasyon_vurgula("")
	if _mini_oyun.get("tur", "") == "tetris":
		_mini_oyun_bitti(false)   # tetris görevi yarıda bırakıldı


func _katki(tur: String, miktar: float) -> void:
	match tur:
		"ruzgar":
			gemi.ruzgar = clampf(gemi.ruzgar + miktar, 0.0, 100.0)
		"tamir":
			gemi.govde = clampf(gemi.govde + miktar, 0.0, 100.0)
		"pompa":
			gemi.su = clampf(gemi.su - miktar, 0.0, 100.0)
		"hareket", "demir", "zincir", "ates", "harpun":
			gemi.jeton_ekle(tur, int(miktar))
		"duello":
			if baskin != null:
				_baskin_bitti(miktar > 0.0)
		"tetris_gorev":
			if _mini_oyun.get("tur", "") == "tetris":
				_mini_oyun_bitti(true)


# --- Savaş: eş zamanlı Match-3 dövüş (tek savaş mekaniği) ---------------------------

## Oyuncunun kalıcı kaptanı ve kadrosu (durum.murettebat); yoksa veri/murettebat.json'dan.
func murettebat_hazirla() -> void:
	if not durum.murettebat.has("kaptan"):
		durum.murettebat = {"kaptan": Rpg.yeni_kaptan(), "kadro": Rpg.yeni_kadro()}
	var kp: Dictionary = durum.murettebat.kaptan
	if not kp.has("kusanilan"):
		kp.kusanilan = (Dukkan.esya_verisi().get("baslangic", {}).get("kaptan", {"silah": "pasli_pala"}) as Dictionary).duplicate()
	Dukkan.uye_yenile(kp)
	for u in durum.murettebat.kadro:
		if not u.has("kusanilan"):
			u.kusanilan = {}
		Dukkan.uye_yenile(u)
	if (durum.gemi as Dictionary).is_empty():
		durum.gemi = Dukkan.yeni_gemi()
	gemi.veri = durum.gemi


## G4: savaş modu yere göre — KARADA teke tek kaptan düellosu (mürettebatsız), GEMİDEYKEN mürettebatlı bordalama.
## Canavarlar yalnız denizde (güvertede) karşılanır. İstenen mod ne olursa olsun bu kural uygulanır.
func savas_modu_yer() -> String:
	return "duello" if karada else "bordalama"


func ambar_kapasitesi() -> int:
	return Dukkan.gemi_ambar(durum.gemi)


## Savaşa alınacak kadro: ayaktakiler, yedeğe ayrılmamışlar (Gemi İçi'nden seçilir), gemi sınıfının kadro kapasitesi kadar.
func savas_kadrosu() -> Array:
	# G21(d): gemi taşıyabildiği kadar tayfa alır (Dukkan.gemi_kadro), savaşta ön safa sınıfın on_saf'ı kadar (en çok 6) çıkar
	return kadro().filter(func(u): return Rpg.ayakta(u) and not u.get("yedek", false)).slice(0, Rpg.on_saf_kapasitesi(str(durum.gemi.get("sinif", "slup"))))


## G20: yetenek ağacı paneli (kaptan + kadro; puan harcama kayda yazılır).
func yetenek_agaci_ac() -> void:
	var p: Control = preload("res://betikler/savas/yetenek_agaci.gd").new()
	arayuz.add_child(p)
	p.kur(kaptan(), kadro())
	arayuz.savas_modu(true)
	p.kapandi.connect(func(): arayuz.savas_modu(false); kayit_yaz())


## G21(d): savaşta ön safta olmayan ayaktaki tayfa (yedek): azalan getirili pasif bonus verir, bayılanın yerine geçer.
func yedek_kadro() -> Array:
	var on := savas_kadrosu()
	return kadro().filter(func(u): return Rpg.ayakta(u) and not on.has(u))


func kaptan() -> Dictionary:
	return durum.murettebat.kaptan


func kadro() -> Array:
	return durum.murettebat.kadro


## k: korsan ya da canavar. mod: "bordalama" (kaptan + kadro) | "duello" (yalnız kaptanlar).
func savas_baslat(k: Dictionary, tohum := -1, _mod_istek := "") -> void:
	if savasta or baskin != null:
		return
	var mod := savas_modu_yer()
	if diyalog.acik:
		diyalog.kapat()
	ekranlari_kapat()
	istasyon_kapat()
	murettebat_hazirla()
	# G3: kuşanılan eşya + (gemideyken) gemi yükseltmeleri savaş çarpanına yansır
	kaptan().ekipman = Dukkan.taraf_bonusu(kaptan(), savas_kadrosu(), durum.gemi, mod)
	savasta = true
	_savas_korsan = k
	gemi.hareketli = false
	gemi.joy = Vector2.ZERO
	korsanlar.etkin = false
	canavarlar.etkin = false
	ses.cal("carpma", -2.0)
	ses.muzik("savas")
	# Top istasyonunun gülleleri savaşa mürettebat enerjisi olarak taşınır
	var gulle := 0
	for m in gemi.mermi:
		gulle += int(gemi.mermi[m])
		gemi.mermi[m] = 0
	savas = SavasBetik.new()
	savas.test_modu = test_modu
	arayuz.add_child(savas)
	arayuz.savas_modu(true)
	savas.kur(self, k, kaptan(), savas_kadrosu(), mod, tohum, minf(60.0, gulle * 8.0) if mod != "duello" else 0.0)
	savas.kacis_sansi = 1.0 if test_modu else kacis_sansi(k)
	savas.bitti.connect(savas_bitti)


func savas_bitti(sonuc: String, rapor: Dictionary = {}) -> void:
	if not savasta:
		return
	savasta = false
	son_savas_sonucu = sonuc
	son_savas_raporu = rapor
	if savas != null:
		savas_dusman_kadrosu = savas.dusman.kadro
		savas.queue_free()
		savas = null
	arayuz.savas_modu(false)
	ses.muzik("deniz")
	korsanlar.etkin = true
	canavarlar.etkin = true
	var canavar_mi: bool = _savas_korsan.get("canavar", false)
	var talim: bool = _savas_korsan.get("talim", false)
	var sim_k: bool = _savas_korsan.has("kaptan") and _savas_korsan.has("gemi")
	var dusman_son: Array = savas_dusman_kadrosu
	var olen: Array = rapor.get("olenler", [])
	if sonuc == "zafer":
		durum.zafer = int(durum.zafer) + 1
		durum.un = float(durum.un) + (3.0 if talim else 10.0 + 5.0 * float(_savas_korsan.get("seviye", _savas_korsan.get("guc", 1))))
	elif sonuc == "yenilgi":
		durum.yenilgi = int(durum.yenilgi) + 1
	if _savas_korsan.get("_kara_duello", false):
		_kara_duello_bitti(sonuc, rapor)
		return
	if talim:
		# Karada NPC ile kaptan düellosu: gemi etkilenmez, konuşmaya dönülür
		kaptan().can = maxf(float(kaptan().can), float(kaptan().can_max) * 0.6)
		var npc := _savas_npc
		_savas_npc = ""
		kayit_yaz()
		if npc != "":
			diyalog.ac(npc, "talim_kazandin" if sonuc == "zafer" else "talim_kaybettin", _npc_degisken(npc))
		return
	durum.moral = clampf(float(durum.moral) + Rpg.moral_degisimi(sonuc == "zafer", olen.size()), 0.0, 100.0)
	for h in rapor.get("rehineler", []):
		durum.rehineler.append(h)
	if sonuc == "zafer":
		var brut := int(rapor.get("ganimet", 0))
		var bakim := int(round(brut * 0.25))   # bakım payı gövde onarımına
		altin += brut - bakim
		gemi.govde = minf(100.0, gemi.govde + bakim * 0.2)
		var ek := ""
		if not (rapor.get("rehineler", []) as Array).is_empty():
			ek = ", %d rehin ambarda" % (rapor.rehineler as Array).size()
		if canavar_mi:
			canavarlar.avla(_savas_korsan)
			if gorev_durumu("canavar_av") == "aktif":
				durum.gorev["canavar_av"] = "avlandi"
				ek += ", Balıkçı Kemal'e dön!"
			arayuz.bildir("Canavar avlandı! +%d altın" % (brut - bakim))
		elif _savas_korsan.has("liman"):
			# Aşama C: garnizon yenildi → liman oyuncunun (vergi her gün liman kasasına birikir)
			var l: Dictionary = limanlar.bul(str(_savas_korsan.liman))
			if not l.is_empty():
				var eski: String = limanlar.sahip_adi(l)
				limanlar.ele_gecir(l, "oyuncu")
				durum.un = float(durum.un) + 20.0
				sim._haber("Kaptan, %s ele geçirdi! (önceki: %s)" % [LimanBetik.ek_i(str(l.ad)), eski], false)
				arayuz.bildir("%s artık senin! Günlük vergi +%d" % [str(l.ad), int(l.vergi)])
		else:
			if sim_k:
				# G7: yenilen AI korsan altınının bir kısmını, ölen/rehin düşen tayfasını kaybeder ve batar
				var yagma := int(float(_savas_korsan.altin) * float(Rpg.veri("ekonomi").get("savas", {}).get("ai_yagma_orani", 0.35)))
				altin += yagma
				var rehin_adlari: Array = (rapor.get("rehineler", []) as Array).map(func(r): return str(r.ad))
				sim.oyuncu_yendi(_savas_korsan, rehin_adlari, dusman_son, yagma)
				ek += ", yağma +%d" % yagma
			else:
				korsanlar.batir(_savas_korsan)
			_kara_marti_kontrol(_savas_korsan, true)
			arayuz.bildir("Zafer! +%d altın%s" % [brut - bakim, ek])
		ses.cal("altin")
	elif sonuc == "kacis":
		_savas_korsan.bekleme = 30.0
		var uzak: Vector2 = (gemi.position - _savas_korsan.p).normalized()
		if uzak == Vector2.ZERO:
			uzak = Vector2.RIGHT
		gemi.position += uzak * 220.0
		gemi.govde = maxf(5.0, gemi.govde - 5.0)
		arayuz.bildir("Kaçtın! " + str(_savas_korsan.ad) + " geride kaldı")
	else:
		_savas_korsan.bekleme = 30.0
		gemi.govde = maxf(5.0, gemi.govde - 15.0)
		if sim_k:
			sim.oyuncuyu_yendi(_savas_korsan)
		kac(_savas_korsan)
		arayuz.bildir("Yenildin! Gövde -15, tayfa geri çekildi")
	if not olen.is_empty():
		arayuz.bildir("Kaybedilen: " + ", ".join(olen))
	kayit_yaz()


## G13: limanda AI korsan kaptanıyla düello sonucu — gemi batmaz; kazanan kesesinden pay ve ün alır.
func _kara_duello_bitti(sonuc: String, rapor: Dictionary) -> void:
	var k := _savas_korsan
	k.erase("_kara_duello")
	kaptan().can = maxf(float(kaptan().can), float(kaptan().can_max) * 0.6)
	if sonuc == "zafer":
		var pay := int(rapor.get("ganimet", 0)) / 2 + mini(int(float(k.altin) * 0.15), 120)
		k.altin = maxi(0, int(k.altin) - mini(int(float(k.altin) * 0.15), 120))
		k.un = maxf(0.0, float(k.get("un", 0)) - 5.0)
		k.kaptan.can = maxf(float(k.kaptan.can_max) * 0.5, float(k.kaptan.get("can", 0)))
		altin += pay
		if sim.demirde(k):
			k.demir.gecen = maxf(float(k.demir.gecen), float(k.demir.sure) * 0.86)   # yenik kaptan gemisine döner
		sim._haber("Kaptan, %s düelloda yendi!" % LimanBetik.ek_i(str(k.ad)), false)
		arayuz.bildir("Düello kazanıldı! +%d altın, ün +%d" % [pay, 10 + 5 * int(k.get("seviye", 1))])
		ses.cal("altin")
	else:
		var kayip := mini(int(altin * 0.1), 60)
		altin -= kayip
		k.altin = int(k.altin) + kayip
		k.un = float(k.get("un", 0)) + 4.0
		arayuz.bildir("Düelloyu kaybettin! -%d altın" % kayip)
	kayit_yaz()


func _hasar_aldi(m: float) -> void:
	if m >= 5.0:
		ses.cal("carpma", -4.0)
		arayuz.bildir("Kayalığa çarptın! Gövde -" + str(int(m)))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and not savasta and not karada and not diyalog.acik and baskin == null and not ekran_acik():
		var p: Vector2 = event.position
		var ekran := get_viewport().get_visible_rect().size
		if acik_istasyon != "" and p.x > ekran.x - panel_genisligi():
			return
		if arayuz.ekran_dolu(p):
			return
		gemi.hedef_ver(get_canvas_transform().affine_inverse() * p)
		ses.cal("tik", -12.0)


func kamera_noktasi() -> Vector2:
	return korsan_kara.p if karada else gemi.position


## G22: opak tam ekran (savaş, gemi içi, liman, dükkân, korsan tablosu) açıkken arkadaki dünya düğümleri gizlenir:
## ekranda hiçbir şey değişmez (tamamen örtülüdür) ama telefonda boşa giden ~600 çizim çağrısı kalkar. Oyun mantığı
## (_process) aynen sürer; kapanınca yalnız bizim gizlediklerimiz geri açılır.
var _ortulu := false
var _gizlenen: Array = []


func _ortu_guncelle() -> void:
	var ortu := false
	for c in arayuz.get_children():
		if c is Control and c.visible and c.get("tam_ekran_opak") == true:
			ortu = true
			break
	if ortu == _ortulu:
		return
	_ortulu = ortu
	if ortu:
		_gizlenen.clear()
		for c in get_children():
			if c is CanvasItem and c.visible and not c is Isitici:
				c.visible = false
				_gizlenen.append(c)
	else:
		for c in _gizlenen:
			if is_instance_valid(c):
				c.visible = true
		_gizlenen.clear()


func _process(delta: float) -> void:
	_ortu_guncelle()
	# Panel açıkken gemi, görünen sol alanın ortasında kalsın
	kamera.offset.x = lerpf(kamera.offset.x, panel_genisligi() / 2.0, minf(1.0, delta * 6.0))
	kamera.position = kamera_noktasi()
	# G15: dünya parçaları (görüş + 1 parça + gidiş yönü) ve tembel kasabalar
	deniz.parca_guncelle(kamera.position, get_viewport_rect().size / kamera.zoom, delta)
	Karakter.sayfa_yuklemelerini_topla()
	_tembel_sayac -= delta
	if _tembel_sayac <= 0.0:
		_tembel_sayac = 1.0
		tembel_kasabalar_guncelle()
		_bolge_bildir()
	_kayit_sayac += delta
	if _kayit_sayac > 20.0:
		_kayit_sayac = 0.0
		kayit_yaz()
	if savasta:
		return
	# Joystick: konuşma ya da puzzle paneli açıkken devre dışı
	var serbest: bool = not diyalog.acik and baskin == null and acik_istasyon == "" and not ekran_acik()
	arayuz.joystick.etkin = serbest or (acik_istasyon != "" and not karada)
	var joy: Vector2 = arayuz.joystick.yon if arayuz.joystick.etkin else Vector2.ZERO
	if karada:
		gemi.joy = Vector2.ZERO
		_kara_isle(delta, joy if serbest else Vector2.ZERO)
		return
	gemi.joy = joy
	_eylem_guncelle()
	# G1: sis gemi varmadan önden açılır — ekranı kaplayan yarıçap + gemi yönünde ileri bakış
	var acildi: bool = deniz.kesfet(gemi.position)
	if deniz.kesfet(gemi.position + Vector2.RIGHT.rotated(gemi.rotation) * deniz.ILERI_BAKIS):
		acildi = true
	if acildi:
		sis.yenile()
	var c: Dictionary = deniz.carpisma(gemi.position)
	if c.itme != Vector2.ZERO:
		gemi.position += c.itme
		if c.hasar > 0.0 and _carpisma_bekleme <= 0.0:
			gemi.hasar_ver(c.hasar)
			_carpisma_bekleme = 1.2
			gemi.hareketli = false
	_carpisma_bekleme -= delta
	gemi.position = gemi.position.clamp(Vector2(40, 40), DUNYA - Vector2(40, 40))
	var kazanc: int = deniz.hazine_topla(gemi.position)
	if kazanc > 0:
		altin += kazanc
		ses.cal("altin")
		arayuz.bildir("Hazine! +" + str(kazanc) + " altın")
	var limanda: bool = deniz.limanda_mi(gemi.position)
	_liman_kontrol -= delta
	if _liman_kontrol <= 0.0:
		_liman_kontrol = 0.25
		_yakin_liman = limanlar.yakin_liman(gemi.position)
		arayuz.liman_tusu(not _yakin_liman.is_empty())
	if limanda:
		# Aşama C: kendi limanında hızlı ve bedava, başka limanda yavaş kendiliğinden onarım (hemen onarım liman ekranında, ücretli)
		var hiz := 6.0 if str(_yakin_liman.get("sahip", "")) == "oyuncu" else 2.0
		gemi.govde = minf(100.0, gemi.govde + hiz * delta)
		gemi.su = maxf(0.0, gemi.su - 4.0 * delta)
	_murettebat_dinlen(delta, limanda)
	if limanda and not _limanda:
		var lm := _yakin_liman
		if lm.is_empty():
			arayuz.bildir("Limandasın: gemi onarılıyor")
		elif str(lm.sahip) == "oyuncu":
			arayuz.bildir("%s (senin) · kasada %d altın vergi" % [str(lm.ad), int(lm.kasa)])
		else:
			arayuz.bildir("%s · sahibi: %s" % [str(lm.ad), limanlar.sahip_adi(lm)])
	_limanda = limanda
	if gemi.govde <= 0.0:
		gemi.position = deniz.baslangic_noktasi()
		gemi.hareketli = false
		gemi.govde = 60.0
		gemi.su = 0.0
		arayuz.bildir("Gemi ağır hasar aldı, limana çekildi")


## Savaş dışında kaptan yavaşça, yaralı mürettebat limanda hızlı iyileşir.
func _murettebat_dinlen(delta: float, limanda: bool) -> void:
	if not durum.murettebat.has("kaptan"):
		return
	var kp: Dictionary = kaptan()
	kp.can = minf(float(kp.can_max), float(kp.can) + 1.5 * delta)
	if limanda:
		for u in kadro():
			if Rpg.ayakta(u):
				Rpg.tedavi(u, 4.0 * delta)


# --- Kara: kasabaya çıkma, yürüme, konuşma -----------------------------------

## Kasabanın iskele ucundaki yanaşma noktası.
func yanasma_noktasi(k: Node2D) -> Vector2:
	return (k.ada.iskele as Vector2) + Vector2(3.0 * 64.0 + 60.0, 32.0)


func _eylem_guncelle() -> void:
	var metin := ""
	if not diyalog.acik and baskin == null:
		for k in kasabalar:
			if gemi.position.distance_to(yanasma_noktasi(k)) < 260.0:
				metin = "Karaya Çık"
				aktif_kasaba = k
				break
	_eylem = metin
	arayuz.eylem_ayarla(metin)


func eylem_bas() -> void:
	ses.cal("tik", -6.0)
	if _eylem == "Karaya Çık" and aktif_kasaba != null:
		karaya_cik(aktif_kasaba)
	elif _eylem == "Gemiye Bin":
		gemiye_bin()
	elif _eylem.begins_with("Konuş") and _yakin_npc != "":
		konus(_yakin_npc)
	elif _eylem.begins_with("Konuş") and not _yakin_ziyaretci.is_empty():
		ziyaretci_konus(_yakin_ziyaretci)


func karaya_cik(k: Node2D) -> void:
	istasyon_kapat()
	aktif_kasaba = k
	karada = true
	gemi.hareketli = false
	gemi.joy = Vector2.ZERO
	gemi.position = yanasma_noktasi(k)
	gemi.rotation = PI
	deniz.alan_ac((k.ada.rect as Rect2).grow(260.0))
	sis.yenile()
	korsan_kara.p = k.cikis_noktasi
	korsan_kara.yon = Vector2.LEFT
	k.oyuncu = korsan_kara
	k.kaptan_veri = kaptan()   # G12: karada da aynı görünüm kaynağı
	arayuz.kara_modu(true)
	_liman_tusu_kara()
	arayuz.bildir(str(k.veri.ad) + ": hoş geldin kaptan!")
	ses.cal("ac", -4.0)


func _liman_tusu_kara() -> void:
	arayuz.liman_tusu(not bulunulan_liman().is_empty())


func gemiye_bin() -> void:
	if aktif_kasaba != null:
		aktif_kasaba.oyuncu = null
	karada = false
	arayuz.kara_modu(false)
	arayuz.bildir("Yelkenler fora!")
	ses.cal("yelken", -4.0)
	kayit_yaz()


func _kara_isle(delta: float, joy: Vector2) -> void:
	var o := korsan_kara
	if deniz.kesfet(o.p):
		sis.yenile()
	if joy != Vector2.ZERO:
		aktif_kasaba.hareket_et(o, joy * KORSAN_HIZ * delta)
		o.yon = joy.normalized()
		o.adim += delta * 11.0 * clampf(joy.length(), 0.5, 1.0)
		o.yuruyor = true
	else:
		o.yuruyor = false
	var metin := ""
	_yakin_npc = ""
	if not diyalog.acik and baskin == null and acik_istasyon == "":
		var n: Dictionary = aktif_kasaba.en_yakin_npc(o.p)
		var zk: Dictionary = aktif_kasaba.en_yakin_ziyaretci(o.p)
		_yakin_ziyaretci = zk
		if not n.is_empty():
			_yakin_npc = n.id
			metin = "Konuş: " + str(diyalog.veri.get(n.id, {}).get("kisa", npc_adi(n.id)))
		elif not zk.is_empty():
			metin = "Konuş: %s (korsan)" % str(zk.ad)   # G13
		elif o.p.distance_to(aktif_kasaba.cikis_noktasi) < 70.0:
			metin = "Gemiye Bin"
	_eylem = metin
	arayuz.eylem_ayarla(metin)


## G13: limanda karaya inmiş AI korsan kaptanıyla konuşma (kısa replikler, düello daveti / meydan okuma).
var _yakin_ziyaretci := {}
var _ziyaret_korsan := {}


func ziyaretci_konus(k: Dictionary) -> void:
	korsan_kara.yuruyor = false
	_ziyaret_korsan = k
	var d := npc_degiskenleri()
	d.merge({"korsan": str(k.ad), "korsan_seviye": str(int(k.get("seviye", 1))), "korsan_gemi": str(Dukkan.sinif(str(k.gemi.sinif)).get("ad", "gemi")),
		"korsan_altin": str(int(k.altin))}, true)
	diyalog.ac("ziyaretci", "", d)


## G13: karada AI korsanla teke tek düello (G4: karada mürettebat yok).
func ziyaretci_duello(k: Dictionary) -> void:
	if k.is_empty():
		return
	k["_kara_duello"] = true
	savas_baslat(k, -1, "duello")


func konus(id: String) -> void:
	korsan_kara.yuruyor = false
	diyalog.ac(id, "", _npc_degisken(id))


## Söylentici için dünya simülasyonundan son haber ve en ünlü korsan.
func _npc_degisken(id: String) -> Dictionary:
	if id == "sevda" and limanlar != null:
		var l := bulunulan_liman()
		var oy: Array = limanlar.oyuncu_limanlari()
		var d := npc_degiskenleri()
		d.merge({"liman_sahibi": limanlar.sahip_adi(l) if not l.is_empty() else "belirsiz", "liman_vergi": str(int(l.get("vergi", 0))),
			"liman_say": str(oy.size())}, true)
		return d
	return npc_degiskenleri()


## G14: tüm NPC'lerin konuşmasında kullanılabilen güncel dünya bilgileri (dunya_sim haberleri, limandaki AI korsan).
func npc_degiskenleri() -> Dictionary:
	var d := {"haber": "denizler bugünlerde sakin.", "haber2": "başka bir şey duymadım.", "en_guclu": "kimse",
		"limandaki_korsan": "kimse", "oyuncu_un": str(int(durum.get("un", 0))), "liman_sahibi": "belirsiz"}
	if sim != null:
		if sim.haberler.size() > 0:
			d.haber = str(sim.haberler[0].metin)
		if sim.haberler.size() > 1:
			d.haber2 = str(sim.haberler[1].metin)
		var en: Array = sim.siralama()
		if not en.is_empty():
			d.en_guclu = str(en[0].ad)
		if aktif_kasaba != null and not aktif_kasaba.ziyaretciler.is_empty():
			d.limandaki_korsan = str(aktif_kasaba.ziyaretciler[0].k.ad)
	if limanlar != null:
		var l := bulunulan_liman()
		if not l.is_empty():
			d.liman_sahibi = limanlar.sahip_adi(l)
	return d


## Konuşma koşulları için oyun değerleri (diyalog.gd): rehin, kaptan_rehin.
func kosul_degeri(ad: String) -> float:
	match ad:
		"un":
			return float(durum.get("un", 0))
		"korsan_saldirgan":
			return 1.0 if str(_ziyaret_korsan.get("kisilik", "")) == "saldirgan" else 0.0
		"seviye":
			return float(1 + int(float(durum.get("un", 0)) / 60.0))
		"zafer":
			return float(durum.get("zafer", 0))
		"liman_say":
			return float(limanlar.oyuncu_limanlari().size()) if limanlar != null else 0.0
		"gun":
			return float(sim.gun) if sim != null else 0.0
		"rehin":
			return float((durum.rehineler as Array).size())
		"kaptan_rehin":
			return float((durum.rehineler as Array).filter(func(r): return r.get("kaptan_mi", false)).size())
	return 0.0


func npc_adi(id: String) -> String:
	return diyalog.npc_adi(id)


func npc_ortam_sozu(id: String) -> String:
	if dostluk(id) < 15.0:
		return "Hıh. Yine mi sen?"
	return diyalog.ortam_sozu(id)


## Başı üstünde "!" olan NPC: yeni ya da biten görev, ya da hasarlı gemi için usta.
func npc_isaretli(id: String) -> bool:
	match id:
		"kaptan":
			return gorev_durumu("kara_marti") in ["yok", "batti"]
		"riza":
			return gemi.govde < 70.0
		"kemal":
			return gorev_durumu("canavar_av") in ["yok", "avlandi"]
		"sevda":
			return gorev_durumu("rehin_kaptan") == "yok" or (gorev_durumu("rehin_kaptan") == "aktif" and kosul_degeri("kaptan_rehin") >= 1.0)
	return false


func npc_duygu(id: String, d: String) -> void:
	if aktif_kasaba != null:
		aktif_kasaba.duygu_goster(id, d)


func dostluk(id: String) -> float:
	return float(durum.dostluk.get(id, VARSAYILAN_DOSTLUK.get(id, 40.0)))


func gorev_durumu(ad: String) -> String:
	return str(durum.gorev.get(ad, "yok"))


## Konuşma etkileri: altin±N, dostluk±N, gorev:ad=durum, jeton:tur+N, onarim, savas:baskin|tahta|kac
func _etki(e: String, npc: String) -> void:
	if e.begins_with("altin"):
		var n := int(e.substr(5))
		altin = maxi(0, altin + n)
		arayuz.bildir(("+" if n > 0 else "") + str(n) + " altın")
		ses.cal("altin", -4.0)
	elif e.begins_with("dostluk"):
		var n := float(e.substr(7))
		durum.dostluk[npc] = clampf(dostluk(npc) + n, 0.0, 100.0)
		npc_duygu(npc, "heart" if n > 0 else "anger")
	elif e.begins_with("gorev:"):
		var p := e.substr(6).split("=")
		durum.gorev[p[0]] = p[1]
		if p[1] == "aktif":
			arayuz.bildir("Yeni görev: " + p[0].replace("_", " ").capitalize())
	elif e.begins_with("jeton:"):
		var p := e.substr(6)
		var i := p.find("+")
		gemi.jeton_ekle(p.substr(0, i), int(p.substr(i + 1)))
	elif e == "onarim":
		gemi.govde = 100.0
		gemi.su = 0.0
		ses.cal("cekic", -4.0)
	elif e == "satici" or (e.begins_with("dukkan:") and satici_turu(npc) != ""):
		# G18: satıcı NPC yalnız KENDİ stoğunu açar (eski "dukkan:<sekme>" bağlantıları da buraya yönlenir)
		diyalog.kapat()
		satici_ac(npc)
	elif e.begins_with("dukkan:"):
		var p := e.substr(7).split(":")
		diyalog.kapat()
		dukkan_npc = npc
		dukkan_ac(p[0], p[1] if p.size() > 1 else "Dükkân")
	elif e == "can_iksiri":
		kaptan().can = float(kaptan().can_max)
		arayuz.bildir("Kaptanın canı doldu!")
		ses.cal("iksir", -4.0)
	elif e == "soylenti":
		var dg := npc_degiskenleri()
		if _rng.randf() < 0.35 and not deniz.hazineler.is_empty():
			_etki("harita_ipucu", npc)
		else:
			arayuz.bildir("Söylenti: " + str(dg.haber))
	elif e == "rehin_al":
		var rh := Rpg.rehin_kaydi({"ad": "Esir %s" % ["Kemal", "Rüstem", "Cevat", "Nuh", "Saim", "Hilmi"][_rng.randi() % 6], "sinif": "tayfa", "can_max": 40,
			"palet": "dusman_tayfa", "ton": _rng.randf()}, "Rehin Pazarı", 1)
		rh.deger = int(round(float(rh.deger) * 1.1))
		durum.rehineler.append(rh)
		arayuz.bildir("Ambara bir esir alındı (%s)" % str(rh.ad))
	elif e == "harita_ipucu":
		# Rastgele bir hazinenin çevresi haritada açılır (Piri Dede)
		if not deniz.hazineler.is_empty():
			var h: Vector2 = deniz.hazineler[_rng.randi() % deniz.hazineler.size()]
			deniz.alan_ac(Rect2(h - Vector2(300, 300), Vector2(600, 600)))
			sis.yenile()
			son_ipucu = h
			arayuz.bildir("Hazine işaretlendi: %s yönünde" % _yon_adi(h - gemi.position))
	elif e == "sifa":
		kaptan().can = float(kaptan().can_max)
		for u in kadro():
			if str(u.durum) in ["yarali", "baygin", "saglam"]:
				u.durum = "saglam"
				u.can = float(u.can_max)
		durum.moral = minf(100.0, float(durum.moral) + 5.0)
		arayuz.bildir("Tayfa iyileşti!")
		ses.cal("iksir", -4.0)
	elif e == "ziyaretci:duello":
		var zk := _ziyaret_korsan
		diyalog.kapat()
		ziyaretci_duello(zk)
	elif e.begins_with("moral"):
		durum.moral = clampf(float(durum.moral) + float(e.substr(5)), 0.0, 100.0)
		arayuz.bildir("Moral %d" % int(durum.moral))
	elif e == "ziyafet":
		durum.moral = minf(100.0, float(durum.moral) + 15.0)
		arayuz.bildir("Ziyafet! Moral %d" % int(durum.moral))
	elif e == "korsanlar":
		diyalog.kapat()
		korsanlar_ac()
	elif e == "liman":
		diyalog.kapat()
		liman_ac()
	elif e == "fidye":
		var top := 0
		var carpan := liman_fidye_carpani()
		for r in durum.rehineler:
			top += int(round(float(r.get("deger", 40)) * carpan))
		durum.rehineler.clear()
		altin += top
		arayuz.bildir("Fidye: +%d altın" % top)
		ses.cal("altin", -2.0)
	elif e == "rehin_kaptan_teslim":
		for r in durum.rehineler:
			if r.get("kaptan_mi", false):
				durum.rehineler.erase(r)
				break
	elif e == "savas:talim":
		# G4: karada savaş TEKE TEK (kaptan düellosu); NPC ustayla talim
		var rakip := {"ad": npc_adi(npc), "guc": 1, "talim": true, "palet": npc}
		_savas_npc = npc
		diyalog.kapat()
		savas_baslat(rakip, -1, "duello")
	elif e.begins_with("savas:"):
		var k := _karsilasma
		_karsilasma = {}
		diyalog.kapat()
		if k.is_empty():
			return
		match e.substr(6):
			"bordalama", "baskin":
				savas_baslat(k, -1, "bordalama")
			"duello", "tahta":
				savas_baslat(k, -1, "duello")
			"kac":
				kac_dene(k)


func _diyalog_kapandi(_npc: String) -> void:
	if not _karsilasma.is_empty():
		_karsilasma.bekleme = 20.0
		_karsilasma = {}
	if not savasta and baskin == null:
		korsanlar.etkin = true
		canavarlar.etkin = true
	kayit_yaz()


# --- Karşılaşma ve mini oyunlar -------------------------------------------------

## Korsan ya da canavar saldırdı: önce konuşma penceresi, dövüş türü oradan seçilir.
func karsilasma(k: Dictionary) -> void:
	if savasta or baskin != null or diyalog.acik or karada or dukkan_ekrani != null or korsan_tablosu != null:
		return
	if gemi_ici != null:
		if not test_modu and not gemi_ici.alarm_acik:
			gemi_ici.alarm()   # G19: savaş alarmı — tayfa görev yerlerine koşar, sonra karşılaşma
			get_tree().create_timer(1.6).timeout.connect(karsilasma.bind(k))
			return
		ekranlari_kapat()
	if test_modu and not k.get("_zorla", false):
		savas_baslat(k)
		return
	_karsilasma = k
	korsanlar.etkin = false
	canavarlar.etkin = false
	gemi.hareketli = false
	istasyon_kapat()
	ses.cal("carpma", -4.0)
	var dy: String = "canavar" if k.get("canavar", false) else (sim.diyalog_id(k) if k.has("tur") else "korsan")   # G17: tüccar/donanma/balıkçı/kaçakçı
	diyalog.ac(dy, "", {"korsan": str(k.ad), "kac_sans": "%%%d" % int(round(kacis_sansi(k) * 100.0))})


## G9: kaçış şansı oyuncu ile rakibin harita hızı farkından: eşit hızda %50, 1,5 kat hızlıysan ~%90, yavaşsan %15'e kadar düşer.
func kacis_sansi(k: Dictionary) -> float:
	var vo: float = gemi.HIZ_TABAN * gemi.hiz_carpani()
	var vk := 95.0
	if k.has("gemi") and not k.get("canavar", false):
		vk = korsanlar.kovalama_hizi(k)
	elif k.get("canavar", false):
		vk = 85.0 * (1.0 + 0.1 * float(k.get("guc", 1)))
	return clampf(0.5 + 1.2 * (vo - vk) / maxf(vo, vk), 0.15, 0.9)


## G9: korsan takibi bıraktı — kısa "Kaçtın!" bildirimi.
func _takipten_kacildi(k: Dictionary, neden: String) -> void:
	if savasta or karada:
		return
	var yazi: String = {"uzak": "Kaçtın! %s izini kaybetti", "sure": "Kaçtın! %s kovalamaktan yoruldu", "guvenli": "Güvendesin! %s liman sularına giremedi"}.get(neden, "Kaçtın! %s geride kaldı") % str(k.ad)
	arayuz.bildir(yazi)
	ses.cal("yelken")


## Konuşmadaki "Kaç!" seçeneği (G9): hız farkına göre zar atılır; tutmazsa bordalama başlar.
func kac_dene(k: Dictionary) -> bool:
	var sans := kacis_sansi(k)
	if test_modu and not k.get("_kac_zar", false):
		sans = 1.0
	if _rng.randf() < sans:
		kac(k)
		return true
	arayuz.bildir("Kaçamadın! (şans %%%d) %s yolunu kesti — bordalama!" % [int(round(sans * 100.0)), str(k.ad)])
	savas_baslat(k, -1, savas_modu_yer())
	return false


func kac(k: Dictionary) -> void:
	k.bekleme = 25.0
	k.takipte = false
	k.takip_ara = 30.0
	var uzak: Vector2 = (gemi.position - k.p).normalized()
	if uzak == Vector2.ZERO:
		uzak = Vector2.RIGHT
	gemi.hedef_ver(gemi.position + uzak * 500.0)
	gemi.position += uzak * 120.0
	arayuz.bildir("Kaçtın! Rüzgar seninle")
	ses.cal("yelken")


## G10: meyhane şans oyunu (Gemi, Kaptan, Tayfa zarı). Bahis masada; kalkınca NPC'nin kazan/kaybet düğümüne dönülür.
var sans_ekrani: Control = null


func sans_oyunu_ac(npc: String, o: Dictionary) -> void:
	if sans_ekrani != null:
		return
	sans_ekrani = SansOyunu.new()
	arayuz.add_child(sans_ekrani)
	sans_ekrani.ac(self, str(diyalog.veri.get(npc, {}).get("kisa", npc_adi(npc))), str(o.get("seviye", "orta")))
	arayuz.savas_modu(true)
	sans_ekrani.bitti.connect(func(net: int, eller: int):
		sans_ekrani = null
		arayuz.savas_modu(false)
		kayit_yaz()
		if eller <= 0:
			diyalog.ac(npc, "", _npc_degisken(npc))
		else:
			diyalog.ac(npc, str(o.kazan) if net > 0 else str(o.kaybet), _npc_degisken(npc)))


## Meyhanedeki dostane taş oyunu (Bordalama Baskını tahtası). Savaş DEĞİLDİR: korsanla
## karşılaşmalar eş zamanlı Match-3 savaşına gider (savas_baslat).
func hizli_baskin(k: Dictionary, dostane := false, rakip_ad := "") -> void:
	if not dostane:
		savas_baslat(k, -1, "bordalama")
		return
	istasyon_kapat()
	if baskin != null:
		return
	baskin = BaskinBetik.new()
	baskin.gemi = gemi
	var ad: String = rakip_ad if rakip_ad != "" else str(k.get("ad", "Korsan"))
	baskin.kur(ad, 1 if dostane else int(k.get("guc", 1)), -1, dostane)
	baskin.katki.connect(_katki)
	baskin.kapat_istendi.connect(func(): baskin.teslim())
	arayuz.add_child(baskin)
	korsanlar.etkin = false
	canavarlar.etkin = false
	gemi.hareketli = false
	if not dostane:
		_mini_oyun = {"tur": "korsan", "rakip": k}


func _mini_oyun_ac(npc: String, o: Dictionary) -> void:
	match str(o.get("tur", "")):
		"candy":
			_mini_oyun = {"tur": "dostane", "npc": npc, "kazan": o.kazan, "kaybet": o.kaybet}
			hizli_baskin({}, true, str(o.get("rakip", npc_adi(npc))))
		"zar":
			sans_oyunu_ac(npc, o)
		"tetris":
			_mini_oyun = {}
			istasyon_ac("yelken")
			_paneller["yelken"].gorev_baslat(int(o.get("hedef", 4)))
			_mini_oyun = {"tur": "tetris", "npc": npc, "kazan": o.kazan, "kaybet": o.kaybet}


func _baskin_bitti(kazandi: bool) -> void:
	son_mini_sonuc = "zafer" if kazandi else "yenilgi"
	if baskin != null:
		baskin.queue_free()
		baskin = null
	var m := _mini_oyun
	_mini_oyun = {}
	korsanlar.etkin = true
	canavarlar.etkin = true
	if m.get("tur", "") == "dostane":
		diyalog.ac(m.npc, m.kazan if kazandi else m.kaybet, _npc_degisken(m.npc))
		return
	var k: Dictionary = m.get("rakip", {})
	if k.is_empty():
		return
	var canavar_mi: bool = k.get("canavar", false)
	if kazandi:
		var guc := int(k.get("guc", 1))
		var brut := (120 + 50 * guc) if canavar_mi else (80 + 40 * guc)
		var bakim := int(round(brut * 0.25))
		altin += brut - bakim
		gemi.govde = minf(100.0, gemi.govde + bakim * 0.2)
		if canavar_mi:
			canavarlar.avla(k)
		else:
			korsanlar.batir(k)
			_kara_marti_kontrol(k, true)
		arayuz.bildir("Zafer! +%d altın (bakım payı %d onarıma)" % [brut - bakim, bakim])
		ses.cal("altin")
	else:
		gemi.govde = maxf(5.0, gemi.govde - 15.0)
		k.bekleme = 30.0
		kac(k)
		arayuz.bildir("Baskın püskürtüldü! Gövde -15")
	kayit_yaz()


func _mini_oyun_bitti(kazandi: bool) -> void:
	var m := _mini_oyun
	_mini_oyun = {}
	son_mini_sonuc = "zafer" if kazandi else "yenilgi"
	if acik_istasyon == "yelken":
		_paneller["yelken"].gorev_baslat(0)
		istasyon_kapat()
	if m.has("npc"):
		diyalog.ac(m.npc, m.kazan if kazandi else m.kaybet, _npc_degisken(m.npc))


func _kara_marti_kontrol(k: Dictionary, batti := false) -> void:
	if batti and str(k.get("ad", "")) == "Kara Martı" and gorev_durumu("kara_marti") == "aktif":
		durum.gorev["kara_marti"] = "batti"
		arayuz.bildir("Kara Martı battı! Kaptan Tuzsakal'a dön.")


# --- G3/G6/G7: dükkân, gemi içi, korsanlar tablosu ----------------------------------------

## Harita dokularını arka planda önden yükle (G1): karo, gemi ve kasaba görselleri ilk görüldükleri karede hazır.
func _dokulari_on_yukle() -> void:
	var yollar: Array = []
	for klasor in ["karo", "gemiler", "kasaba", "duygu"]:
		var d := DirAccess.open("res://varliklar/" + klasor)
		if d == null:
			continue
		for f in d.get_files():
			var ad := f.trim_suffix(".import").trim_suffix(".remap")
			if ad.ends_with(".png") and not yollar.has(klasor + "/" + ad):
				yollar.append(klasor + "/" + ad)
	V.on_yukle(yollar)


## G11 + G21(b): tayfa gideri — her oyun günü kişi başı maaş (ekonomi.maas.kisi_basina_gun) + yiyecek (yiyecek_kisi_gun).
## Küsuratlı olduğu için birikir, tam altın kısmı ödenir (AI korsanlarla aynı tablo). 1 gün = 30 sn.
var _maas_birikim := 0.0


static func kisi_gideri() -> float:
	var m: Dictionary = Rpg.veri("ekonomi").get("maas", {})
	return float(m.get("kisi_basina_gun", 1.0)) + float(m.get("yiyecek_kisi_gun", 0.0))


func gunluk_maas() -> float:
	var n: int = kadro().filter(func(u): return str(u.durum) != "olu").size()
	return n * kisi_gideri()


func _gun_bitti_maas() -> void:
	if test_modu:
		return
	_maas_birikim += gunluk_maas()
	var m := int(floor(_maas_birikim))
	_maas_birikim -= m
	if altin >= m:
		altin -= m
	else:
		altin = 0
		durum.moral = maxf(0.0, float(durum.moral) - 5.0)
		arayuz.bildir("Tayfa maaşını alamadı! Moral düşüyor")


func _haber(metin: String, onemli: bool) -> void:
	if onemli and not test_modu and not savasta:
		arayuz.bildir(metin)


## Bulunulan limanın fidye çarpanı (veri/limanlar.json; kasaba adıyla eşleşir). Fırtına Kalesi 1,4, Mercan 1,0, Başlangıç 0,8.
func liman_fidye_carpani() -> float:
	var ad := str(aktif_kasaba.veri.ad) if aktif_kasaba != null else ""
	for l in Rpg.veri("limanlar").get("limanlar", []):
		if str(l.ad) == ad:
			return float(l.get("fidye_carpani", 1.0))
	return 1.0


func _yon_adi(d: Vector2) -> String:
	var adlar := ["doğu", "güneydoğu", "güney", "güneybatı", "batı", "kuzeybatı", "kuzey", "kuzeydoğu"]
	return adlar[posmod(int(round(d.angle() / (TAU / 8.0))), 8)]


func ekran_acik() -> bool:
	return dukkan_ekrani != null or gemi_ici != null or korsan_tablosu != null or liman_ekrani != null


func ekranlari_kapat() -> void:
	for e in [dukkan_ekrani, gemi_ici, korsan_tablosu, liman_ekrani]:
		if e != null:
			e.queue_free()
	liman_ekrani = null
	dukkan_ekrani = null
	gemi_ici = null
	korsan_tablosu = null
	dukkan_npc = ""
	dukkan_satici = {}
	arayuz.savas_modu(false)
	kayit_yaz()


## HUD üst tuşları: "ic" (Gemi İçi), "korsanlar" (ün tablosu).
func menu_ac(ad: String) -> void:
	if savasta or baskin != null or diyalog.acik:
		return
	if ekran_acik():
		ekranlari_kapat()
		return
	ses.cal("ac", -8.0)
	match ad:
		"ic":
			gemi_ici_ac()
		"korsanlar":
			korsanlar_ac()
		"liman":
			liman_ac()
		"yetenek":
			yetenek_agaci_ac()


func dukkan_ac(sekme := "silah", baslik := "Dükkân", alim: Array = []) -> void:
	if ekran_acik():
		ekranlari_kapat()
	dukkan_alim = alim
	istasyon_kapat()
	murettebat_hazirla()
	dukkan_ekrani = DukkanEkrani.new()
	arayuz.add_child(dukkan_ekrani)
	dukkan_ekrani.ac(self, sekme, baslik)
	dukkan_ekrani.kapandi.connect(ekranlari_kapat)
	arayuz.savas_modu(true)


## G14: dükkânı açan NPC ile dostluk ≥ 60 → %10 indirim (sık konuşmanın karşılığı).
var dukkan_npc := ""


func dukkan_indirimi() -> float:
	return 0.9 if dukkan_npc != "" and dostluk(dukkan_npc) >= 60.0 else 1.0


## Satın al ya da sandıktan kuşan. tur: esya | yukseltme | gemi_esya | sinif | murettebat. Dönüş: ekrana yazılacak mesaj.
func dukkan_al(tur: String, id: String, uye: Dictionary = {}) -> String:
	var g: Dictionary = durum.gemi
	var sat_k := tur + ":" + id   # G18: satıcı stoğu anahtarı
	if not dukkan_satici.is_empty():
		if tur in ["hizmet", "mal", "mal_sat"]:
			return _satici_hizmet(tur, id)
		if not (tur == "esya" and (durum.sandik as Array).has(id)) and not Satici.var_mi(dukkan_satici, sat_k):
			ses.cal("hata", -8.0)
			if not (dukkan_satici.stok as Dictionary).has(sat_k):
				return "Olmaz: %s bunu satmıyor" % npc_adi(dukkan_npc)
			return "Tükendi — %s birkaç gün sonra yenisini getirir" % npc_adi(dukkan_npc)
	if tur == "esya" and (durum.sandik as Array).has(id) and not uye.is_empty():
		var eski0 := Dukkan.uygula("esya", id, g, uye)
		(durum.sandik as Array).erase(id)
		if eski0 != "":
			(durum.sandik as Array).append(eski0)
		ses.cal("ac", -6.0)
		kayit_yaz()
		return "%s kuşanıldı" % Dukkan.esya(id).get("ad", id)
	var dolu: int = kadro().filter(func(u): return str(u.durum) != "olu").size()
	var en := Dukkan.engel(tur, id, g, uye, dolu)
	if en != "":
		return "Olmaz: " + en
	var f := int(Dukkan.fiyat(tur, id, g) * dukkan_indirimi())   # G14: dost NPC'nin dükkânında %10 indirim
	if not dukkan_satici.is_empty():
		f = int(satici_fiyat(sat_k) * dukkan_indirimi())   # G18: satıcının ada/bölge fiyatı
	if altin < f:
		ses.cal("hata", -8.0)
		return "Yetersiz altın (%d gerekli)" % f
	altin -= f
	var ad := ""
	if tur == "murettebat":
		var u := Dukkan.yeni_uye(id, _rng, "", false)
		kadro().append(u)
		ad = "%s (%s)" % [u.ad, Rpg.sinif_adi(id)]
	else:
		var eski := Dukkan.uygula(tur, id, g, uye)
		if eski != "":
			(durum.sandik as Array).append(eski)
		match tur:
			"esya":
				ad = str(Dukkan.esya(id).get("ad", id))
			"gemi_esya":
				ad = str(Dukkan.gemi_esyasi(id).get("ad", id))
			"sinif":
				ad = "Yeni gemi: " + str(Dukkan.sinif(str(g.sinif)).ad)
				gemi.govde = 100.0
				gemi.su = 0.0
			_:
				ad = str(Dukkan.yukseltme(id).get("ad", id))
	if not dukkan_satici.is_empty():
		Satici.dus(dukkan_satici, sat_k)
	gemi.queue_redraw()
	ses.cal("altin", -4.0)
	kayit_yaz()
	return "%s alındı! (-%d altın)" % [ad, f]


# --- G18: satıcılar (her satıcı yalnız kendi malını satar) ------------------------------------
var dukkan_satici := {}   # açık dükkânın satıcı stok kaydı (boş = satıcısız tek sekmeli ekran, ör. liman tayfa salonu)


## G18 + G13: karaya inen AI korsan, o kasabanın satıcılarından (yalnız onların stoğundan) alışveriş yapar.
func ai_kasaba_alisverisi(k: Dictionary, ki: int, istekler: Array) -> Array:
	if ki < 0 or ki >= kasaba_adalari.size():
		return []
	var kv = kasaba_adalari[ki].get("kasaba")
	if not (kv is Dictionary):
		return []
	var tum: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = int(sim.gun) * 7919 + ki
	for n in kv.get("npcler", []):
		if tum.size() >= 2:
			break
		var id := str(n.get("id", ""))
		var tur := Satici.npc_turu(id, kv)
		if tur == "" or tur == "rehin_tuccari":
			continue
		var kay := Satici.kayit(durum.saticilar, id, tur, str(kv.get("tema", "balikci_koyu")), str(kv.get("bolge", "tropik")), int(sim.gun), int(kv.get("tohum", 1)))
		tum.append_array(Satici.ai_alisveris(k, kay, istekler, rng, sim.kolay, 50, 2 - tum.size()))
	return tum


func satici_turu(npc: String) -> String:
	return Satici.npc_turu(npc, aktif_kasaba.veri if aktif_kasaba != null else {})


## NPC'nin kendi dükkânını açar (yalnız onun stoğu, başlıkta onun adı). Satıcı değilse false.
func satici_ac(npc: String) -> bool:
	var tur := satici_turu(npc)
	if tur == "":
		return false
	var kv: Dictionary = aktif_kasaba.veri if aktif_kasaba != null else {}
	var tema: String = str(kv.get("tema", "balikci_koyu"))
	var bolge: String = str(kv.get("bolge", "tropik"))
	var gun: int = int(sim.gun) if sim != null else 0
	var k := Satici.kayit(durum.saticilar, npc, tur, tema, bolge, gun, int(kv.get("tohum", 1)))
	dukkan_npc = npc
	var sekme_esle := {"silahci": "silah", "zirhci": "silah", "terzi": "kiyafet", "kuyumcu": "kiyafet", "tersane": "gemi", "top_dokumcu": "gemi",
		"yelkenci": "gemi_esya", "meyhaneci": "tayfa"}
	dukkan_ac(str(sekme_esle.get(tur, "satici")), "%s — %s" % [npc_adi(npc), Satici.sekme_adi(tur)])
	dukkan_npc = npc
	dukkan_satici = k
	return true


func _satici_liman_no() -> int:
	var l := bulunulan_liman()
	return maxi(0, liman_no(l)) if not l.is_empty() else 0


func satici_fiyat(anah: String) -> int:
	if dukkan_satici.is_empty():
		return 0
	var p := Satici.ayir(anah)
	if p[0] == "hizmet" and p[1] == "fidye":
		var top := 0
		for r in durum.rehineler:
			top += int(round(float(r.get("deger", 40)) * liman_fidye_carpani()))
		return top
	if p[0] == "mal_sat":
		return Ticaret.satis(str(p[1]), _satici_liman_no(), int(sim.gun) if sim != null else 0)
	return Satici.fiyat(dukkan_satici, anah, durum.gemi, _satici_liman_no(), int(sim.gun) if sim != null else 0)


## Satıcı hizmeti (onarım, şifa, iksir, ziyafet, söylenti, fidye, esir) ya da tüccar malı alım/satımı.
func _satici_hizmet(tur: String, id: String) -> String:
	var anah := tur + ":" + id
	if tur == "mal_sat":
		var kg: Dictionary = durum.kargo
		if int(kg.get(id, 0)) <= 0:
			return "Ambarda yok"
		var fs := satici_fiyat(anah)
		kg[id] = int(kg[id]) - 1
		if int(kg[id]) <= 0:
			kg.erase(id)
		altin += fs
		ses.cal("altin", -4.0)
		kayit_yaz()
		return "1 %s satıldı (+%d altın)" % [str(Ticaret.mal(id).get("ad", id)), fs]
	if not Satici.var_mi(dukkan_satici, anah):
		ses.cal("hata", -8.0)
		return "Tükendi"
	if anah == "hizmet:fidye":
		if (durum.rehineler as Array).is_empty():
			return "Ambarda rehine yok"
		_etki("fidye", dukkan_npc)
		kayit_yaz()
		return "Rehineler satıldı"
	if anah == "hizmet:onarim" and gemi.govde >= 99.9 and gemi.su <= 0.1:
		return "Gemi zaten sağlam"
	if anah == "hizmet:rehin_al" and (durum.rehineler as Array).size() >= ambar_kapasitesi():
		return "Ambar dolu"
	if tur == "mal" and Ticaret.dolu(durum.kargo) >= Ticaret.kapasite(durum.gemi):
		return "Ambar dolu"
	var f := int(satici_fiyat(anah) * dukkan_indirimi())
	if altin < f:
		ses.cal("hata", -8.0)
		return "Yetersiz altın (%d gerekli)" % f
	altin -= f
	Satici.dus(dukkan_satici, anah)
	if tur == "mal":
		durum.kargo[id] = int(durum.kargo.get(id, 0)) + 1
		ses.cal("altin", -6.0)
		kayit_yaz()
		return "1 %s alındı (-%d altın)" % [str(Ticaret.mal(id).get("ad", id)), f]
	_etki(str(Satici.hizmet(id).get("etki", id)), dukkan_npc)
	kayit_yaz()
	return "%s (-%d altın)" % [str(Satici.hizmet(id).get("ad", id)), f]


# --- Limanlar (Aşama C) ----------------------------------------------------------------

## Bulunulan liman: karadaysan kasabanın limanı, denizdeysen yanaştığın liman.
func bulunulan_liman() -> Dictionary:
	if limanlar == null:
		return {}
	if karada and aktif_kasaba != null:
		return limanlar.ada_gore(str(aktif_kasaba.veri.ad))
	return limanlar.yakin_liman(gemi.position)


func liman_ac(l: Dictionary = {}) -> void:
	if l.is_empty():
		l = bulunulan_liman()
	if l.is_empty():
		arayuz.bildir("Yakında liman yok")
		return
	if ekran_acik():
		ekranlari_kapat()
	istasyon_kapat()
	liman_ekrani = LimanBetik.LimanEkrani.new()
	liman_ekrani.oyun = self
	liman_ekrani.liman = l
	arayuz.add_child(liman_ekrani)
	liman_ekrani.kapandi.connect(ekranlari_kapat)
	arayuz.savas_modu(true)


## Liman ekranı eylemleri: vergi | garnizon | tamir | tayfa | kusat. Dönüş: ekrana yazılacak mesaj.
## Aşama C — ticaret: limanda mal al/sat (betikler/ticaret.gd). n = 0 → hepsini sat / sığdığı kadar al.
func liman_no(l: Dictionary) -> int:
	return limanlar.liste.find(l)


func ticaret_yap(l: Dictionary, yon: String, mal_id: String, n: int) -> String:
	var no := liman_no(l)
	var gun: int = sim.gun
	var kg: Dictionary = durum.kargo
	var ad := str(Ticaret.mal(mal_id).get("ad", mal_id))
	if yon == "al":
		var f := Ticaret.alis(mal_id, no, gun)
		var bos: int = Ticaret.kapasite(durum.gemi) - Ticaret.dolu(kg)
		var adet: int = mini(bos, altin / maxi(1, f)) if n <= 0 else n
		if adet <= 0 or bos <= 0:
			return "Ambar dolu" if bos <= 0 else "Yetersiz altın"
		if adet > bos:
			return "Ambarda yer yok (%d boş)" % bos
		if altin < f * adet:
			ses.cal("hata", -8.0)
			return "Yetersiz altın (%d gerekli)" % (f * adet)
		altin -= f * adet
		kg[mal_id] = int(kg.get(mal_id, 0)) + adet
		ses.cal("altin", -6.0)
		kayit_yaz()
		return "%d %s alındı (-%d altın)" % [adet, ad, f * adet]
	var var_olan := int(kg.get(mal_id, 0))
	var adet2: int = var_olan if n <= 0 else mini(n, var_olan)
	if adet2 <= 0:
		return "Ambarda %s yok" % ad
	var fs := Ticaret.satis(mal_id, no, gun)
	altin += fs * adet2
	kg[mal_id] = var_olan - adet2
	if int(kg[mal_id]) <= 0:
		kg.erase(mal_id)
	ses.cal("altin", -4.0)
	kayit_yaz()
	return "%d %s satıldı (+%d altın)" % [adet2, ad, fs * adet2]


func liman_eylem(l: Dictionary, eylem: String) -> String:
	if eylem.begins_with("al:") or eylem.begins_with("sat:"):
		var p := eylem.split(":")
		return ticaret_yap(l, p[0], p[1], int(p[2]) if p.size() > 2 else 1)
	match eylem:
		"vergi":
			var k := int(l.kasa)
			if str(l.sahip) != "oyuncu" or k <= 0:
				return "Kasada vergi yok"
			altin += k
			l.kasa = 0
			ses.cal("altin", -2.0)
			kayit_yaz()
			return "Vergi toplandı: +%d altın" % k
		"garnizon":
			if str(l.sahip) != "oyuncu":
				return "Olmaz: liman senin değil"
			if int(l.garnizon_guc) >= limanlar.MAKS_GARNIZON:
				return "Garnizon zaten en güçlü"
			var f: int = limanlar.garnizon_fiyati(l)
			if altin < f:
				ses.cal("hata", -8.0)
				return "Yetersiz altın (%d gerekli)" % f
			altin -= f
			l.garnizon_guc = int(l.garnizon_guc) + 1
			limanlar.queue_redraw()
			ses.cal("cekic", -4.0)
			kayit_yaz()
			return "Garnizon güçlendi: %d (-%d altın)" % [int(l.garnizon_guc), f]
		"tamir":
			var f: int = limanlar.tamir_fiyati(l, gemi.govde)
			if altin < f:
				ses.cal("hata", -8.0)
				return "Yetersiz altın (%d gerekli)" % f
			altin -= f
			gemi.govde = 100.0
			gemi.su = 0.0
			ses.cal("cekic", -4.0)
			kayit_yaz()
			return "Gemi onarıldı" + (" (-%d altın)" % f if f > 0 else "")
		"tayfa":
			# Senin limanında her sınıf kiralanır; başka limanda yalnız limanın yetiştirdiği sınıflar (veri/limanlar.json "alim")
			dukkan_ac("tayfa", "%s — Tayfa" % str(l.ad), [] if str(l.sahip) == "oyuncu" else (l.alim as Array).duplicate())
			return ""
		"ticaret":
			return ""
		"kusat":
			if str(l.sahip) == "oyuncu":
				return "Bu liman zaten senin"
			ekranlari_kapat()
			if karada:
				gemiye_bin()   # G4: kuşatma gemiden yapılır → mürettebatlı bordalama
			savas_baslat(limanlar.kusatma_rakibi(l), -1, "bordalama")
			return ""
	return ""


func gemi_ici_ac() -> void:
	murettebat_hazirla()
	gemi_ici = GemiGorunum.GemiIc.new()
	arayuz.add_child(gemi_ici)
	gemi_ici.moral = float(durum.moral)   # G19: tayfanın replikleri morale göre
	gemi_ici.kur(durum.gemi, kaptan(), kadro(), durum.rehineler)
	gemi_ici.kapandi.connect(ekranlari_kapat)
	arayuz.savas_modu(true)


func oyuncu_ozet() -> Dictionary:
	return {"ad": "Kaptan (sen)", "liman_say": limanlar.oyuncu_limanlari().size() if limanlar != null else 0, "un": float(durum.un), "seviye": clampi(1 + int(float(durum.un) / 60.0), 1, 10), "gemi": durum.gemi,
		"kadro": kadro().filter(func(u): return str(u.durum) != "olu"), "altin": altin, "kazandi": int(durum.zafer), "kaybetti": int(durum.yenilgi), "yendikleri": []}


func korsanlar_ac() -> void:
	korsan_tablosu = DunyaSim.KorsanTablosu.new()
	korsan_tablosu.sim = sim
	korsan_tablosu.oyuncu_ozet = oyuncu_ozet()
	arayuz.add_child(korsan_tablosu)
	korsan_tablosu.kapandi.connect(ekranlari_kapat)
	arayuz.savas_modu(true)


# --- Kayıt (JSON) ----------------------------------------------------------------

func kayit_yaz() -> void:
	if test_modu:
		return
	var f := FileAccess.open(KAYIT, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(kayit_sozlugu()))


func kayit_sozlugu() -> Dictionary:
	return {
		"surum": 1, "altin": altin, "dostluk": durum.dostluk, "gorev": durum.gorev,
		"gemi": {"govde": gemi.govde, "su": gemi.su, "ruzgar": gemi.ruzgar, "hareket": gemi.hareket, "mermi": gemi.mermi,
			"konum": [gemi.position.x, gemi.position.y]},
		"murettebat": durum.murettebat, "rehineler": durum.rehineler, "moral": durum.moral,
		"gemi_veri": durum.gemi, "sandik": durum.sandik, "un": durum.un, "zafer": durum.zafer, "yenilgi": durum.yenilgi,
		"kargo": durum.kargo, "saticilar": durum.saticilar, "dunya": sim.kaydet(), "limanlar": limanlar.kaydet(), "harita": deniz.kaydet(),
	}


func kayit_yukle() -> void:
	if not FileAccess.file_exists(KAYIT):
		altin = int(Rpg.veri("ekonomi").get("baslangic_altin", 150))   # G11: yeni oyun başlangıç kesesi
		return
	kayit_uygula(JSON.parse_string(FileAccess.get_file_as_string(KAYIT)))


func kayit_uygula(d) -> void:
	if not d is Dictionary:
		return
	altin = int(d.get("altin", 0))
	durum.dostluk = d.get("dostluk", {})
	durum.gorev = d.get("gorev", {})
	var mr = d.get("murettebat", {})
	if mr is Dictionary and mr.has("kaptan") and mr.has("kadro"):
		durum.murettebat = mr
	durum.rehineler = d.get("rehineler", [])
	durum.moral = float(d.get("moral", 70.0))
	var gv = d.get("gemi_veri", {})
	if gv is Dictionary and gv.has("sinif"):
		durum.gemi = gv
	durum.sandik = d.get("sandik", [])
	var kg = d.get("kargo", {})
	durum.kargo = kg if kg is Dictionary else {}
	var sa = d.get("saticilar", {})
	durum.saticilar = sa if sa is Dictionary else {}   # G18: her satıcının kendi stoğu
	durum.un = float(d.get("un", 0.0))
	durum.zafer = int(d.get("zafer", 0))
	durum.yenilgi = int(d.get("yenilgi", 0))
	var dn = d.get("dunya", {})
	if dn is Dictionary:
		sim.yukle(dn)
	var lv = d.get("limanlar", {})
	if lv is Dictionary:
		limanlar.yukle(lv)
	var hv = d.get("harita", {})
	if hv is Dictionary and int(hv.get("tohum", -1)) == deniz.tohum and deniz.yukle(hv):
		sis.yeniden_kur()   # G15: keşfedilmiş deniz geri gelir
	murettebat_hazirla()
	var g: Dictionary = d.get("gemi", {})
	gemi.govde = float(g.get("govde", 100.0))
	gemi.su = float(g.get("su", 0.0))
	gemi.ruzgar = float(g.get("ruzgar", 55.0))
	gemi.hareket = int(g.get("hareket", 4))
	var m: Dictionary = g.get("mermi", {})
	for k in m:
		if gemi.mermi.has(k):
			gemi.mermi[k] = int(m[k])
	var konum: Array = g.get("konum", [])
	if konum.size() == 2:
		var p := Vector2(float(konum[0]), float(konum[1]))
		if deniz.carpisma(p).itme == Vector2.ZERO:
			gemi.position = p
			kamera.position = p
	deniz.kesfet(gemi.position)
	sis.yenile()


# --- Önizleme ve test -------------------------------------------------------

func _bekle(sn: float) -> void:
	await get_tree().create_timer(sn).timeout


func _goruntu(klasor: String, ad: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(klasor)
	img.save_png(klasor.path_join(ad + ".png"))
	print("ONIZLEME kaydedildi: ", ad)


func _onizleme(klasor: String) -> void:
	if not klasor.is_absolute_path():
		klasor = ProjectSettings.globalize_path("res://").path_join(klasor)
	gemi.hedef_ver(gemi.position + Vector2(-60, -420))
	await _bekle(2.5)
	await _goruntu(klasor, "1_deniz")
	istasyon_ac("yelken")
	for i in 7:
		_paneller["yelken"].bot_hamle()
		await _bekle(0.15)
	await _bekle(0.6)
	await _goruntu(klasor, "2_yelken")
	istasyon_ac("tamir")
	await _bekle(0.3)
	_paneller["tamir"].bot_hamle()
	await _bekle(0.12)
	await _goruntu(klasor, "3_tamir")
	gemi.su = 45.0
	istasyon_ac("pompa")
	await _bekle(0.3)
	_paneller["pompa"].bot_hamle()
	await _bekle(0.38)
	await _goruntu(klasor, "4_pompa")
	# 2. aşama: Top puzzle'ı, korsan, savaş tahtası
	gemi.su = 10.0
	istasyon_ac("top")
	await _bekle(0.3)
	_paneller["top"].bot_hamle()
	await _bekle(0.9)
	_paneller["top"].bot_hamle(false)
	await _bekle(0.1)
	await _goruntu(klasor, "5_top")
	_paneller["top"].doldur()
	istasyon_kapat()
	var k: Dictionary = korsanlar.liste[1]
	k.p = gemi.position + Vector2(330, -40)
	k.aci = PI
	k.bekleme = 0.0
	await _bekle(0.35)
	await _goruntu(klasor, "6_korsan")
	# Eş zamanlı Match-3 savaşı (bordalama): iki tahta, can/kalkan barları, mürettebat panelleri
	gemi.jeton_ekle("demir", 3)
	savas_baslat(k, 7, "bordalama")
	await _bekle(1.3)
	for i in 6:
		savas.bot_hamle()
		savas.dusman.ai_sayac = minf(savas.dusman.ai_sayac, 0.3)
		await _bekle(0.45)
	savas.oyuncu.kalkan = 22.0
	savas.dusman.kritik = 0.3
	savas.dusman.sabotaj = 2.0
	savas.bot_hamle()
	await _bekle(0.32)
	await _goruntu(klasor, "7_match3_savas")
	# Özel taşlar, kilitler, mürekkepli taşlar (G8: tahta kararmaz) ve baygın mürettebat
	while savas.oyuncu.asama != "bekle":
		await _bekle(0.05)
	savas.vitrin()
	savas.oyuncu.motor.murekkeple(4)
	savas.dusman.motor.murekkeple(3)
	savas.oyuncu.yavas = 2.0
	var hedef_u: Dictionary = savas.oyuncu.kadro[1]
	savas._uye_hasar(savas.oyuncu, hedef_u, 999.0, false)
	if not savas.dusman.kadro.is_empty():
		savas._uye_hasar(savas.dusman, savas.dusman.kadro[0], 999.0, false)
	savas.oyuncu.kritik = 0.45
	await _bekle(0.5)
	await _goruntu(klasor, "8_ozel_taslar")
	# Büyük kombo: patlama yazıları, yüzen sayılar
	savas._vur(savas.oyuncu, savas.dusman, 26.0, true, "")
	savas._patlama(savas._sol + Vector2(200, 220), "BUUM!", Color(1, 0.55, 0.2))
	savas._patlama(savas._sol + Vector2(120, 330), "BAM!", Color(1, 0.78, 0.2), 0.9)
	savas.takas_dene(savas.oyuncu, 4 * 8 + 4, 4 * 8 + 5)
	await _bekle(0.22)
	await _goruntu(klasor, "9_kombo")
	# Zafer ve rehin: düşman kaptanı bayılır, sonuç kartı
	savas.dusman.kaptan.can = 0.0
	await _bekle(0.3)
	await _goruntu(klasor, "10_zafer_rehin")
	savas.devam()
	await _bekle(0.3)
	# Deniz canavarı
	gemi.govde = 90.0
	var c: Dictionary = canavarlar.liste[1]
	c.p = gemi.position + Vector2(320, 30)
	c.aci = PI
	c.bekleme = 8.0
	await _bekle(0.5)
	await _goruntu(klasor, "11_canavar")
	savas_baslat(c, 11, "bordalama")
	await _bekle(1.3)
	for i in 4:
		savas.bot_hamle()
		await _bekle(0.5)
	savas.oyuncu.zehir = 3.0
	await _goruntu(klasor, "12_canavar_savas")
	savas.kac()
	savas.devam()
	await _bekle(0.3)
	# G4: kaptan düellosu artık yalnız karada (bkz. 30_kara_duellosu)
	# Meyhane taş oyunu (savaş dışı dostane oyun) aşağıda 18_tas_esleme'de
	await _bekle(0.2)
	await _goruntu(klasor, "14_deniz_donus")
	# Kara: kasabaya çık, joystick'le yürü, NPC'lerle konuş, mini oyunlar
	gemi.govde = 62.0
	var kb: Node2D = kasabalar[0]
	gemi.position = yanasma_noktasi(kb) + Vector2(60, 10)
	kamera.reset_smoothing()
	await _bekle(0.3)
	karaya_cik(kb)
	korsan_kara.p = (kb.ada.rect as Rect2).position + Vector2(5.6, 6.6) * 64.0
	kamera.reset_smoothing()
	var j: Control = arayuz.joystick
	j.yon = Vector2(-0.8, -0.35)
	j._parmak = 99
	j._topuz = j.yon * j.YARICAP
	await _bekle(0.9)
	j.yon = Vector2.ZERO
	j._parmak = -1
	j._topuz = Vector2.ZERO
	korsan_kara.p = (kb.ada.rect as Rect2).position + Vector2(4.1, 6.0) * 64.0
	await _bekle(0.5)
	await _goruntu(klasor, "16_kasaba")
	altin = 120
	konus("hatice")
	await _bekle(2.6)
	await _goruntu(klasor, "17_diyalog")
	_diyalog_sec("eğlence")
	await _bekle(0.3)
	diyalog._gorunen = 999.0
	_diyalog_sec("Taşları")
	await _bekle(0.5)
	for i in 3:
		if baskin != null:
			baskin.bot_hamle()
		await _bekle(0.7)
	await _goruntu(klasor, "18_tas_esleme")
	if baskin != null:
		baskin.dusman_can = 0.0
		baskin._bitir(true, "kazandın!")
	await _bekle(2.0)
	diyalog.kapat()
	konus("riza")
	await _bekle(0.3)
	diyalog._gorunen = 999.0
	_diyalog_sec("İstiflerim")
	await _bekle(0.3)
	for i in 6:
		_paneller["yelken"].bot_hamle()
		await _bekle(0.12)
	await _bekle(0.4)
	await _goruntu(klasor, "19_kereste_istifi")
	istasyon_kapat()
	await _bekle(0.2)
	diyalog.kapat()
	gemiye_bin()
	# Denizde korsanla karşılaşma: konuşma penceresinden dövüş seçimi
	var kk: Dictionary = korsanlar.liste[0]
	gemi.position = Vector2(3000, 3600)
	kamera.reset_smoothing()
	kk.p = gemi.position + Vector2(260, -30)
	kk.aci = PI
	kk["_zorla"] = true
	deniz.kesfet(gemi.position)
	sis.yenile()
	await _bekle(0.3)
	karsilasma(kk)
	await _bekle(2.6)
	await _goruntu(klasor, "20_karsilasma")
	diyalog.kapat()
	await _onizleme_g(klasor)
	get_tree().quit()


## Siyaha yakın piksel oranı (G1 denetimi): HUD dışındaki orta bölgede.
func _siyah_orani() -> float:
	var img := get_viewport().get_texture().get_image()
	var koyu := 0
	var top := 0
	for y in range(200, mini(620, img.get_height()), 6):
		for x in range(360, mini(1080, img.get_width()), 6):
			var c := img.get_pixel(x, y)
			top += 1
			if c.get_luminance() < 0.12:
				koyu += 1
	return float(koyu) / maxf(1.0, float(top))


## G1-G7 önizlemeleri: hareket halinde harita, gemi sınıfları, dükkân, gemi içi, korsanlar tablosu, yeni NPC, kara düellosu.
func _onizleme_g(klasor: String) -> void:
	# G1: keşfedilmemiş denize doğru seyir — 3 kare, siyah alan olmamalı
	korsanlar.etkin = false
	canavarlar.etkin = false
	gemi.position = Vector2(6200, 2600)
	gemi.rotation = 0.0
	kamera.reset_smoothing()
	var j: Control = arayuz.joystick
	j.yon = Vector2(1, 0.15)
	j._parmak = 99
	j._topuz = j.yon * j.YARICAP
	gemi.ruzgar = 100.0
	var oranlar: Array = []
	for i in 3:
		await _bekle(0.7)
		await _goruntu(klasor, "21_harita_hareket_%d" % (i + 1))
		oranlar.append(_siyah_orani())
	j.yon = Vector2.ZERO
	j._parmak = -1
	j._topuz = Vector2.ZERO
	print("ONIZLEME G1 siyah oran (hareket halinde 3 kare): %s" % str(oranlar.map(func(x): return snappedf(x, 0.001))))
	# G6/G7: farklı büyüklükte AI korsan gemileri ve eşyalı oyuncu gemisi yan yana
	var dk := Dukkan
	durum.gemi.esyalar = ["fener", "sancak"]
	durum.gemi.top_sayi = 6
	gemi.position = Vector2(4300, 5200)
	gemi.rotation = 0.0
	gemi.hareketli = false
	kamera.reset_smoothing()
	var siniflar := [["sandal", 2, []], ["slup", 6, ["fener"]], ["brigantin", 10, ["sancak", "zirh_kaplama", "gozcu_sepeti"]], ["kalyon", 16, ["sancak", "zirh_kaplama", "fener", "sandiklar", "mahmuz", "gozcu_sepeti"]]]
	for i in 4:
		var k: Dictionary = sim.liste[i]
		k.batik = 0.0
		k.bekleme = 999.0
		k.gemi.sinif = siniflar[i][0]
		k.gemi.top_sayi = siniflar[i][1]
		k.gemi.esyalar = siniflar[i][2]
		k.gemi.yelken = 1 + i
		k.gemi.top_kalite = 1 + mini(i, 2)
		k.gemi.govde = 1 + i
		k.p = gemi.position + Vector2(-420 + i * 270, 190 if i % 2 == 0 else -170)
		k.aci = 0.0
		k.un = 30.0 + 60.0 * i
		sim._seviye_guncelle(k)
	deniz.alan_ac(Rect2(gemi.position - Vector2(800, 500), Vector2(1600, 1000)))
	sis.yenile()
	await _bekle(0.5)
	await _goruntu(klasor, "22_gemi_siniflari")
	# G3: dükkân — kaptana eşya al, sonra gemi sekmesi
	altin = 6000
	dukkan_ac("silah", "Kara Ferhat'ın Silahhanesi")
	dukkan_al("esya", "celik_gogusluk", kaptan())
	dukkan_al("esya", "cifte_tabanca", kaptan())
	await _bekle(0.1)
	dukkan_ekrani.sekme = "kiyafet"
	dukkan_al("esya", "tuylu_sapka", kaptan())
	dukkan_al("esya", "kizil_kaptan_ceketi", kaptan())
	await _bekle(0.4)
	await _goruntu(klasor, "23_dukkan_kiyafet")
	dukkan_ekrani.sekme = "gemi"
	dukkan_al("sinif", "")
	dukkan_al("yukseltme", "top_sayi")
	dukkan_al("yukseltme", "yelken")
	dukkan_al("gemi_esya", "zirh_kaplama")
	dukkan_al("gemi_esya", "gozcu_sepeti")
	dukkan_al("gemi_esya", "sandiklar")
	await _bekle(0.4)
	await _goruntu(klasor, "24_dukkan_gemi")
	ekranlari_kapat()
	# G6: gemi içi — mürettebat görev yerinde, yaralı revirde, rehineler ambarda
	dukkan_al("murettebat", "topcu")
	dukkan_al("murettebat", "tayfa")
	kadro()[2].durum = "saglam"
	kadro()[1].durum = "baygin"
	while durum.rehineler.size() < 3:
		durum.rehineler.append(Rpg.rehin_kaydi({"ad": "Rehin %d" % durum.rehineler.size(), "sinif": "tayfa", "can_max": 40, "palet": "dusman_tayfa", "ton": randf()}, "Deneme", 1))
	kadro()[4].yedek = true
	gemi_ici_ac()
	gemi_ici._secili = kadro()[0].id
	await _bekle(1.0)
	await _goruntu(klasor, "25_gemi_ici")
	gemi_ici.kat_degistir()
	await _bekle(0.8)
	await _goruntu(klasor, "25b_gemi_alt_kat")
	kadro()[4].yedek = false
	kadro()[1].durum = "saglam"
	ekranlari_kapat()
	# G7: yaşayan dünya — 30 gün hızlı ilerlet, korsanlar tablosu ve haberler
	sim.hizli_simule(30)
	korsanlar_ac()
	await _bekle(0.3)
	await _goruntu(klasor, "26_korsanlar_tablosu")
	ekranlari_kapat()
	# G7 + G6: savaşta iki geminin boyu (AI korsanın gerçek gemisi)
	var hk: Dictionary = sim.liste[3]
	hk.batik = 0.0
	hk.gemi.sinif = "kalyon"
	hk.gemi.top_sayi = 14
	hk.gemi.esyalar = ["sancak", "zirh_kaplama", "fener"]
	savas_baslat(hk, 31)
	await _bekle(1.3)
	for i in 3:
		savas.bot_hamle()
		await _bekle(0.45)
	savas.oyuncu.kadro[0].enerji = 100.0   # hazır yetenek kartı: DOKUN!
	await _bekle(0.1)
	await _goruntu(klasor, "27_savas_ai_korsan")
	savas.kac()
	savas.devam()
	await _bekle(0.3)
	# G5: yeni NPC konuşması ve G4: karada teke tek düello
	var kb: Node2D = kasabalar[0]
	gemi.position = yanasma_noktasi(kb)
	kamera.reset_smoothing()
	karaya_cik(kb)
	korsan_kara.p = (kb.ada.rect as Rect2).position + Vector2(10.0, 5.7) * 64.0
	kamera.reset_smoothing()
	await _bekle(0.4)
	await _goruntu(klasor, "28_kasaba_yeni_npc")
	konus("ferhat")
	await _bekle(2.4)
	await _goruntu(klasor, "29_npc_ferhat")
	_diyalog_sec("talim")
	_diyalog_sec("Kılıçlar")
	await _bekle(1.3)
	for i in 3:
		savas.bot_hamle()
		await _bekle(0.5)
	await _goruntu(klasor, "30_kara_duellosu")
	savas.kac()
	savas.devam()
	await _bekle(0.3)
	diyalog.kapat()
	gemiye_bin()
	# Yeni NPC'ler (3. tur): Mercan Kasabası'nda Şifacı Leyla ve Kumarbaz Zeki
	var km: Node2D = kasabalar[1]
	gemi.position = yanasma_noktasi(km)
	kamera.reset_smoothing()
	karaya_cik(km)
	korsan_kara.p = (km.ada.rect as Rect2).position + Vector2(5.0, 7.0) * 64.0
	kamera.reset_smoothing()
	await _bekle(0.5)
	await _goruntu(klasor, "31_mercan_npcler")
	konus("leyla")
	await _bekle(2.4)
	await _goruntu(klasor, "32_npc_leyla")
	diyalog.kapat()
	await _onizleme_c(klasor)
	await DenemeG8.onizleme(self, klasor)   # G8-G14
	await DenemeG15.onizleme(self, klasor)   # G15/G17: büyük harita, bölgeler, çok gemi
	await preload("res://betikler/deneme_g19.gd").onizleme(self, klasor)   # G19 (60-63)
	await DenemeG16.onizleme(self, klasor)   # G16 + G18 (55-59)
	await preload("res://betikler/deneme_g20.gd").onizleme(self, klasor)   # G20 yetenek düğmeleri, ağaç (65-68)


## Aşama C önizlemesi: Mercan'da liman ekranı (Sevda'dan), kendi limanın, haritada liman bayrakları, kuşatma savaşı.
func _onizleme_c(klasor: String) -> void:
	var lm: Dictionary = limanlar.ada_gore("Mercan Kasabası")
	konus("sevda")
	await _bekle(0.4)
	_diyalog_sec("Liman defteri")
	await _bekle(0.5)
	await _goruntu(klasor, "33_liman_ekrani")
	ekranlari_kapat()
	gemiye_bin()
	# Kuşatma savaşı (garnizon, 8 kişilik düşman kadrosu: sıkışık panel)
	lm.garnizon_guc = 5
	liman_eylem(lm, "kusat")
	await _bekle(1.3)
	for i in 3:
		savas.bot_hamle()
		await _bekle(0.45)
	await _goruntu(klasor, "35_kusatma_savas")
	savas_bitti("zafer", {"ganimet": 200})
	await _bekle(0.3)
	# Dünyada birkaç liman el değiştirsin: bir korsan küçük limanı alsın, kale kendi halinde
	var kucuk: Array = limanlar.liste.filter(func(x): return not x.kasaba)
	if kucuk.size() >= 2:
		limanlar.ele_gecir(kucuk[0], "korsan", sim.liste[0])
		limanlar.ele_gecir(kucuk[1], "korsan", sim.liste[2])
	lm.kasa = 140
	gemi.position = lm.yanasma + Vector2(140, 20)
	gemi.rotation = PI
	kamera.reset_smoothing()
	_liman_kontrol = 0.0
	await _bekle(0.6)
	await _goruntu(klasor, "34_harita_limanlar")
	if kucuk.size() >= 1:
		gemi.position = (kucuk[0].yanasma as Vector2) + Vector2(140, 20)
		deniz.alan_ac((kucuk[0].rect as Rect2).grow(600.0))
		sis.yenile()
		limanlar.queue_redraw()
		kamera.reset_smoothing()
		await _bekle(0.5)
		await _goruntu(klasor, "34b_korsan_limani")
	liman_ac(lm)
	await _bekle(0.3)
	await _goruntu(klasor, "36_kendi_limanin")
	ekranlari_kapat()


## Test yardımcısı: metninde parça geçen seçeneği seçer.
func _diyalog_sec(parca: String) -> bool:
	if not diyalog.acik:
		return false
	diyalog._gorunen = 9999.0
	for i in diyalog._secenekler.size():
		if str(diyalog._secenekler[i].metin).find(parca) >= 0:
			diyalog.secenek_sec(i)
			return true
	return false


func _test() -> void:
	gemi.hedef_ver(gemi.position + Vector2(1500, 400))
	for ad in ["yelken", "tamir", "pompa", "top"]:
		istasyon_ac(ad)
		for i in 30:
			_paneller[ad].bot_hamle()
			await _bekle(0.05)
		await _bekle(0.8)
	istasyon_kapat()
	await _bekle(1.0)
	# Match-3 birim denemeleri (motor, formüller, AI, baygın/ölüm, rehin)
	var m3_tamam: bool = Match3Deneme.calistir()
	# Ses yöneticisi: dosya yoksa prosedürel
	var sesler_tamam := true
	for ad in ses.TARIFLER:
		if ses.sentez(ad) == null:
			sesler_tamam = false
	ses.muzik("savas")
	print("TEST ses: prosedürel=%s dosya(kilic)=%s müzik=%s" % [str(sesler_tamam), str(ses._akislar.has("kilic")), ses.aktif_muzik])
	if not sesler_tamam:
		push_error("Prosedürel ses üretilemedi")
	# Eş zamanlı Match-3 savaşı: bot oyuncu vs AI (zaman 4 kat hızlı)
	Engine.time_scale = 4.0
	var mermi_once: int = gemi.mermi.demir + gemi.mermi.zincir + gemi.mermi.ates
	print("TEST jetonlar: hareket=%d mermi=%s" % [gemi.hareket, str(gemi.mermi)])
	gemi.govde = 100.0
	for ad in ["bordalama", "bordalama2"]:   # G4: denizde her savaş mürettebatlı; düello karada (_g_testleri)
		var k: Dictionary = korsanlar.liste[0 if ad == "bordalama" else 1]
		var altin0 := altin
		savas_baslat(k, 3 if ad == "bordalama" else 4)
		var enerji0: float = savas.oyuncu.kadro[0].enerji if not savas.oyuncu.kadro.is_empty() else -1.0
		var bekle := 0.0
		var hamle := 0
		while savasta and bekle < 180.0:
			if savas.asama == "savas" and savas.bot_hamle():
				hamle += 1
			if savas.asama == "son":
				print("TEST %s rapor: %s" % [ad, str(savas.rapor)])
				savas.devam()
			await _bekle(0.12)
			bekle += 0.12
		if savasta:
			print("TEST %s bitmedi: oyuncu=%.0f düşman=%.0f" % [ad, savas.oyuncu.kaptan.can, savas.dusman.kaptan.can])
			savas.kac()
			savas.devam()
		print("TEST match3 %s: sonuç=%s hamle=%d altın+%d rehin=%d moral=%.0f enerji0=%.0f kombo=%d" % [ad, son_savas_sonucu, hamle, altin - altin0, durum.rehineler.size(), durum.moral, enerji0, int(son_savas_raporu.get("kombo", 0))])
		if son_savas_sonucu != "zafer":
			push_error("Bot %s savaşını kazanamadı" % ad)
	# Koz: ambardaki rehin düşman moralini düşürür
	if durum.rehineler.is_empty():
		durum.rehineler.append(Rpg.rehin_kaydi({"ad": "Deneme Rehin", "sinif": "tayfa", "can_max": 30}, "Deneme", 1))
	savas_baslat(korsanlar.liste[3], 9, "bordalama")
	await _bekle(1.5)
	var moral0: float = savas.dusman.moral
	var apm0: float = savas._apm()
	var koz: bool = savas.koz_goster()
	print("TEST koz: %s moral %.0f->%.0f apm %.1f->%.1f" % [str(koz), moral0, savas.dusman.moral, apm0, savas._apm()])
	if not koz or savas.dusman.moral >= moral0:
		push_error("Koz çalışmadı")
	# Baygın kendi mürettebatı: süre dolunca ölür, kalıcı kayda düşer
	var kurban: Dictionary = {}
	for u in savas.oyuncu.kadro:
		if u.sinif == "topcu":
			kurban = u
	savas._uye_hasar(savas.oyuncu, kurban, 999.0, false)
	var baygin_mi: bool = kurban.durum == "baygin"
	# Kaçış
	savas.kac()
	savas.devam()
	print("TEST kaçış: sonuç=%s baygın=%s topçu sonrası=%s ölen=%s" % [son_savas_sonucu, str(baygin_mi), kurban.durum, str(son_savas_raporu.get("olenler", []))])
	if son_savas_sonucu != "kacis" or not baygin_mi:
		push_error("Kaçış ya da baygınlık çalışmadı")
	kurban.durum = "saglam"
	kurban.can = kurban.can_max
	# Canavar avı (kadrosuz dev, ısırığı zehirler)
	var cv: Dictionary = canavarlar.liste[0]
	var altin_once := altin
	savas_baslat(cv, 6, "bordalama")
	var cb := 0.0
	while savasta and cb < 180.0:
		if savas.asama == "savas":
			savas.bot_hamle()
		if savas.asama == "son":
			savas.devam()
		await _bekle(0.12)
		cb += 0.12
	if savasta:
		savas.kac()
		savas.devam()
	print("TEST canavar: sonuç=%s altın+%d" % [son_savas_sonucu, altin - altin_once])
	Engine.time_scale = 1.0
	print("TEST canavar sayısı=%d" % canavarlar.liste.size())
	# Eski gemi istasyonları savaş dışında çalışmaya devam eder (Top gülleleri → savaş enerjisi)
	if not m3_tamam:
		push_error("Match-3 birim denemeleri başarısız")
	await _kara_testi()
	await _g_testleri()
	await _c_testleri()
	await DenemeG8.calistir(self)   # G8-G14 (30 Kasım sabahı geri bildirimi)
	await DenemeG15.calistir(self)   # G15 büyük dünya + G17 çok gemi
	await preload("res://betikler/deneme_g19.gd").calistir(self)   # G19 gemi içinde hareket
	await DenemeG16.calistir(self)   # G16 + G18 (ada NPC'leri, satıcılar)
	if not preload("res://betikler/deneme_g20.gd").calistir(self): push_error("G20/G21 denemeleri başarısız")   # G20 yetenekler, G21 denge
	await preload("res://betikler/deneme_g21.gd").calistir(self)   # G21(b) ekonomi + G15/G16/G18 bağlantısı
	await preload("res://betikler/deneme_g22.gd").calistir(self)   # G22 performans düzeltmeleri oyunu değiştirmez
	print("TEST korsan sayısı=%d ilk korsan=%s mermi_once=%d" % [korsanlar.liste.size(), str(korsanlar.liste[0].p.round()), mermi_once])
	print("TEST TAMAM | govde=%.1f su=%.1f ruzgar=%.1f altin=%d konum=%s" % [gemi.govde, gemi.su, gemi.ruzgar, altin, str(gemi.position.round())])
	get_tree().quit()



## Kara, konuşma, görev ve mini oyun akışlarının testi.
func _kara_testi() -> void:
	Engine.time_scale = 4.0
	var kb: Node2D = kasabalar[0]
	gemi.govde = 60.0
	gemi.position = yanasma_noktasi(kb) + Vector2(40, 0)
	await _bekle(0.1)
	_eylem_guncelle()
	var eylem_deniz := _eylem
	eylem_bas()
	var cikis: Vector2 = korsan_kara.p
	arayuz.joystick.yon = Vector2(-1, 0)
	await _bekle(1.5)
	arayuz.joystick.yon = Vector2.ZERO
	print("TEST kara: eylem=%s karada=%s yürüdü=%.0f px npc=%d köylü=%d bina=%d" % [eylem_deniz, str(karada), cikis.distance_to(korsan_kara.p), kb.npcler.size(), kb.koylular.size(), kb.binalar.size()])
	# Hatice: rom al (altın -10, dostluk +6), sonra eşleştirme oyunu
	altin = 100
	var d0 := dostluk("hatice")
	konus("hatice")
	_diyalog_sec("rom alayım")
	await _bekle(0.1)
	diyalog.kapat()
	print("TEST konuşma: altın=%d dostluk %.0f->%.0f" % [altin, d0, dostluk("hatice")])
	konus("hatice")
	_diyalog_sec("eğlence")
	_diyalog_sec("Taşları")
	var bekle := 0.0
	var hamle := 0
	while baskin != null and bekle < 90.0:
		if baskin.asama == "bekle":
			baskin.bot_hamle()
			hamle += 1
		await _bekle(0.25)
		bekle += 0.25
	print("TEST taş eşleştirme: sonuç=%s hamle=%d diyalog=%s düğüm=%s" % [son_mini_sonuc, hamle, str(diyalog.acik), diyalog.dugum_ad])
	diyalog.kapat()
	# Rıza: tetris görevi (kereste istifi) -> onarım
	konus("riza")
	_diyalog_sec("İstiflerim")
	var tetris_acik: bool = acik_istasyon == "yelken" and _paneller["yelken"].gorev_hedef == 4
	for i in 10:
		_paneller["yelken"].bot_hamle()
		await _bekle(0.05)
	if _mini_oyun.get("tur", "") == "tetris":
		_katki("tetris_gorev", 1.0)   # bot rastgele oynadığı için görevi tamamlanmış say
	print("TEST kereste istifi: panel=%s sonuç=%s düğüm=%s gövde=%.0f" % [str(tetris_acik), son_mini_sonuc, diyalog.dugum_ad, gemi.govde])
	diyalog.kapat()
	# Kaptan: Kara Martı görevi -> karşılaşma -> baskın -> ödül
	konus("kaptan")
	_diyalog_sec("Bu iş bende")
	diyalog.kapat()
	var gorev1 := gorev_durumu("kara_marti")
	gemiye_bin()
	var km: Dictionary = korsanlar.liste[0]
	km["_zorla"] = true
	gemi.position = Vector2(3000, 3600)
	km.p = gemi.position + Vector2(200, 0)
	km.batik = 0.0
	karsilasma(km)
	var karsilasma_acik: bool = diyalog.acik and diyalog.npc == "korsan"
	_diyalog_sec("Bordala")
	var savas_acildi: bool = savasta
	bekle = 0.0
	while savasta and bekle < 180.0:
		if savas.asama == "savas":
			savas.bot_hamle()
		elif savas.asama == "son":
			savas.devam()
		await _bekle(0.12)
		bekle += 0.12
	print("TEST karşılaşma: konuşma=%s match3=%s sonuç=%s görev=%s->%s" % [str(karsilasma_acik), str(savas_acildi), son_savas_sonucu, gorev1, gorev_durumu("kara_marti")])
	if gorev_durumu("kara_marti") == "batti":
		var a0 := altin
		karaya_cik(kb)
		konus("kaptan")
		diyalog.kapat()
		print("TEST görev ödülü: +%d altın, görev=%s" % [altin - a0, gorev_durumu("kara_marti")])
		gemiye_bin()
	Engine.time_scale = 1.0

func _hata(kosul: bool, ad: String) -> void:
	if not kosul:
		push_error("G denemesi başarısız: " + ad)


## G1-G7 (29 Kasım akşamı kullanıcı geri bildirimi) denemeleri.
func _g_testleri() -> void:
	Engine.time_scale = 4.0
	if karada:
		gemiye_bin()
	# G1: harita kararması — gemi ilerlerken ekranın her köşesi önceden açık, sis siyah değil
	var g1_kapali := 0
	var bas: Vector2 = Vector2(5200, 3800)
	for adim in 30:
		var p := bas + Vector2(adim * 120.0, adim * 40.0)
		gemi.position = p
		gemi.rotation = Vector2(3, 1).angle()
		deniz.kesfet(p)
		deniz.kesfet(p + Vector2.RIGHT.rotated(gemi.rotation) * deniz.ILERI_BAKIS)
		var ileri := p + Vector2(120.0, 40.0)
		for kose in [Vector2(-640, -360), Vector2(640, -360), Vector2(-640, 360), Vector2(640, 360), Vector2(640, 0)]:
			if not deniz.acik_mi(ileri + kose):
				g1_kapali += 1
	sis.yenile()
	await _bekle(0.05)
	var pus: Color = sis.PUS
	print("TEST G1 harita: kapalı köşe=%d/150 keşif=%.0f ileri=%.0f sis rengi=%s (siyah değil=%s)" % [g1_kapali, deniz.KESIF_YARICAP, deniz.ILERI_BAKIS, str(pus), str(pus.v > 0.6)])
	_hata(g1_kapali == 0 and pus.v > 0.6, "G1 harita kararması")
	# G2: düşman hızı
	var apm_k := Rpg.apm(Rpg.dusman_kur("x", 1, _rng).kadro, 0.0, "kolay")
	var ort := 0.0
	for i in 50:
		ort += AI.bekleme(apm_k, _rng, false, false, true) / 50.0
	print("TEST G2 düşman hızı: kolay APM=%.1f (eski 13) normal=%.1f zor=%.1f ortalama bekleme=%.2f sn" % [apm_k, Rpg.apm([], 0.0, "normal"), Rpg.apm([], 0.0, "zor"), ort])
	_hata(apm_k >= 26.0 and ort < 2.4, "G2 APM")
	# G3: dükkân → stat artışı → savaşa yansıma → kayıt
	altin = 5000
	var kp := kaptan()
	var tb0 := Dukkan.taraf_bonusu(kp, savas_kadrosu(), durum.gemi, "bordalama")
	var can0 := float(kp.can_max)
	var m1 := dukkan_al("esya", "celik_pala", kp)
	var m2 := dukkan_al("esya", "zincir_zirh", kp)
	var m3 := dukkan_al("esya", "kaptan_sapkasi", kp)
	var tayfa0 := kadro().size()
	var m4 := dukkan_al("esya", "deri_yelek", kadro()[0])
	var bora_sav := Rpg.stat(kadro()[0], "savunma")
	var tb1 := Dukkan.taraf_bonusu(kp, savas_kadrosu(), durum.gemi, "bordalama")
	var h0 := Rpg.kirmizi_hasar(3, Rpg.carpanlar([], tb0).A, 1, 1.0) * (1.0 + float(tb0.renk.kirmizi))
	var h1 := Rpg.kirmizi_hasar(3, Rpg.carpanlar([], tb1).A, 1, 1.0) * (1.0 + float(tb1.renk.kirmizi))
	print("TEST G3 dükkân: %s | %s | %s | %s" % [m1, m2, m3, m4])
	print("TEST G3 stat: A bonus %.2f->%.2f, can %d->%d, 3 kırmızı hasar %.1f->%.1f, yeşil +%%%d, Bora savunma=%d, sandık=%s, altın=%d" % [tb0.saldiri, tb1.saldiri, int(can0), int(kp.can_max), h0, h1, int(tb1.renk.yesil * 100), int(bora_sav), str(durum.sandik), altin])
	_hata(tb1.saldiri > tb0.saldiri and float(kp.can_max) > can0 and h1 > h0 and (durum.sandik as Array).has("pasli_pala"), "G3 eşya statı")
	var m5 := dukkan_al("esya", "pasli_pala", kp)   # sandıktan kuşan (bedava)
	var m6 := dukkan_al("esya", "celik_pala", kp)
	print("TEST G3 sandık: %s | %s | sandık=%s" % [m5, m6, str(durum.sandik)])
	# gemi yükseltmesi + eşyası + sınıf
	var g: Dictionary = durum.gemi
	var boy0 := GemiGorunum.boyut(g)
	var top0 := int(g.top_sayi)
	var gm := [dukkan_al("yukseltme", "top_sayi"), dukkan_al("yukseltme", "top_kalite"), dukkan_al("gemi_esya", "fener"), dukkan_al("gemi_esya", "zirh_kaplama"),
		dukkan_al("gemi_esya", "sancak"), dukkan_al("sinif", ""), dukkan_al("yukseltme", "govde"), dukkan_al("murettebat", "topcu")]
	var boy1 := GemiGorunum.boyut(g)
	var tb2 := Dukkan.taraf_bonusu(kp, savas_kadrosu(), g, "bordalama")
	var tb_duello := Dukkan.taraf_bonusu(kp, [], g, "duello")
	var kat := GemiGorunum.katmanlar(g)
	print("TEST G3 gemi: %s" % " | ".join(gm))
	print("TEST G6 gemi görseli: sınıf=%s boy %s->%s top %d->%d katmanlar=%s kalkan(bordalama)=%d kalkan(düello)=%d tayfa %d->%d" % [g.sinif, str(boy0), str(boy1), top0, int(g.top_sayi), str(kat), int(tb2.kalkan), int(tb_duello.kalkan), tayfa0, kadro().size()])
	_hata(boy1.x > boy0.x and kat.has("fener") and kat.has("zirh") and kat.has("sancak") and int(g.top_sayi) > top0 and tb2.kalkan > tb_duello.kalkan and kadro().size() > tayfa0, "G6 katmanlı gemi")
	# Kayıt: yaz → JSON → geri yükle
	var js := JSON.stringify(kayit_sozlugu())
	var d = JSON.parse_string(js)
	var sinif0: String = g.sinif
	durum.gemi = Dukkan.yeni_gemi()
	kp.kusanilan = {}
	kayit_uygula(d)
	print("TEST G3 kayıt: %d bayt, gemi=%s esya=%s kaptan silah=%s dünya korsan=%d" % [js.length(), durum.gemi.sinif, str(durum.gemi.esyalar), str(kaptan().kusanilan.get("silah", "")), sim.liste.size()])
	_hata(str(durum.gemi.sinif) == sinif0 and str(kaptan().kusanilan.get("silah", "")) == "celik_pala", "G3 kayıt")
	# G6 iç sahne: mürettebat görev yerinde, baygın revirde, rehine ambarda
	var kurban: Dictionary = kadro()[1]
	kurban.durum = "baygin"
	if durum.rehineler.is_empty():
		durum.rehineler.append(Rpg.rehin_kaydi({"ad": "Kel Hasan", "sinif": "tayfa", "can_max": 40, "palet": "dusman_tayfa"}, "Deneme", 1))
	gemi_ici_ac()
	await _bekle(0.3)
	var ist := {}
	for u in kadro():
		ist[str(u.sinif) + ":" + str(u.ad)] = gemi_ici.istasyon(u.id)
	print("TEST G6 iç sahne: %s baygın=%s çizilen=%d rehine=%d" % [str(ist), gemi_ici.istasyon(kurban.id), gemi_ici.cizilen_karakter, durum.rehineler.size()])
	var topcu_ok := false
	var cerrah_ok := false
	for u in kadro():
		if u.sinif == "topcu" and gemi_ici.istasyon(u.id).begins_with("top:"):
			topcu_ok = true
		if u.sinif == "cerrah" and gemi_ici.istasyon(u.id) == "revir":
			cerrah_ok = true
	_hata(topcu_ok and cerrah_ok and gemi_ici.istasyon(kurban.id) == "revir_yatak", "G6 iç sahne")
	kurban.durum = "saglam"
	ekranlari_kapat()
	# G4: gemide mürettebatlı, karada teke tek
	var ks: Dictionary = korsanlar.liste[4]
	savas_baslat(ks, 5, "duello")
	var deniz_mod: String = savas.mod
	var deniz_kadro: int = savas.oyuncu.kadro.size()
	savas.kac()
	savas.devam()
	var kb: Node2D = kasabalar[0]
	gemi.position = yanasma_noktasi(kb)
	karaya_cik(kb)
	konus("ferhat")
	_diyalog_sec("talim")
	_diyalog_sec("Kılıçlar")
	var kara_mod: String = savas.mod if savas != null else "yok"
	var kara_kadro: int = savas.oyuncu.kadro.size() if savas != null else -1
	var kara_dk: int = savas.dusman.kadro.size() if savas != null else -1
	var bekle := 0.0
	while savasta and bekle < 120.0:
		if savas.asama == "savas":
			savas.bot_hamle()
		elif savas.asama == "son":
			savas.devam()
		await _bekle(0.12)
		bekle += 0.12
	print("TEST G4 savaş modu: deniz=%s (kadro %d) | kara=%s (kadro %d, düşman kadro %d) sonuç=%s dönüş düğümü=%s" % [deniz_mod, deniz_kadro, kara_mod, kara_kadro, kara_dk, son_savas_sonucu, diyalog.dugum_ad])
	_hata(deniz_mod == "bordalama" and deniz_kadro > 0 and kara_mod == "duello" and kara_kadro == 0 and kara_dk == 0, "G4 kara/deniz")
	diyalog.kapat()
	# G5: 5 yeni NPC, konuşmalar ve dükkân bağlantısı
	var npc_ok := 0
	for id in ["ferhat", "yusuf", "nuri", "nazli", "sevda"]:
		konus(id)
		var ac: bool = diyalog.acik and diyalog._secenekler.size() >= 3
		var metin: String = diyalog._metin
		var sesli: bool = FileAccess.file_exists("res://varliklar/ses/konusma/%s_selam.ogg" % id) or ResourceLoader.exists("res://varliklar/ses/konusma/%s_selam.ogg" % id)
		print("TEST G5 npc %s (%s): açık=%s seçenek=%d ses=%s \"%s\"" % [id, npc_adi(id), str(ac), diyalog._secenekler.size(), str(sesli), metin.left(50)])
		if ac:
			npc_ok += 1
		diyalog.kapat()
	konus("nuri")
	_diyalog_sec("anlat")
	var soylenti: String = diyalog._metin
	diyalog.kapat()
	konus("yusuf")
	_diyalog_sec("büyüt")
	var dk_ok: bool = dukkan_ekrani != null and dukkan_ekrani.sekme == "gemi"
	var kartlar: int = dukkan_ekrani.satirlar().size() if dukkan_ekrani != null else 0
	ekranlari_kapat()
	konus("sevda")
	_diyalog_sec("İş var")
	_diyalog_sec("Bu iş bende")
	print("TEST G5 söylenti: \"%s\" | dükkân bağlantısı=%s kart=%d | kâtip görevi=%s" % [soylenti.left(90), str(dk_ok), kartlar, gorev_durumu("rehin_kaptan")])
	_hata(npc_ok == 5 and soylenti.find("{") < 0 and dk_ok and gorev_durumu("rehin_kaptan") == "aktif", "G5 NPC")
	diyalog.kapat()
	gemiye_bin()
	# G7: oyuncunun karşılaştığı AI korsanın O ANKİ gerçek statları
	var hk: Dictionary = sim.liste[8]
	hk.batik = 0.0
	hk.bekleme = 0.0
	gemi.position = Vector2(3000, 3600)
	savas_baslat(hk, 12)
	var gercek: bool = savas.sim_korsan and savas.dusman.kadro.size() == hk.kadro.filter(func(u): return Rpg.ayakta(u)).size() and absf(float(savas.dusman.kaptan.can_max) - float(hk.kaptan.can_max)) < 0.5
	print("TEST G7 karşılaşma: %s Sv%d gemi=%s kadro=%d kaptan can=%d A_bonus=%.2f renk=%s gerçek=%s" % [hk.ad, int(hk.seviye), hk.gemi.sinif, savas.dusman.kadro.size(), int(savas.dusman.kaptan.can_max), float(savas.dusman.ekipman.saldiri), str(savas.dusman.ekipman.renk), str(gercek)])
	var a0 := altin
	bekle = 0.0
	while savasta and bekle < 180.0:
		if savas.asama == "savas":
			savas.bot_hamle()
		elif savas.asama == "son":
			savas.devam()
		await _bekle(0.12)
		bekle += 0.12
	print("TEST G7 sonuç: %s altın+%d korsan batık=%s haber=%s" % [son_savas_sonucu, altin - a0, str(float(hk.batik) > 0.0), str(sim.haberler[0].metin) if not sim.haberler.is_empty() else "-"])
	_hata(gercek, "G7 gerçek statlarla savaş")
	await _dunya_denemesi(false)
	await _b_testleri()
	await _npc_testleri()
	Engine.time_scale = 1.0


## G7 denge denemesi: 100 oyun gününü ayrı bir dünyada hızlı simüle eder (tek korsan herkesi yutmasın, ekonomi patlamasın).
func _dunya_denemesi(cik := true) -> void:
	# G7: 100 günlük hızlı dünya simülasyonu (ayrı bir dünya üzerinde, denge denetimi)
	var ds := DunyaSim.new()
	add_child(ds)
	ds.etkin = false
	ds.kur(deniz, 2026)
	ds.kasaba_iskeleleri = sim.kasaba_iskeleleri.duplicate()   # G13: AI'ler kasaba limanlarına da yanaşır
	var dl := LimanBetik.new()   # Aşama C: limanlar da aynı 100 günde vergi alır, AI'ler kuşatır
	add_child(dl)
	dl.kur(deniz, ds)
	ds.limanlar = dl
	var guc0: Array = ds.liste.map(func(x): return DunyaSim.guc_puani(x))
	var t0 := Time.get_ticks_msec()
	var oz: Dictionary = ds.hizli_simule(100)
	var sure := Time.get_ticks_msec() - t0
	print("TEST G7 dünya 100 gün (%d ms): en büyük=%s (Sv%d, %s, %d galibiyet) aktif=%d sınıflar=%s" % [sure, oz.en_buyuk, oz.en_seviye, oz.en_sinif, oz.en_galibiyet, oz.aktif, str(oz.siniflar)])
	print("TEST G7 denge: güç %.0f..%.0f (başta %.0f..%.0f) altın %d->%d istatistik=%s" % [oz.guc_min, oz.guc_max, guc0.min(), guc0.max(), oz.altin_once, oz.altin_sonra, str(oz.istatistik)])
	var ist2: Dictionary = oz.istatistik
	# G17: dünyadaki gemi sayısı ve tür dağılımı 100 gün sonra da 30-60 aralığında
	var ts: Dictionary = ds.tur_sayilari()
	var top_gemi: int = ts.values().reduce(func(a, b): return a + b, 0)
	print("TEST G17 dünya 100 gün gemiler: toplam=%d türler=%s ticaret seferi=%d" % [top_gemi, str(ts), int(ist2.get("ticaret", 0))])
	_hata(top_gemi >= 30 and top_gemi <= 60, "G17 100 gün gemi sayısı")
	var guc_s: Array = ds.siralama().map(func(x): return DunyaSim.guc_puani(x))
	guc_s.sort()
	var medyan: float = guc_s[guc_s.size() / 2] if not guc_s.is_empty() else 1.0
	print("TEST G7 tekel denetimi: en güçlü/medyan=%.1f (sınır 6), en çok galibiyet payı=%%%d (sınır 50)" % [float(oz.guc_max) / maxf(1.0, medyan), int(100.0 * oz.en_galibiyet / maxf(1.0, int(ist2.ai_savas)))])
	var dengeli: bool = oz.aktif >= 7 and int(ist2.dogan) > 0 and int(ist2.alisveris) > 5 and int(ist2.ai_savas) > 5 and oz.en_galibiyet < int(ist2.ai_savas) * 0.5 and oz.altin_sonra < 40000 and float(oz.guc_max) > guc0.max() and float(oz.guc_max) / maxf(1.0, medyan) < 6.0
	_hata(dengeli, "G7 dünya dengesi")
	var siralar := ds.siralama().slice(0, 3).map(func(x): return "%s Sv%d %s %d tayfa %d altın" % [x.ad, int(x.seviye), x.gemi.sinif, x.kadro.size(), int(x.altin)])
	print("TEST G7 ilk üç: %s" % " | ".join(siralar))
	for hb in ds.haberler.slice(0, 4):
		print("TEST G7 haber: gün %d %s" % [int(hb.gun), hb.metin])
	var sahipler := {}
	var en_cok := 0
	for l in dl.liste:
		var sa: String = dl.sahip_adi(l)
		sahipler[sa] = int(sahipler.get(sa, 0)) + 1
		if str(l.sahip) == "korsan":
			en_cok = maxi(en_cok, dl.liste.filter(func(x): return str(x.korsan_id) == str(l.korsan_id)).size())
	print("TEST C dünya 100 gün limanlar: %s istatistik=%s" % [str(sahipler), str(dl.istatistik)])
	_hata(en_cok <= LimanBetik.KORSAN_MAKS_LIMAN and int(dl.istatistik.ai_kusatma) > 0, "C limanlar dengesi")
	dl.queue_free()
	# Dünya durumu kayda yazılıp geri yükleniyor mu
	var kj := JSON.stringify(ds.kaydet())
	var ds2 := DunyaSim.new()
	ds2.deniz = deniz
	var yuklendi: bool = ds2.yukle(JSON.parse_string(kj))
	var ayni: bool = yuklendi and ds2.liste.size() == ds.liste.size() and str(ds2.liste[0].ad) == str(ds.liste[0].ad) and int(ds2.liste[0].altin) == int(ds.liste[0].altin) and ds2.gun == ds.gun
	print("TEST G7 dünya kaydı: %d bayt yüklendi=%s aynı=%s gün=%d" % [kj.length(), str(yuklendi), str(ayni), ds2.gun])
	_hata(ayni, "G7 dünya kaydı")
	ds.queue_free()
	ds2.free()
	if cik:
		get_tree().quit()


## Aşama C (30 Kasım gecesi) denemeleri: limanlar, vergi, garnizon, onarım, tayfa alımı, kuşatma, AI kuşatması, kayıt, tekil adlar.
func _c_testleri() -> void:
	if karada:
		gemiye_bin()
	ekranlari_kapat()
	var ls: Array = limanlar.liste
	var bas: Dictionary = limanlar.ada_gore("Başlangıç Limanı")
	var mer: Dictionary = limanlar.ada_gore("Mercan Kasabası")
	var fir: Dictionary = limanlar.ada_gore("Fırtına Kalesi")
	print("TEST C limanlar: %d (kasaba %d, küçük ada %d) Başlangıç=%s Mercan=%s Fırtına=%s" % [ls.size(), ls.filter(func(x): return x.kasaba).size(),
		ls.filter(func(x): return not x.kasaba).size(), bas.get("sahip"), mer.get("sahip"), fir.get("sahip")])
	_hata(ls.size() >= 5 and str(bas.sahip) == "oyuncu" and str(mer.sahip) == "tarafsiz" and fir.kale, "C liman verisi")
	# Vergi: bir gün geçince kendi limanının kasasına birikir; toplanınca altına geçer
	bas.kasa = 0
	for l in ls:
		l.degisim_gun = sim.gun + 1   # bu adımda AI kuşatması karışmasın
	sim.gun_isle()
	var kasa1 := int(bas.kasa)
	var a0 := altin
	var m1 := liman_eylem(bas, "vergi")
	print("TEST C vergi: 1 gün kasa=%d (vergi %d) topla='%s' altın %d->%d" % [kasa1, int(bas.vergi), m1, a0, altin])
	_hata(kasa1 == int(bas.vergi) and altin == a0 + kasa1 and int(bas.kasa) == 0, "C vergi")
	for i in 15:
		bas.kasa = mini(int(bas.kasa) + int(bas.vergi), int(bas.vergi) * limanlar.KASA_GUN)
	_hata(int(bas.kasa) == int(bas.vergi) * limanlar.KASA_GUN, "C kasa sınırı")
	bas.kasa = 0
	# Garnizon güçlendirme
	altin = 2000
	var g0 := int(bas.garnizon_guc)
	var m2 := liman_eylem(bas, "garnizon")
	print("TEST C garnizon: %d->%d '%s'" % [g0, int(bas.garnizon_guc), m2])
	_hata(int(bas.garnizon_guc) == g0 + 1 and altin == 2000 - 150 * g0, "C garnizon")
	# Onarım: tarafsız limanda ücretli, kendi limanında bedava
	gemi.govde = 50.0
	altin = 500
	var m3 := liman_eylem(mer, "tamir")
	var ucret := 500 - altin
	gemi.govde = 40.0
	var m4 := liman_eylem(bas, "tamir")
	print("TEST C onarım: Mercan '%s' (ücret %d) · Başlangıç '%s' gövde=%d" % [m3, ucret, m4, int(gemi.govde)])
	_hata(ucret == 50 and gemi.govde >= 100.0 and altin == 500 - 50, "C onarım")
	# Tayfa alımı: tarafsız limanda yalnız limanın yetiştirdiği sınıflar
	liman_eylem(mer, "tayfa")
	var sinif_l: Array = dukkan_ekrani.satirlar().map(func(x): return str(x.id)) if dukkan_ekrani != null else []
	ekranlari_kapat()
	liman_eylem(bas, "tayfa")
	var sinif_b: Array = dukkan_ekrani.satirlar().map(func(x): return str(x.id)) if dukkan_ekrani != null else []
	ekranlari_kapat()
	print("TEST C tayfa alımı: Mercan %s · kendi limanın %d sınıf" % [str(sinif_l), sinif_b.size()])
	_hata(not sinif_l.is_empty() and sinif_l.all(func(x): return x in mer.alim) and sinif_b.size() > sinif_l.size(), "C tayfa alımı")
	# Liman ekranı: eylemler
	liman_ac(mer)
	var ey: Array = liman_ekrani.eylemler().map(func(x): return str(x[0])) if liman_ekrani != null else []
	ekranlari_kapat()
	liman_ac(bas)
	var ey_b: Array = liman_ekrani.eylemler().map(func(x): return str(x[0])) if liman_ekrani != null else []
	ekranlari_kapat()
	print("TEST C liman ekranı: Mercan %s · Başlangıç %s" % [str(ey), str(ey_b)])
	_hata("kusat" in ey and not "kusat" in ey_b and "vergi" in ey_b and "garnizon" in ey_b, "C liman ekranı")
	# Kuşatma karadan başlatılsa da gemiden (bordalama, mürettebatlı) yapılır; zaferde liman oyuncunun
	var kb: Node2D = kasabalar[1]
	gemi.position = yanasma_noktasi(kb)
	karaya_cik(kb)
	var un0 := float(durum.un)
	liman_eylem(bulunulan_liman(), "kusat")
	var mod_k: String = savas.mod if savas != null else ""
	var dk_say: int = savas.dusman.kadro.size() if savas != null else 0
	var adlar_tekil: bool = savas != null and savas.dusman.kadro.map(func(u): return str(u.ad)).size() == _tekil_say(savas.dusman.kadro)
	print("TEST C kuşatma: karada=%s mod=%s garnizon=%s düşman kadro=%d (adlar tekil=%s)" % [str(karada), mod_k, str(savas != null and savas.garnizon), dk_say, str(adlar_tekil)])
	_hata(not karada and mod_k == "bordalama" and dk_say >= 2 and adlar_tekil, "C kuşatma modu")
	savas_bitti("zafer", {"ganimet": 120})
	print("TEST C ele geçirme: Mercan sahibi=%s ün +%.0f oyuncu limanı=%d günlük vergi=%d" % [mer.sahip, float(durum.un) - un0, limanlar.oyuncu_limanlari().size(), limanlar.gunluk_vergi_oyuncu()])
	_hata(str(mer.sahip) == "oyuncu" and float(durum.un) > un0 and limanlar.oyuncu_limanlari().size() == 2, "C ele geçirme")
	# Kaçış: liman sahibi değişmez
	liman_eylem(fir, "kusat")
	savas_bitti("kacis")
	_hata(fir.kale and str(fir.sahip) == "kale", "C kuşatmadan kaçış")
	# AI kuşatması: güçlü korsan tarafsız limanı alır, vergisini toplar; batınca liman tarafsız kalır
	var kucuk: Dictionary = ls.filter(func(x): return not x.kasaba)[0]
	var kk: Dictionary = sim.liste[0]
	kk.batik = 0.0
	var alindi := false
	for i in 30:
		if limanlar.ai_kusat(kucuk, kk):
			alindi = true
			break
	var al0 := int(kk.altin)
	kucuk.degisim_gun = -99
	sim.gun_isle()
	var vergi_aldi := int(kk.altin) - al0
	print("TEST C AI kuşatması: %s %s aldı=%s sahibi=%s haber='%s'" % [kk.ad, kucuk.ad, str(alindi), limanlar.sahip_adi(kucuk), str(sim.haberler[0].metin) if not sim.haberler.is_empty() else ""])
	_hata(alindi and str(kucuk.sahip) == "korsan" and str(kucuk.korsan_id) == str(kk.id), "C AI kuşatması")
	sim.batir(kk)
	sim.gun_isle()
	print("TEST C korsan batınca: %s sahibi=%s" % [kucuk.ad, kucuk.sahip])
	_hata(str(kucuk.sahip) == "tarafsiz", "C batan korsanın limanı")
	# Oyuncunun limanı AI'ye düşebilir
	var kk2: Dictionary = sim.liste[1]
	kk2.batik = 0.0
	var kaybetti := false
	for i in 40:
		if limanlar.ai_kusat(mer, kk2):
			kaybetti = true
			break
	print("TEST C oyuncu limanı düştü=%s (istatistik %s)" % [str(kaybetti), str(limanlar.istatistik)])
	_hata(kaybetti and int(limanlar.istatistik.oyuncu_kaybetti) >= 1, "C oyuncu limanı kaybı")
	# Kayıt: liman durumu yazılıp geri yükleniyor
	mer.kasa = 77
	var kj := JSON.stringify(limanlar.kaydet())
	var l2 := LimanBetik.new()
	l2.kur(deniz, null)
	l2.yukle(JSON.parse_string(kj))
	var m2l: Dictionary = l2.bul(str(mer.id))
	var ayni: bool = str(m2l.sahip) == str(mer.sahip) and str(m2l.korsan_id) == str(mer.korsan_id) and int(m2l.kasa) == 77 and int(l2.bul(str(bas.id)).garnizon_guc) == int(bas.garnizon_guc)
	print("TEST C liman kaydı: %d bayt aynı=%s" % [kj.length(), str(ayni)])
	_hata(ayni, "C liman kaydı")
	l2.free()
	var tam: Dictionary = kayit_sozlugu()
	_hata(tam.has("limanlar"), "C kayıt sözlüğü")
	# Tekil adlar: kalabalık düşman ve dünya korsanları
	var d6 := Rpg.dusman_kur("Deneme", 6, _rng)
	var hepsi_tekil := _tekil_say(d6.kadro) == (d6.kadro as Array).size()
	for k in sim.liste:
		if _tekil_say(k.kadro) != (k.kadro as Array).size():
			hepsi_tekil = false
	print("TEST C tekil adlar: güç 6 kadro %d kişi, tüm korsanlar tekil=%s" % [(d6.kadro as Array).size(), str(hepsi_tekil)])
	_hata(hepsi_tekil, "C tekil adlar")
	# Sevda'nın liman bağlantısı
	gemi.position = yanasma_noktasi(kasabalar[1])
	karaya_cik(kasabalar[1])
	diyalog.ac("sevda", "selam", _npc_degisken("sevda"))
	var secenek_var := false
	for o in diyalog._secenekler:
		if str(o.metin).find("Liman defteri") >= 0:
			secenek_var = true
	_diyalog_sec("Liman defteri")
	print("TEST C Sevda: seçenek=%s liman ekranı açıldı=%s" % [str(secenek_var), str(liman_ekrani != null)])
	_hata(secenek_var and liman_ekrani != null, "C Sevda liman bağlantısı")
	ekranlari_kapat()
	gemiye_bin()


func _tekil_say(kadro: Array) -> int:
	var d := {}
	for u in kadro:
		d[str(u.ad)] = true
	return d.size()


## Aşama B (30 Kasım gecesi) denemeleri: elle yetenek, kadro seçimi, limana göre fidye.
func _b_testleri() -> void:
	Engine.time_scale = 4.0
	if karada:
		gemiye_bin()
	for u in kadro():
		u.durum = "saglam"
		u.can = u.can_max
		u.erase("yedek")
	# Kadro seçimi: yedeğe ayrılan savaşa girmez
	var once := savas_kadrosu().size()
	gemi_ici_ac()
	var yedek_mi: bool = gemi_ici.yedek_degistir(kadro()[0].id)
	var sonra := savas_kadrosu().size()
	var liste_ayni: bool = gemi_ici.savas_listesi().size() == sonra
	ekranlari_kapat()
	print("TEST B kadro seçimi: %s yedekte=%s savaş kadrosu %d->%d (gemi içi listesi aynı=%s)" % [kadro()[0].ad, str(yedek_mi), once, sonra, str(liste_ayni)])
	_hata(yedek_mi and sonra < once and liste_ayni and not savas_kadrosu().has(kadro()[0]), "B kadro seçimi")
	kadro()[0].yedek = false
	# Elle yetenek: kartına dokununca çalışır (+%20), dokunulmazsa 5 sn sonra kendiliğinden
	var k: Dictionary = sim.liste[5]
	k.batik = 0.0
	savas_baslat(k, 41)
	await _bekle(1.4)
	var u0: Dictionary = savas.oyuncu.kadro[0]
	var u1: Dictionary = savas.oyuncu.kadro[1]
	u0.enerji = 100.0
	u1.enerji = 100.0
	await _bekle(0.05)
	savas._tus_bas("yetenek:0")
	var elle_ok: bool = float(u0.enerji) < 1.0 and savas.elle_sayisi == 1
	var u1_bekliyor: bool = float(u1.enerji) >= 100.0
	await _bekle(6.0)
	var oto_ok: bool = float(u1.enerji) < 100.0 and savas.elle_sayisi == 1
	print("TEST B elle yetenek: dokununca=%s (elle %d) hazırda bekledi=%s 5 sn sonra kendiliğinden=%s" % [str(elle_ok), savas.elle_sayisi, str(u1_bekliyor), str(oto_ok)])
	_hata(elle_ok and u1_bekliyor and oto_ok, "B elle yetenek")
	savas.kac()
	savas.devam()
	# Fidye: limana göre çarpan
	var carpanlar: Array = []
	for kb in kasabalar:
		aktif_kasaba = kb
		carpanlar.append("%s=%.1f" % [kb.veri.ad, liman_fidye_carpani()])
	print("TEST B fidye çarpanı: %s" % ", ".join(carpanlar))
	_hata(carpanlar.size() == 3 and carpanlar[2].ends_with("1.4"), "B fidye çarpanı")
	aktif_kasaba = null
	Engine.time_scale = 1.0


## 29 Kasım 3. tur: 5 yeni NPC (Piri Dede, Şifacı Leyla, Tayfa Başı Hızır, Balıkçı Kemal, Kumarbaz Zeki), ek konuşmalar, sesler.
func _npc_testleri() -> void:
	Engine.time_scale = 4.0
	var sesli := 0
	var toplam := 0
	for id in diyalog.veri:
		if not diyalog.veri[id] is Dictionary:
			continue
		for dg in diyalog.veri[id].get("dugumler", {}).values():
			if dg.has("ses"):
				toplam += 1
				if ResourceLoader.exists("res://varliklar/ses/konusma/%s.ogg" % dg.ses):
					sesli += 1
	var ok := 0
	for kb_i in [0, 1, 2]:
		var kb: Node2D = kasabalar[kb_i]
		for n in kb.npcler:
			if n.id in ["piri", "leyla", "hizir", "kemal", "zeki"]:
				konus(n.id)
				var a: bool = diyalog.acik and diyalog._secenekler.size() >= 3
				print("TEST NPC %s (%s, %s): açık=%s seçenek=%d" % [n.id, npc_adi(n.id), kb.veri.ad, str(a), diyalog._secenekler.size()])
				if a:
					ok += 1
				diyalog.kapat()
	print("TEST NPC sesler: %d/%d replik seslendirilmiş" % [sesli, toplam])
	_hata(ok == 5 and sesli == toplam, "yeni NPC'ler ve sesler")
	# Etkiler: Piri ipucu, Leyla şifa, Hızır ziyafet
	altin = 500
	var acik0 := 0
	for i in deniz.acik.size():
		acik0 += deniz.acik[i]
	konus("piri")
	_diyalog_sec("ipucu")
	diyalog.kapat()
	var acik1 := 0
	for i in deniz.acik.size():
		acik1 += deniz.acik[i]
	kadro()[0].durum = "yarali"
	kadro()[0].can = 5.0
	konus("leyla")
	_diyalog_sec("iyileştir")
	diyalog.kapat()
	var moral0 := float(durum.moral)
	durum.moral = 40.0
	konus("hizir")
	_diyalog_sec("ziyafet")
	diyalog.kapat()
	print("TEST NPC etkiler: ipucu açılan hücre +%d, şifa=%s, ziyafet moral 40->%d, altın=%d" % [acik1 - acik0, kadro()[0].durum, int(durum.moral), altin])
	_hata(acik1 >= acik0 and kadro()[0].durum == "saglam" and durum.moral >= 55.0 and altin == 500 - 25 - 20 - 40, "NPC etkileri")
	durum.moral = moral0
	# Balıkçı Kemal: canavar avı görevi → av → ödül
	konus("kemal")
	_diyalog_sec("avlarım")
	diyalog.kapat()
	var g0 := gorev_durumu("canavar_av")
	var karadaydi := karada
	if karada:
		gemiye_bin()
	var cv: Dictionary = canavarlar.liste[2]
	savas_baslat(cv, 77)
	var bekle := 0.0
	while savasta and bekle < 180.0:
		if savas.asama == "savas":
			savas.bot_hamle()
		elif savas.asama == "son":
			savas.devam()
		await _bekle(0.12)
		bekle += 0.12
	var g1 := gorev_durumu("canavar_av")
	var a0 := altin
	konus("kemal")
	diyalog.kapat()
	print("TEST NPC Kemal görevi: %s -> %s -> %s, ödül +%d" % [g0, g1, gorev_durumu("canavar_av"), altin - a0])
	_hata(g0 == "aktif" and g1 == "avlandi" and gorev_durumu("canavar_av") == "bitti", "Kemal görevi")
	if karadaydi:
		pass
	Engine.time_scale = 1.0
