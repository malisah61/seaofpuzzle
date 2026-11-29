extends Node2D
## Sea of Puzzle — ana oyun.
## Denizde joystick ya da dokunulan yere yelken açılır; gemi istasyonları (Yelken, Tamir, Pompa, Top) puzzle ile çalışır.
## Kasaba adalarında gemiden inilir: korsan joystick'le yürür, NPC'lerle konuşur (dallanan diyalog, dostluk, görevler),
## eşleştirme (Candy Crush tarzı) ve tetris mini oyunları oynanır. Korsanla karşılaşınca konuşma penceresinden
## dövüş türü seçilir. Durum user://kayit.json'a kaydedilir.
## Komut satırı: -- --onizleme=klasor  (ekran görüntüsü alır)  |  -- --deneme  (kısa çalışma testi)

const DUNYA := Vector2(10000, 7500)
const KasabaBetik := preload("res://betikler/kasaba.gd")
const DiyalogBetik := preload("res://betikler/diyalog.gd")
const KAYIT := "user://kayit.json"
const KORSAN_HIZ := 165.0
const VARSAYILAN_DOSTLUK := {"hatice": 45.0, "riza": 40.0, "kaptan": 50.0, "falci": 40.0, "selim": 35.0, "efe": 55.0, "komutan": 30.0}
const DenizBetik := preload("res://betikler/deniz.gd")
const SisBetik := preload("res://betikler/sis.gd")
const HazineBetik := preload("res://betikler/hazineler.gd")
const GemiBetik := preload("res://betikler/gemi.gd")
const ArayuzBetik := preload("res://betikler/arayuz.gd")
const SesBetik := preload("res://betikler/ses.gd")
const KorsanBetik := preload("res://betikler/korsanlar.gd")
const SavasBetik := preload("res://betikler/savas.gd")
const CanavarBetik := preload("res://betikler/canavarlar.gd")
const DuelloBetik := preload("res://betikler/puzzle/duello.gd")
const BaskinBetik := preload("res://betikler/puzzle/baskin.gd")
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
var duello: Control              # rampa düellosu paneli (savaşta kanca tutunca)
var son_duello_sonucu := 0.0
# Kara, kasaba ve konuşma (çekirdek durum)
var kasabalar: Array = []
var diyalog: CanvasLayer
var durum := {"dostluk": {}, "gorev": {}}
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


func _ready() -> void:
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
	deniz.olustur(DUNYA)

	for a in deniz.adalar:
		if a.kasaba != null:
			var k := KasabaBetik.new()
			add_child(k)
			k.kur(a.kasaba, a, self)
			kasabalar.append(k)

	hazineler = HazineBetik.new()
	hazineler.deniz = deniz
	add_child(hazineler)

	gemi = GemiBetik.new()
	gemi.position = deniz.baslangic_noktasi()
	gemi.hasar_aldi.connect(_hasar_aldi)
	add_child(gemi)

	korsanlar = KorsanBetik.new()
	korsanlar.deniz = deniz
	korsanlar.gemi = gemi
	korsanlar.kur()
	korsanlar.saldiri.connect(karsilasma)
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

	diyalog = DiyalogBetik.new()
	diyalog.oyun = self
	add_child(diyalog)
	diyalog.etki_istendi.connect(_etki)
	diyalog.oyun_istendi.connect(_mini_oyun_ac)
	diyalog.kapandi.connect(_diyalog_kapandi)

	deniz.kesfet(gemi.position)
	sis.queue_redraw()
	arayuz.bildir("Joystick ile yelken aç! Kasabaya yanaşınca karaya çık.")

	var argumanlar := OS.get_cmdline_user_args()
	for a in argumanlar:
		if a == "--deneme" or a.begins_with("--onizleme="):
			test_modu = true
	if not test_modu:
		kayit_yukle()
	for a in argumanlar:
		if a.begins_with("--onizleme="):
			_onizleme(a.trim_prefix("--onizleme="))
		elif a == "--deneme":
			_test()


func panel_genisligi() -> float:
	return 560.0 if acik_istasyon != "" or duello != null or baskin != null else 0.0


func istasyon_ac(ad: String) -> void:
	if duello != null or baskin != null:
		return   # düello sürerken istasyon değiştirilemez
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
			else:
				duello_bitti(miktar > 0.0)
		"tetris_gorev":
			if _mini_oyun.get("tur", "") == "tetris":
				_mini_oyun_bitti(true)


# --- Savaş (2. aşama) -------------------------------------------------------

func savas_baslat(k: Dictionary, tohum := -1) -> void:
	if savasta or baskin != null:
		return
	if diyalog.acik:
		diyalog.kapat()
	savasta = true
	_savas_korsan = k
	gemi.hareketli = false
	korsanlar.etkin = false
	canavarlar.etkin = false
	ses.cal("carpma", -2.0)
	savas = SavasBetik.new()
	arayuz.add_child(savas)
	arayuz.move_child(savas, 0)   # puzzle panelleri savaş tahtasının üstünde kalsın
	arayuz.savas_modu(true)
	savas.baslat(gemi, k, tohum)
	savas.bitti.connect(savas_bitti)
	savas.istasyon_istendi.connect(istasyon_ac)
	savas.duello_istendi.connect(duello_baslat)
	istasyon_ac("top" if gemi.hareket >= 3 else "yelken")


## Kanca tuttu: sağ panelde rampa dövüşü açılır, savaş tahtası bekler.
## dovus: "blok" = Kılıç Düellosu (düşen bloklar), "baskin" = Bordalama Baskını (8x8 eşleştirme).
func duello_baslat(ad: String, guc: int, dovus := "blok", tohum := -1) -> void:
	if duello != null:
		return
	istasyon_kapat()
	duello = BaskinBetik.new() if dovus == "baskin" else DuelloBetik.new()
	duello.gemi = gemi
	duello.kur(ad, guc, tohum)
	duello.katki.connect(_katki)
	duello.kapat_istendi.connect(func(): duello.teslim())
	arayuz.add_child(duello)
	acik_istasyon = ""


func duello_bitti(kazandi: bool) -> void:
	son_duello_sonucu = 1.0 if kazandi else -1.0
	var rapor := {}
	if duello != null:
		rapor = duello.rapor()
		duello.queue_free()
		duello = null
	if savas != null:
		savas.duello_bitti(kazandi, rapor)


func savas_bitti(sonuc: String, ganimet: int) -> void:
	if not savasta:
		return
	savasta = false
	son_savas_sonucu = sonuc
	savas.queue_free()
	savas = null
	arayuz.savas_modu(false)
	korsanlar.etkin = true
	canavarlar.etkin = true
	if duello != null:
		duello.queue_free()
		duello = null
	istasyon_kapat()
	var canavar_mi: bool = _savas_korsan.get("canavar", false)
	if sonuc == "zafer":
		altin += ganimet
		if canavar_mi:
			canavarlar.avla(_savas_korsan)
			arayuz.bildir("Canavar avlandı! +" + str(ganimet) + " altın")
		else:
			korsanlar.batir(_savas_korsan)
			_kara_marti_kontrol(_savas_korsan, true)
			arayuz.bildir("Zafer! Korsan battı, +" + str(ganimet) + " altın")
		ses.cal("altin")
	elif sonuc == "kacis":
		_savas_korsan.bekleme = 30.0
		# Kaçan gemi rakipten uzaklaşmış olarak denize döner
		var uzak: Vector2 = (gemi.position - _savas_korsan.p).normalized()
		if uzak == Vector2.ZERO:
			uzak = Vector2.RIGHT
		gemi.position += uzak * 220.0
		arayuz.bildir("Kaçtın! " + str(_savas_korsan.ad) + " geride kaldı")
	else:
		_savas_korsan.bekleme = 30.0
	kayit_yaz()


func _hasar_aldi(m: float) -> void:
	if m >= 5.0:
		ses.cal("carpma", -4.0)
		arayuz.bildir("Kayalığa çarptın! Gövde -" + str(int(m)))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and not savasta and not karada and not diyalog.acik and baskin == null:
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


func _process(delta: float) -> void:
	# Panel açıkken gemi, görünen sol alanın ortasında kalsın
	kamera.offset.x = lerpf(kamera.offset.x, panel_genisligi() / 2.0, minf(1.0, delta * 6.0))
	kamera.position = kamera_noktasi()
	_kayit_sayac += delta
	if _kayit_sayac > 20.0:
		_kayit_sayac = 0.0
		kayit_yaz()
	if savasta:
		return
	# Joystick: konuşma ya da puzzle paneli açıkken devre dışı
	var serbest: bool = not diyalog.acik and baskin == null and acik_istasyon == ""
	arayuz.joystick.etkin = serbest or (acik_istasyon != "" and not karada)
	var joy: Vector2 = arayuz.joystick.yon if arayuz.joystick.etkin else Vector2.ZERO
	if karada:
		gemi.joy = Vector2.ZERO
		_kara_isle(delta, joy if serbest else Vector2.ZERO)
		return
	gemi.joy = joy
	_eylem_guncelle()
	if deniz.kesfet(gemi.position):
		sis.queue_redraw()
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
	if limanda:
		gemi.govde = minf(100.0, gemi.govde + 4.0 * delta)
		gemi.su = maxf(0.0, gemi.su - 4.0 * delta)
	if limanda and not _limanda:
		arayuz.bildir("Limandasın: gemi onarılıyor")
	_limanda = limanda
	if gemi.govde <= 0.0:
		gemi.position = deniz.baslangic_noktasi()
		gemi.hareketli = false
		gemi.govde = 60.0
		gemi.su = 0.0
		arayuz.bildir("Gemi ağır hasar aldı, limana çekildi")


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


func karaya_cik(k: Node2D) -> void:
	istasyon_kapat()
	aktif_kasaba = k
	karada = true
	gemi.hareketli = false
	gemi.joy = Vector2.ZERO
	gemi.position = yanasma_noktasi(k)
	gemi.rotation = PI
	deniz.alan_ac((k.ada.rect as Rect2).grow(260.0))
	sis.queue_redraw()
	korsan_kara.p = k.cikis_noktasi
	korsan_kara.yon = Vector2.LEFT
	k.oyuncu = korsan_kara
	arayuz.kara_modu(true)
	arayuz.bildir(str(k.veri.ad) + ": hoş geldin kaptan!")
	ses.cal("ac", -4.0)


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
		sis.queue_redraw()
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
		if not n.is_empty():
			_yakin_npc = n.id
			metin = "Konuş: " + str(diyalog.veri.get(n.id, {}).get("kisa", npc_adi(n.id)))
		elif o.p.distance_to(aktif_kasaba.cikis_noktasi) < 70.0:
			metin = "Gemiye Bin"
	_eylem = metin
	arayuz.eylem_ayarla(metin)


func konus(id: String) -> void:
	korsan_kara.yuruyor = false
	diyalog.ac(id)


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
	elif e.begins_with("savas:"):
		var k := _karsilasma
		_karsilasma = {}
		diyalog.kapat()
		if k.is_empty():
			return
		match e.substr(6):
			"baskin":
				hizli_baskin(k)
			"tahta":
				savas_baslat(k)
			"kac":
				kac(k)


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
	if savasta or baskin != null or diyalog.acik or karada:
		return
	if test_modu and not k.get("_zorla", false):
		savas_baslat(k)
		return
	_karsilasma = k
	korsanlar.etkin = false
	canavarlar.etkin = false
	gemi.hareketli = false
	istasyon_kapat()
	ses.cal("carpma", -4.0)
	diyalog.ac("canavar" if k.get("canavar", false) else "korsan", "", {"korsan": str(k.ad)})


func kac(k: Dictionary) -> void:
	k.bekleme = 25.0
	var uzak: Vector2 = (gemi.position - k.p).normalized()
	if uzak == Vector2.ZERO:
		uzak = Vector2.RIGHT
	gemi.hedef_ver(gemi.position + uzak * 500.0)
	gemi.position += uzak * 120.0
	arayuz.bildir("Kaçtın! Rüzgar seninle")
	ses.cal("yelken")


## Bordalama Baskını'nı doğrudan açar (savaş tahtası olmadan). dostane: meyhane oyunu.
func hizli_baskin(k: Dictionary, dostane := false, rakip_ad := "") -> void:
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
		diyalog.ac(m.npc, m.kazan if kazandi else m.kaybet)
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
		diyalog.ac(m.npc, m.kazan if kazandi else m.kaybet)


func _kara_marti_kontrol(k: Dictionary, batti := false) -> void:
	if batti and str(k.get("ad", "")) == "Kara Martı" and gorev_durumu("kara_marti") == "aktif":
		durum.gorev["kara_marti"] = "batti"
		arayuz.bildir("Kara Martı battı! Kaptan Tuzsakal'a dön.")


# --- Kayıt (JSON) ----------------------------------------------------------------

func kayit_yaz() -> void:
	if test_modu:
		return
	var d := {
		"surum": 1, "altin": altin, "dostluk": durum.dostluk, "gorev": durum.gorev,
		"gemi": {"govde": gemi.govde, "su": gemi.su, "ruzgar": gemi.ruzgar, "hareket": gemi.hareket, "mermi": gemi.mermi,
			"konum": [gemi.position.x, gemi.position.y]},
	}
	var f := FileAccess.open(KAYIT, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))


func kayit_yukle() -> void:
	if not FileAccess.file_exists(KAYIT):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(KAYIT))
	if not d is Dictionary:
		return
	altin = int(d.get("altin", 0))
	durum.dostluk = d.get("dostluk", {})
	durum.gorev = d.get("gorev", {})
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
	sis.queue_redraw()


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
	gemi.jeton_ekle("hareket", 8)
	gemi.jeton_ekle("demir", 4)
	gemi.jeton_ekle("zincir", 1)
	gemi.jeton_ekle("ates", 1)
	savas_baslat(k, 7)
	istasyon_kapat()
	await _bekle(1.8)
	savas.bot_plan()
	await _bekle(0.2)
	await _goruntu(klasor, "7_savas")
	istasyon_ac("top")
	# Görüntü için rakibi bordaya yakın bir yere koy
	savas.rakip.p = Vector2i(7, 11)
	savas.rakip.yon = 0
	savas.rakip_plan = savas._planla(savas.rakip, savas.oyuncu.p, 4, ["demir", "zincir"])
	for i in 4:
		if savas.plan[i].h != "":
			savas._slot_tikla(i, "orta")
	savas.hareket_ekle("ileri")
	savas.secili_mermi = "ates"
	savas.atis_degistir(0, "sag")
	savas.sure = 0.0
	# Gülleler uçarken görüntü al
	var bekleme := 0.0
	while bekleme < 12.0 and not (savas.asama == "cozum" and savas._faz == 2 and not savas._toplar.is_empty() and savas._faz_t > 0.45):
		await _bekle(0.03)
		bekleme += 0.03
	await _goruntu(klasor, "8_savas_atis")
	# Rampa düellosu (kanca)
	istasyon_kapat()
	savas.asama = "duello"
	duello_baslat(str(k.ad), 2, "blok", 5)
	for i in 4:
		duello._rakip_hamle()
	for i in 8:
		duello.bot_hamle()
		await _bekle(0.1)
	await _bekle(0.5)
	duello.bot_hamle()
	await _bekle(0.12)
	await _goruntu(klasor, "9_duello")
	duello._bitir(true, "Rakibin yığını taştı!")
	var b2 := 0.0
	while savas != null and savas.asama != "son" and b2 < 6.0:
		await _bekle(0.05)
		b2 += 0.05
	await _bekle(0.6)
	await _goruntu(klasor, "10_savas_ozet")
	while savasta:
		await _bekle(0.1)
	# Deniz canavarı ve harpun
	gemi.govde = 90.0
	var c: Dictionary = canavarlar.liste[1]
	c.p = gemi.position + Vector2(320, 30)
	c.aci = PI
	c.bekleme = 8.0
	await _bekle(0.5)
	await _goruntu(klasor, "11_canavar")
	gemi.jeton_ekle("harpun", 4)
	gemi.jeton_ekle("hareket", 6)
	savas_baslat(c, 11)
	istasyon_kapat()
	await _bekle(1.8)
	savas.rakip.p = Vector2i(5, 11)
	savas.rakip.yon = 3
	for i in 4:
		savas.rakip_plan[i] = {"h": "", "sol": "", "sag": ""}
	for i in 4:
		if savas.plan[i].h != "":
			savas._slot_tikla(i, "orta")
	savas.hareket_ekle("ileri")
	savas.secili_mermi = "harpun"
	savas.atis_degistir(0, "sag")
	savas.sure = 0.0
	var b3 := 0.0
	while b3 < 12.0 and not (savas.asama == "cozum" and savas._faz == 2 and not savas._toplar.is_empty() and savas._faz_t > 0.5):
		await _bekle(0.03)
		b3 += 0.03
	await _goruntu(klasor, "12_canavar_savas")
	savas_bitti("kacis", 0)
	await _bekle(0.3)
	# Kanca seçimi ve Bordalama Baskını (hasar köprüsü: yaralı gövde = enkaz)
	gemi.govde = 52.0
	var k2: Dictionary = korsanlar.liste[2]
	k2.bekleme = 0.0
	savas_baslat(k2, 21)
	istasyon_kapat()
	await _bekle(1.2)
	savas.rakip.p = savas.oyuncu.p + Vector2i(1, -1)
	savas.kanca_at()
	await _bekle(0.3)
	await _goruntu(klasor, "13_kanca_secim")
	savas.asama = "plan"
	savas.kanca_at("baskin")
	await _bekle(0.4)
	for i in 5:
		duello.bot_hamle()
		var b4 := 0.0
		while duello.asama != "bekle" and b4 < 3.0:
			await _bekle(0.05)
			b4 += 0.05
	duello._dusman_hamle()
	for i in range(42, 64):
		if duello._renk(i) >= 0 and duello.kilit[i] == 0:
			duello.sayac[i] = 3
			break
	duello.bot_hamle()
	await _bekle(0.3)
	await _goruntu(klasor, "14_baskin")
	duello.dusman_can = 0.0
	duello._bitir(true, "teslim oldu!")
	var b5 := 0.0
	while savas != null and savas.asama != "son" and b5 < 6.0:
		await _bekle(0.05)
		b5 += 0.05
	await _bekle(0.6)
	await _goruntu(klasor, "15_gorev_raporu")
	while savasta:
		await _bekle(0.1)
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
	sis.queue_redraw()
	await _bekle(0.3)
	karsilasma(kk)
	await _bekle(2.6)
	await _goruntu(klasor, "20_karsilasma")
	get_tree().quit()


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
	# Savaş testi: bot oyuncu korsanla savaşır (zaman 4 kat hızlı)
	var mermi_once: int = gemi.mermi.demir + gemi.mermi.zincir + gemi.mermi.ates
	print("TEST jetonlar: hareket=%d mermi=%s" % [gemi.hareket, str(gemi.mermi)])
	Engine.time_scale = 4.0
	gemi.govde = 100.0
	var k: Dictionary = korsanlar.liste[0]
	savas_baslat(k, 3)
	var tur_sayisi := 0
	var son_istatistik := {}
	while savasta and tur_sayisi < 10:
		await _bekle(0.3)
		if not savasta:
			break
		son_istatistik = savas.istatistik.duplicate()
		if savas.asama == "plan":
			_paneller["yelken"].bot_hamle()
			if not _paneller.has("top"):
				istasyon_ac("top")
			_paneller["top"].bot_hamle()
			_paneller["top"].bot_hamle()
			for ad in ["tamir", "pompa"]:
				if _paneller.has(ad):
					_paneller[ad].bot_hamle()
			gemi.jeton_ekle("hareket", 3)   # test botu Yelken'de insan kadar hızlı değil
			savas.bot_plan()
			savas.sure = 0.0
			tur_sayisi += 1
	if savasta:
		print("TEST savaş 10 turda bitmedi: rakip can=%.0f govde=%.0f atışlar=%s mermi=%s" % [savas.rakip.can, gemi.govde, str(savas.istatistik), str(gemi.mermi)])
		savas_bitti("kacis", 0)
	else:
		print("TEST savaş bitti: sonuç=%s tur=%d altin=%d govde=%.0f atışlar=%s" % [son_savas_sonucu, tur_sayisi, altin, gemi.govde, str(son_istatistik)])
	# Kaçış testi: kenardan dışarı sürmek savaşı bitirir
	gemi.govde = 100.0
	savas_baslat(korsanlar.liste[3], 4)
	await _bekle(0.3)
	savas.oyuncu.p = Vector2i(0, 8)
	savas.oyuncu.yon = 3
	savas.harita[8 * 16] = 0
	gemi.jeton_ekle("hareket", 2)
	savas.hareket_ekle("ileri")
	savas.sure = 0.0
	var bekle := 0.0
	while savasta and bekle < 12.0:
		await _bekle(0.1)
		bekle += 0.1
	print("TEST kaçış: sonuç=%s" % son_savas_sonucu)
	if son_savas_sonucu != "kacis":
		push_error("Kaçış çalışmadı")
	# Rampa düellosu testi: kanca at, bot düello oynar
	gemi.govde = 100.0
	savas_baslat(korsanlar.liste[4], 8)
	await _bekle(0.3)
	if savas.asama == "plan":
		savas.rakip.p = savas.oyuncu.p + Vector2i(1, 0)
		savas.kanca_at("blok")
	bekle = 0.0
	var hamle := 0
	while duello != null and bekle < 60.0:
		duello.bot_hamle()
		hamle += 1
		await _bekle(0.3)
		bekle += 0.3
	bekle = 0.0
	while savasta and son_duello_sonucu > 0.0 and bekle < 8.0:
		await _bekle(0.1)
		bekle += 0.1
	print("TEST düello: sonuç=%s hamle=%d savaş sonucu=%s" % [str(son_duello_sonucu), hamle, son_savas_sonucu if not savasta else "sürüyor"])
	if son_duello_sonucu == 0.0:
		push_error("Düello bitmedi")
	if savasta:
		savas_bitti("kacis", 0)
	# Bordalama Baskını testi: yaralı gövde enkaz getirir, bot eşleştirir
	gemi.govde = 55.0
	savas_baslat(korsanlar.liste[5], 12)
	await _bekle(0.3)
	var baskin_enkaz := -1
	if savas.asama == "plan":
		savas.rakip.p = savas.oyuncu.p + Vector2i(0, -1)
		savas.kanca_at("baskin")
		if duello != null:
			baskin_enkaz = duello.enkaz_baslangic
	bekle = 0.0
	hamle = 0
	var baskin_rapor := {}
	while duello != null and bekle < 120.0:
		if duello.asama == "bekle":
			duello.bot_hamle()
			hamle += 1
		baskin_rapor = duello.rapor()
		await _bekle(0.2)
		bekle += 0.2
	bekle = 0.0
	while savasta and son_duello_sonucu > 0.0 and savas != null and savas.asama != "son" and bekle < 8.0:
		await _bekle(0.1)
		bekle += 0.1
	print("TEST baskın: sonuç=%s hamle=%d enkaz=%d rapor=%s" % [str(son_duello_sonucu), hamle, baskin_enkaz, str(baskin_rapor)])
	if savas != null and savas.asama == "son":
		print("TEST ganimet paylaşımı: brüt=%d bakım=%d net=%d denizcilik=%s" % [savas.brut_ganimet, savas.bakim_payi, savas.ganimet, savas.denizcilik_derecesi()])
	while savasta and bekle < 16.0:
		await _bekle(0.1)
		bekle += 0.1
	if savasta:
		savas_bitti("kacis", 0)
	# Canavar avı: bot harpunla avlar
	gemi.govde = 100.0
	istasyon_ac("top")
	_paneller["top"].secili = 3
	for i in 6:
		_paneller["top"].bot_hamle()
	istasyon_kapat()
	print("TEST harpun=%d" % gemi.mermi.harpun)
	var cv: Dictionary = canavarlar.liste[0]
	var altin_once := altin
	savas_baslat(cv, 6)
	var ct := 0
	var cist := {}
	while savasta and ct < 12:
		await _bekle(0.3)
		if not savasta:
			break
		cist = savas.istatistik.duplicate()
		if savas.asama == "plan":
			_paneller["top"].bot_hamle()
			for ad in ["tamir", "pompa"]:
				_paneller[ad].bot_hamle()
			gemi.jeton_ekle("hareket", 3)
			gemi.jeton_ekle("harpun", 1)
			savas.bot_plan()
			savas.sure = 0.0
			ct += 1
	if savasta:
		print("TEST canavar 12 turda bitmedi: can=%.0f govde=%.0f atışlar=%s" % [savas.rakip.can, gemi.govde, str(savas.istatistik)])
		savas_bitti("kacis", 0)
	else:
		print("TEST canavar: sonuç=%s tur=%d altın+%d atışlar=%s" % [son_savas_sonucu, ct, altin - altin_once, str(cist)])
	Engine.time_scale = 1.0
	print("TEST canavar sayısı=%d" % canavarlar.liste.size())
	await _kara_testi()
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
	_diyalog_sec("Kılıçlar")
	var baskin_acildi: bool = baskin != null
	bekle = 0.0
	while baskin != null and bekle < 120.0:
		if baskin.asama == "bekle":
			baskin.bot_hamle()
		await _bekle(0.25)
		bekle += 0.25
	print("TEST karşılaşma: konuşma=%s baskın=%s sonuç=%s görev=%s->%s" % [str(karsilasma_acik), str(baskin_acildi), son_mini_sonuc, gorev1, gorev_durumu("kara_marti")])
	if gorev_durumu("kara_marti") == "batti":
		var a0 := altin
		karaya_cik(kb)
		konus("kaptan")
		diyalog.kapat()
		print("TEST görev ödülü: +%d altın, görev=%s" % [altin - a0, gorev_durumu("kara_marti")])
		gemiye_bin()
	Engine.time_scale = 1.0
