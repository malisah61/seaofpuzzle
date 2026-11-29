extends Node2D
## Sea of Puzzle — ana oyun.
## Denizde joystick ya da dokunulan yere yelken açılır; gemi istasyonları (Yelken, Tamir, Pompa, Top) puzzle ile çalışır.
## Kasaba adalarında gemiden inilir: korsan joystick'le yürür, NPC'lerle konuşur (dallanan diyalog, dostluk, görevler),
## eşleştirme (Candy Crush tarzı) ve tetris mini oyunları oynanır. Korsanla karşılaşınca konuşma penceresinden
## dövüş türü seçilir. Durum user://kayit.json'a kaydedilir.
## TÜM SAVAŞLAR eş zamanlı Match-3 dövüşüyle yapılır (betikler/savas/savas_yoneticisi.gd, TASARIM.md):
## karşılaşmada "Bordala" (kaptan + mürettebat) ya da "Kaptan düellosu" seçilir.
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
const SesBetik := preload("res://betikler/ses_yoneticisi.gd")
const KorsanBetik := preload("res://betikler/korsanlar.gd")
const SavasBetik := preload("res://betikler/savas/savas_yoneticisi.gd")
const Rpg := preload("res://betikler/durum/rpg.gd")
const Motor := preload("res://betikler/savas/match3_motoru.gd")
const AI := preload("res://betikler/savas/murettebat_ai.gd")
const Match3Deneme := preload("res://betikler/savas/match3_deneme.gd")
const CanavarBetik := preload("res://betikler/canavarlar.gd")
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
var son_savas_raporu := {}
# Kara, kasaba ve konuşma (çekirdek durum)
var kasabalar: Array = []
var diyalog: CanvasLayer
var durum := {"dostluk": {}, "gorev": {}, "murettebat": {}, "rehineler": [], "moral": 70.0}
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
	murettebat_hazirla()
	arayuz.bildir("Joystick ile yelken aç! Kasabaya yanaşınca karaya çık.")

	var argumanlar := OS.get_cmdline_user_args()
	for a in argumanlar:
		if a == "--deneme" or a.begins_with("--onizleme="):
			test_modu = true
	if not test_modu:
		kayit_yukle()
		ses.muzik("deniz")
	for a in argumanlar:
		if a.begins_with("--onizleme="):
			_onizleme(a.trim_prefix("--onizleme="))
		elif a == "--deneme":
			_test()


func panel_genisligi() -> float:
	return 560.0 if acik_istasyon != "" or baskin != null else 0.0


func istasyon_ac(ad: String) -> void:
	if savasta or baskin != null:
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


func kaptan() -> Dictionary:
	return durum.murettebat.kaptan


func kadro() -> Array:
	return durum.murettebat.kadro


## k: korsan ya da canavar. mod: "bordalama" (kaptan + kadro) | "duello" (yalnız kaptanlar).
func savas_baslat(k: Dictionary, tohum := -1, mod := "bordalama") -> void:
	if savasta or baskin != null:
		return
	if diyalog.acik:
		diyalog.kapat()
	istasyon_kapat()
	murettebat_hazirla()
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
	savas.kur(self, k, kaptan(), kadro(), mod, tohum, minf(60.0, gulle * 8.0))
	savas.bitti.connect(savas_bitti)


func savas_bitti(sonuc: String, rapor: Dictionary = {}) -> void:
	if not savasta:
		return
	savasta = false
	son_savas_sonucu = sonuc
	son_savas_raporu = rapor
	if savas != null:
		savas.queue_free()
		savas = null
	arayuz.savas_modu(false)
	ses.muzik("deniz")
	korsanlar.etkin = true
	canavarlar.etkin = true
	var canavar_mi: bool = _savas_korsan.get("canavar", false)
	var olen: Array = rapor.get("olenler", [])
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
			arayuz.bildir("Canavar avlandı! +%d altın" % (brut - bakim))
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
		kac(_savas_korsan)
		arayuz.bildir("Yenildin! Gövde -15, tayfa geri çekildi")
	if not olen.is_empty():
		arayuz.bildir("Kaybedilen: " + ", ".join(olen))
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
	_murettebat_dinlen(delta, limanda)
	if limanda and not _limanda:
		arayuz.bildir("Limandasın: gemi onarılıyor")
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
			"bordalama", "baskin":
				savas_baslat(k, -1, "bordalama")
			"duello", "tahta":
				savas_baslat(k, -1, "duello")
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
		"murettebat": durum.murettebat, "rehineler": durum.rehineler, "moral": durum.moral,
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
	var mr = d.get("murettebat", {})
	if mr is Dictionary and mr.has("kaptan") and mr.has("kadro"):
		durum.murettebat = mr
	durum.rehineler = d.get("rehineler", [])
	durum.moral = float(d.get("moral", 70.0))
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
	# Özel taşlar, kilitler, mürekkep sisi ve baygın mürettebat
	while savas.oyuncu.asama != "bekle":
		await _bekle(0.05)
	savas.vitrin()
	savas.dusman.sis = 3.5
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
	# Kaptan düellosu: mürettebatsız, orta sütunda renk rehberi
	var k2: Dictionary = korsanlar.liste[2]
	savas_baslat(k2, 21, "duello")
	await _bekle(1.3)
	for i in 3:
		savas.bot_hamle()
		await _bekle(0.5)
	await _goruntu(klasor, "13_kaptan_duellosu")
	savas.kac()
	savas.devam()
	await _bekle(0.3)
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
	for ad in ["bordalama", "duello"]:
		var k: Dictionary = korsanlar.liste[0 if ad == "bordalama" else 1]
		var altin0 := altin
		savas_baslat(k, 3 if ad == "bordalama" else 4, ad)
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
