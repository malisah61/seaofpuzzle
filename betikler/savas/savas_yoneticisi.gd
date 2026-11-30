extends Control
## SAVAŞ YÖNETİCİSİ (BattleController) — oyundaki TEK savaş mekaniği: eş zamanlı Match-3 dövüş.
## Solda oyuncunun, sağda düşman kaptanın 8x8 tahtası; sıra yok, iki taraf aynı anda oynar.
## Taş etkileri, güç çarpanları, baygın→ölüm, moral, rehin: TASARIM.md 4. Mantık: match3_motoru + durum/rpg + murettebat_ai.
## mod: "bordalama" (kaptan + kadro) | "duello" (yalnız kaptanlar, ekipman bonusu). Canavar: kadrosuz dev, ısırığı zehirler.
## Bitiş: bitti(sonuc: "zafer"|"yenilgi"|"kacis", rapor) — rapor: ganimet, rehineler, ölenler, kombo, hasar.

## G22: tam ekran ve opak — açıkken arkadaki dünya çizilmez (oyun.gd _ortu_guncelle; görüntü değişmez)
var tam_ekran_opak := true

signal bitti(sonuc: String, rapor: Dictionary)

const Motor := preload("res://betikler/savas/match3_motoru.gd")
const Rpg := preload("res://betikler/durum/rpg.gd")
const AI := preload("res://betikler/savas/murettebat_ai.gd")
const Cizim := preload("res://betikler/harita/cizim.gd")
const KG := preload("res://betikler/karakter_gorunum.gd")
const Karakter := preload("res://betikler/karakter.gd")
const V := preload("res://betikler/varlik.gd")
const CanavarBetik := preload("res://betikler/canavarlar.gd")
const Dukkan := preload("res://betikler/dukkan.gd")
const GemiGorunum := preload("res://betikler/gemi_gorunum.gd")
const Yet := preload("res://betikler/savas/yetenekler.gd")
const YetenekAgaci := preload("res://betikler/savas/yetenek_agaci.gd")
## G20 yetenek ikonu yedek renkleri (Sprite Atölye ikonu yoksa kod çizimi)
const YETENEK_RENK := {"gulle_yagmuru": Color(0.95, 0.4, 0.2), "acil_mudahale": Color(0.4, 0.9, 0.45), "sabotaj": Color(0.7, 0.45, 1.0),
	"siper": Color(0.55, 0.75, 1.0), "manevra": Color(0.35, 0.65, 0.95), "bagiris": Color(1.0, 0.82, 0.3),
	"kaptan_emri": Color(1.0, 0.8, 0.25), "korsan_ofkesi": Color(1.0, 0.35, 0.25), "demir_irade": Color(0.6, 0.7, 0.85), "sifali_el": Color(0.45, 1.0, 0.6)}
const YETENEK_HARF := {"gulle_yagmuru": "G", "acil_mudahale": "+", "sabotaj": "K", "siper": "S", "manevra": "M", "bagiris": "!",
	"kaptan_emri": "E", "korsan_ofkesi": "Ö", "demir_irade": "D", "sifali_el": "Ş"}

const HC := 54.0                  # hücre boyu (8 × 54 = 432 px tahta)
const UST := 150.0                # tahtaların üst kenarı
const KENAR := 22.0
const DUSME_HIZ := 10.0           # hücre/sn
const KADEME_ARA := 0.1           # kademeler arası bekleme (sn)
const TAKAS_SURE := 0.13
const ELLE_SURE := 5.0              # hazır yetenek bu kadar sn dokunulmazsa kendiliğinden çalışır
const ELLE_BONUS := 1.2             # elle tetiklenen yetenek %20 güçlü
const KOMBO_SOZU := ["", "", "ÇAT!", "BAM!", "PAT!", "BUUM!", "VUŞŞ!", "BADABUM!"]
const YAZI := Color(1.0, 0.95, 0.84)
const SOLUK := Color(0.85, 0.78, 0.65)
const KOYU := Color(0.1, 0.06, 0.04)


## Bir tarafın (oyuncu ya da düşman) tüm savaş durumu.
class Taraf:
	const R := preload("res://betikler/durum/rpg.gd")
	var motor: RefCounted
	var oyuncu := true
	var kaptan: Dictionary
	var kadro: Array = []
	var ekipman := {}
	var kalkan := 0.0
	var kritik := 0.0           # sarı yükü: sonraki kırmızıya +kritik çarpanı
	var sabotaj := 0.0          # mor yükü: her 3'te rakibe 1 kilit
	var yavas := 0.0            # rakibin mavisiyle yavaşlama süresi
	# G8: eski "mürekkep sisi" (tahtanın ortasını karartan dikdörtgen) kaldırıldı → motor.murekkep (rengi gizlenen taşlar)
	var zehir := 0.0            # canavar ısırığı (yeşil siler)
	var moral := 100.0
	var asama := "bekle"        # bekle | takas | geri | coz
	var t := 0.0
	var ta := -1
	var tb := -1
	var ofs := PackedFloat32Array()
	var solan: Array = []
	var secili := -1
	var ai_sayac := 1.5
	var kademe_max := 0
	var hasar_toplam := 0.0
	var ozel_sayisi := 0
	var hamle := 0
	var kilit_parilti := {}     # hücre -> yaş (yeni kilit canlandırması)
	var ipucu: Array = []
	var bos := 0.0
	var sarsinti := 0.0
	var anim := {}              # üye id -> [anim, başlangıç zamanı]
	# G20/G21: yedek, yetenek durumları, kaptan gücü, AI stratejisi
	var yedek: Array = []       # ön safta olmayan ayaktaki tayfa (azalan getirili pasif bonus; bayılanın yerine geçer)
	var yedekten := 0
	var siper := 0              # bloklanacak vuruş sayısı (Siper / Demir İrade)
	var siper_sure := 0.0
	var manevra := 0.0          # Manevra kalan sn
	var manevra_oran := 0.3
	var emir := 0.0             # Kaptan Emri kalan sn
	var kguc := ""              # kaptanın özel gücü
	var kenerji := 0.0
	var kbekleme := 0.0
	var ktut := 0.0
	var ai := false             # bu tarafı AI mı oynuyor (düşman her zaman; denge simülasyonunda oyuncu da)
	var strateji := ""          # AI renk stratejisi (G21 a)
	var yetenek_say := {}       # yetenek id -> kullanım
	var kosullu := 0            # AI: koşulu oluştuğu için kullanılan
	var kosulsuz := 0           # AI: tutma süresi dolduğu için kullanılan
	var yeniden_coz := false    # tahta dışarıdan değişti (gülle): bekle'de kademe çözülsün
	var ai_durum := {}
	var ai_durum_t := 0.0
	var guc_carpan := 1.0        # G21(c): güç farkı hasar çarpanı (savaş başında)
	var en_buyuk := 0.0         # tek vuruşta verilen en büyük hasar (denge ölçümü)

	func carpan() -> Dictionary:
		var c := R.carpanlar(kadro, ekipman, yedek)
		if emir > 0.0:
			c.A = float(c.A) * 1.25
		return c

	func can_oran() -> float:
		return float(kaptan.can) / maxf(1.0, float(kaptan.can_max))


var oyun: Node
var mod := "bordalama"
var canavar := false
var canavar_tur := ""
var rakip_ad := "Korsan"
var rakip_guc := 1
var garnizon := false            # Aşama C: liman kuşatması (düşman = liman garnizonu)
var oyuncu: Taraf
var dusman: Taraf
var asama := "basla"              # basla | savas | son
var sonuc := ""
var teslim := false
var rapor := {}
var test_modu := false
var _zaman := 0.0
var _basla_t := 0.0
var _rng := RandomNumberGenerator.new()
var _parcaciklar: Array = []
var _patlamalar: Array = []
var _sayilar: Array = []          # yüzen sayılar {p, metin, renk, yas}
var _kayan: Array = []            # kayan bilgi satırları
var _tuslar: Array = []
var _surukle := {"aktif": false, "hucre": -1, "p": Vector2.ZERO}
var _gozcu_sayac := 3.0
var _gozcu_uyari := 0.0
var koz_kullanildi := false
var sim_korsan := false
var talim := false
var savas_suresi := 0.0          # G21: asama "savas"ta geçen süre (yorgunluk/fırtına)
var elle_sayisi := 0              # elle tetiklenen yetenek sayısı (deneme/rapor)                # karada NPC ile dostane düello: rehin/koz yok           # rakip yaşayan dünyadaki bir AI korsan mı (G7)
var rakip_seviye := 1
var oyuncu_gemi: Dictionary = {}  # G6: savaş ekranının altında iki geminin yandan görünüşü (sınıfa göre boy, eşyalar)
var dusman_gemi: Dictionary = {}
var _sol := Vector2(KENAR, UST)
var _sag := Vector2(1280 - KENAR - 8 * HC, UST)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 0
	offset_top = 0
	offset_right = 0
	offset_bottom = 0


## k: korsan/canavar sözlüğü (ad, guc, canavar, tur). kaptan/kadro: oyuncunun kayıtlı mürettebatı (değiştirilir).
func kur(o: Node, k: Dictionary, kaptan: Dictionary, kadro: Array, savas_modu := "bordalama", tohum := -1, baslangic_enerji := 0.0) -> void:
	oyun = o
	mod = savas_modu
	canavar = k.get("canavar", false)
	canavar_tur = str(k.get("tur", ""))
	rakip_ad = str(k.get("ad", "Korsan"))
	rakip_guc = int(k.get("guc", 1))
	if tohum >= 0:
		_rng.seed = tohum
	else:
		_rng.randomize()
	oyuncu = Taraf.new()
	oyuncu.oyuncu = true
	oyuncu.kaptan = kaptan
	oyuncu.kadro = [] if mod == "duello" else kadro.filter(func(u): return Rpg.ayakta(u))
	oyuncu.ekipman = kaptan.get("ekipman", {})
	oyuncu.motor = Motor.new()
	oyuncu.motor.kur(tohum if tohum >= 0 else -1)
	var d := Rpg.dusman_kur(rakip_ad, rakip_guc, _rng, canavar, mod == "duello")
	dusman = Taraf.new()
	dusman.oyuncu = false
	dusman.kaptan = d.kaptan
	dusman.kadro = d.kadro
	dusman.ekipman = {"saldiri": 0.04 * (rakip_guc - 1)}
	talim = k.get("talim", false)
	garnizon = k.get("garnizon", false)
	if k.has("palet"):
		# Karada NPC ile düello (G4/G5): rakip kendi composite görünüşüyle
		dusman.kaptan.gorunus = ""
		dusman.kaptan.palet = str(k.palet)
		dusman.kaptan.ton = 0.0
	sim_korsan = k.has("kaptan") and k.has("gemi") and not canavar
	if sim_korsan:
		# G7: yaşayan dünyadaki AI korsan → O ANKİ gerçek gücüyle (kaptan, kadro, eşya, gemi) savaşılır
		var kp: Dictionary = (k.kaptan as Dictionary).duplicate(true)
		Dukkan.uye_yenile(kp)
		kp.id = "dusman_kaptan"
		kp.ad = rakip_ad
		kp.can = float(kp.can_max)
		kp.durum = "saglam"
		kp.sinif = "kaptan"
		kp.gorunus = "m3_dusman_kaptan"
		kp.palet = "dusman"
		kp.ton = float(k.get("ton", 0.3))
		dusman.kaptan = kp
		dusman.kadro = []
		if mod != "duello":
			for u in k.kadro:
				if Rpg.ayakta(u):
					var c: Dictionary = (u as Dictionary).duplicate(true)
					c.can = maxf(float(c.can), float(c.can_max) * 0.6)
					c.durum = "saglam"
					dusman.kadro.append(c)
		dusman.ekipman = Dukkan.taraf_bonusu(kp, dusman.kadro, k.gemi, mod)
		dusman.kalkan = float(dusman.ekipman.get("kalkan", 0.0))
		rakip_seviye = int(k.get("seviye", 1))
	if o != null and "durum" in o:
		oyuncu_gemi = o.durum.get("gemi", {})
	if sim_korsan:
		dusman_gemi = k.gemi
	elif not canavar:
		dusman_gemi = {"sinif": ["sandal", "slup", "brigantin"][clampi(rakip_guc - 1, 0, 2)], "govde": 1, "yelken": 1, "top_sayi": 2 + 2 * rakip_guc,
			"top_kalite": 1, "esyalar": [], "renk": [0.25, 0.22, 0.22], "bayrak": [0.1, 0.1, 0.1]}
	# G21(d): oyuncunun yedekleri (gemideyken); düşman kadrosu 6'yı aşarsa fazlası yedek
	if mod != "duello" and o != null and o.has_method("yedek_kadro"):
		oyuncu.yedek = o.yedek_kadro()
	if dusman.kadro.size() > Rpg.ON_SAF_MAX:
		dusman.yedek = dusman.kadro.slice(Rpg.ON_SAF_MAX)
		dusman.kadro = dusman.kadro.slice(0, Rpg.ON_SAF_MAX)
	# G20: kaptan güçleri ve AI tayfasının yetenek ağacı (seviyesine göre kendiliğinden)
	dusman.ai = true
	oyuncu.kguc = Yet.kaptan_gucu_sec(oyuncu.kaptan)
	if canavar:
		dusman.kguc = ""
	else:
		var kis := str(k.get("kisilik", "garnizon" if garnizon else ("npc" if k.has("palet") else ("saldirgan" if rakip_guc >= 3 else "varsayilan"))))
		dusman.kguc = Yet.kaptan_gucu_sec(dusman.kaptan, kis)
		var sv := rakip_seviye if sim_korsan else maxi(1, rakip_guc)
		for u in dusman.kadro + dusman.yedek:
			if not u.has("agac"):
				Yet.ai_agac(u, sv, _rng)
		if not dusman.kaptan.has("agac"):
			dusman.kaptan.sinif = "kaptan"
			Yet.ai_agac(dusman.kaptan, sv, _rng)
	oyuncu.kalkan = float(oyuncu.ekipman.get("kalkan", 0.0))   # G3: zırh/gemi zırhı savaşa kalkanla başlar
	guc_farki_kur()
	dusman.motor = Motor.new()
	dusman.motor.kur(tohum + 101 if tohum >= 0 else -1)
	for t in [oyuncu, dusman]:
		t.ofs.resize(Motor.N)
		for i in Motor.N:
			t.ofs[i] = float(i / Motor.S) + 3.0   # açılışta taşlar yukarıdan yağar
		for u in t.kadro + t.yedek:
			u.enerji = 0.0
			u.bekleme = 0.0
			u.tut = 0.0
	oyuncu.kaptan.can = maxf(float(oyuncu.kaptan.can), float(oyuncu.kaptan.can_max) * 0.5)   # kaptan hep ayağa kalkar
	for u in oyuncu.kadro:
		u.enerji = clampf(baslangic_enerji, 0.0, 60.0)   # Top istasyonunun gülleleri savaşa enerji olarak gelir
	dusman.ai_sayac = 0.6   # G2: açılış yağmuru biter bitmez ilk hamle
	asama = "basla"
	_basla_t = 0.0
	_ses("kilic_sakirti", -2.0)
	_kayan_ekle("%s! %s" % ["Kaptan düellosu" if mod == "duello" else ("Canavar saldırıyor" if canavar else "Bordalama"), rakip_ad], Color(1, 0.8, 0.4))


func _ses(ad: String, db := 0.0) -> void:
	var s := get_tree().get_first_node_in_group("ses") if is_inside_tree() else null
	if s != null:
		s.cal(ad, db)


# --- Ana döngü --------------------------------------------------------------------

func _process(delta: float) -> void:
	_zaman += delta
	_yerlesim()
	_efektler(delta)
	if asama == "basla":
		_basla_t += delta
		for t in [oyuncu, dusman]:
			_dusme(t, delta * 1.6)
		if _basla_t > 1.1:
			asama = "savas"
		queue_redraw()
		return
	if asama != "savas":
		queue_redraw()
		return
	savas_suresi += delta
	for t in [oyuncu, dusman]:
		_taraf_isle(t, _rakip(t), delta)
	_ai_isle(delta)
	_gozcu(delta)
	_bitis_kontrol()
	queue_redraw()


func _rakip(t: Taraf) -> Taraf:
	return dusman if t == oyuncu else oyuncu


## Ekran genişliğine göre tahtalar kenarlara yaslanır (telefon 20:9'da orta sütun genişler).
func _yerlesim() -> void:
	var g := size.x if size.x > 100 else 1280.0
	_sol = Vector2(KENAR, UST)
	_sag = Vector2(g - KENAR - 8 * HC, UST)


func _dusme(t: Taraf, delta: float) -> bool:
	var hiz := DUSME_HIZ * (0.45 if t.yavas > 0.0 else 1.0)
	var hareket := false
	for i in Motor.N:
		if t.ofs[i] > 0.0:
			t.ofs[i] = maxf(0.0, t.ofs[i] - hiz * delta * (1.0 + 0.5 * t.ofs[i] / 8.0))
			hareket = true
	return hareket


func _taraf_isle(t: Taraf, r: Taraf, delta: float) -> void:
	t.yavas = maxf(0.0, t.yavas - delta)
	t.motor.murekkep_zaman(delta)
	if t.oyuncu:
		_kac_bekleme = maxf(0.0, _kac_bekleme - delta)
	t.sarsinti = maxf(0.0, t.sarsinti - delta * 3.0)
	if t.zehir > 0.0:
		t.zehir -= delta
		t.kaptan.can = maxf(0.0, float(t.kaptan.can) - 2.5 * delta)
	for k in t.kilit_parilti.keys():
		t.kilit_parilti[k] += delta
		if t.kilit_parilti[k] > 0.6:
			t.kilit_parilti.erase(k)
	var dusuyor := _dusme(t, delta)
	# G20: süreli yetenek etkileri
	t.siper_sure = maxf(0.0, t.siper_sure - delta)
	if t.siper_sure <= 0.0:
		t.siper = 0
	t.manevra = maxf(0.0, t.manevra - delta)
	t.emir = maxf(0.0, t.emir - delta)
	t.ai_durum_t -= delta
	# Kaptanın özel gücü: kendi barı zamanla (ve sarıyla) dolar; oyuncu büyük düğmeye dokunur, AI koşulunu bekler
	if t.kguc != "":
		if t.kbekleme > 0.0:
			t.kbekleme -= delta
		else:
			var sarj: Dictionary = Yet.veri().get("kaptan_sarj", {})
			t.kenerji = minf(100.0, t.kenerji + float(sarj.get("saniye", 2.6)) * (1.0 + float(Yet.agac_bonusu(t.kaptan).get("kaptan_sarj", 0.0))) * delta)
		if t.kenerji >= 100.0 and t.ai:
			t.ktut += delta
			var kd := _ai_durum(t, r)
			kd.tut = t.ktut
			if Yet.ai_kaptan_kullan(t.kguc, kd):
				kaptan_gucu_kullan(t)
	# Mürettebat: enerji (bekleme süresinde dolmaz), aktif yetenek, baygın ölüm sayacı
	for u in t.kadro:
		if not Rpg.ayakta(u):
			continue
		if float(u.get("bekleme", 0.0)) > 0.0:
			u.bekleme = maxf(0.0, float(u.bekleme) - delta)
			continue
		u.enerji = minf(100.0, float(u.get("enerji", 0.0)) + float(Rpg.stat(u, "hiz")) / 10.0 * delta)
		if u.enerji >= 100.0:
			if not t.ai:
				# Aşama B: oyuncu yeteneği kartına/ikonuna dokunarak ELLE tetikler (+%20); dokunmazsa ELLE_SURE sonra kendiliğinden
				u.hazir_t = float(u.get("hazir_t", 0.0)) + delta
				if u.hazir_t >= ELLE_SURE:
					yetenek_kullan(t, u, false)
			else:
				# G20: AI yeteneği boşa harcamaz — koşulu oluşunca (ya da tutma süresi dolunca) kullanır
				u.tut = float(u.get("tut", 0.0)) + delta
				var d := _ai_durum(t, r)
				d.tut = u.tut
				if Yet.ai_kullan(str(u.sinif), d):
					if Yet.ai_kosul(str(u.sinif), d):
						t.kosullu += 1
					else:
						t.kosulsuz += 1
					yetenek_kullan(t, u, false)
	for u in Rpg.baygin_isle(t.kadro, delta):
		_olum(t, u)
	match t.asama:
		"takas":
			t.t += delta / TAKAS_SURE
			if t.t >= 1.0:
				t.asama = "coz"
				t.t = KADEME_ARA
		"geri":
			t.t += delta / (TAKAS_SURE * 1.6)
			if t.t >= 1.0:
				t.asama = "bekle"
		"coz":
			t.t += delta
			var ara := KADEME_ARA * (2.5 if t.yavas > 0.0 else 1.0)
			if not dusuyor and t.t >= ara:
				t.t = 0.0
				var olay = t.motor.adim()
				if olay == null:
					t.asama = "bekle"
					t.motor.kademe = 0
					if t.motor.olasi_hamleler().is_empty():
						t.motor.karistir()
						for i in Motor.N:
							t.ofs[i] = 0.6
						_kayan_ekle("Dalga tahtayı karıştırdı!" if t.oyuncu else "Düşman tahtası karıştı", SOLUK)
				else:
					_olay_isle(t, r, olay)
		"bekle":
			if t.yeniden_coz:
				# G20: tahta dışarıdan değişti (Gülle Yağmuru): yeni dolan taşların eşleşmeleri çözülsün
				t.yeniden_coz = false
				t.asama = "coz"
				t.t = 0.0
				t.motor.kademe = 0
				return
			if t.oyuncu and not t.ai:
				t.bos += delta
				if t.bos > 5.0 and t.ipucu.is_empty():
					var h: Array = t.motor.olasi_hamleler()
					if not h.is_empty():
						h.sort_custom(func(x, y): return x.puan > y.puan)
						t.ipucu = [h[0].a, h[0].b]


## Takas başlatır (oyuncu dokunuşu ya da AI).
func takas_dene(t: Taraf, a: int, b: int) -> bool:
	if asama != "savas" or t.asama != "bekle":
		return false
	t.secili = -1
	t.ipucu = []
	t.bos = 0.0
	t.ta = a
	t.tb = b
	t.t = 0.0
	if t.motor.takas(a, b):
		t.asama = "takas"
		t.hamle += 1
		_ses("tas", -10.0)
		return true
	t.asama = "geri"
	if t.oyuncu:
		_ses("hata", -12.0)
	return false


# --- Taş etkileri ---------------------------------------------------------------------

func _olay_isle(t: Taraf, r: Taraf, olay: Dictionary) -> void:
	var k: int = olay.kademe
	t.kademe_max = maxi(t.kademe_max, k)
	var say: Array = olay.sayim
	var c := t.carpan()
	var buyuk: bool = k >= 3 or not olay.patlayan.is_empty() or olay.pusula
	var rb := _renk_bonusu(t)   # G3: eşya/gemi renk bonusları + G20 sınıf pasifleri ve yetenek ağacı
	var koken := _tahta(t)
	# Görsel: patlayan taşlar solar, parçacıklar saçılır, düşme ofsetleri
	for h in olay.hucreler:
		var i: int = h[0]
		var m := koken + (Vector2(i % 8, i / 8) + Vector2(0.5, 0.5)) * HC
		t.solan.append({"p": m, "r": h[1], "o": h[2], "yas": 0.0})
		if _parcaciklar.size() < 140:
			_parcacik(m, int(h[1]), 3 if olay.hucreler.size() < 12 else 1)
	for i in Motor.N:
		t.ofs[i] = maxf(t.ofs[i], olay.dusme[i])
	for o in olay.olusan:
		t.ozel_sayisi += 1
		var m := koken + (Vector2(o[0] % 8, o[0] / 8) + Vector2(0.5, 0.5)) * HC
		var ad: String = ["", "ÇİZGİLİ!", "ÇİZGİLİ!", "FIÇI!", "PUSULA!"][o[1]]
		_patlama(m, ad, Color(1, 0.85, 0.3) if o[1] < 4 else Color(0.5, 1, 0.6), 0.75)
	for p in olay.patlayan:
		var m := koken + (Vector2(p[0] % 8, p[0] / 8) + Vector2(0.5, 0.5)) * HC
		_patlama(m, ["", "VUŞŞ!", "VUŞŞ!", "BUUM!", "BADABUM!"][p[1]], Color(1, 0.55, 0.2))
		_ses("top_gurleme" if p[1] == Motor.OZ_VARIL else "pusula", -4.0)
	if olay.pusula:
		_ses("pusula", -2.0)
	if k >= 2:
		var orta := koken + Vector2(4, 4) * HC
		_patlama(orta + Vector2(_rng.randf_range(-80, 80), _rng.randf_range(-60, 40)), KOMBO_SOZU[mini(k, KOMBO_SOZU.size() - 1)], Color(1, 0.78, 0.2), 0.85 + 0.05 * k)
	var s := get_tree().get_first_node_in_group("ses") if is_inside_tree() else null
	if s != null and s.has_method("kombo_cal"):
		s.kombo_cal(k)
	# KIRMIZI: hasar + zırh kırma
	if say[Motor.KIRMIZI] > 0:
		var n: int = say[Motor.KIRMIZI]
		var kr := 1.0 + Rpg.KRITIK_PAY * minf(1.0, t.kritik)
		var krit := t.kritik > 0.05
		t.kritik = 0.0
		var hasar := Rpg.kirmizi_hasar(n, c.A, k, kr) * (1.0 + float(rb.get("kirmizi", 0.0)))
		if say[Motor.SARI] > 0 and Rpg.sinif_ayakta(t.kadro, "topcu"):
			hasar *= 1.25
		r.kalkan = maxf(0.0, r.kalkan - n * 2.0)
		_vur(t, r, hasar, buyuk, "KRİTİK " if krit else "")
		_ses("top_gurleme", -6.0)
		_ses("tahta_parca", -8.0)
	# MAVİ: kalkan + rakibi yavaşlat
	if say[Motor.MAVI] > 0:
		var n: int = say[Motor.MAVI]
		var kd := Rpg.kalkan_degeri(n, c.D) * (1.0 + float(rb.get("mavi", 0.0)))
		t.kalkan = minf(Rpg.KALKAN_MAX, t.kalkan + kd)
		_sayi(_portre(t) + Vector2(0, 40), "+%d kalkan" % int(kd), Color(0.5, 0.75, 1))
		if n >= 4:
			r.yavas = 4.0
			_kayan_ekle("Mavi dalga: %s yavaşladı!" % ("düşman" if t.oyuncu else "tahtan"), Color(0.5, 0.75, 1))
		_ses("kalkan_darbe", -5.0)
	# YEŞİL: kaptan ve yaralılar iyileşir, zehir silinir
	if say[Motor.YESIL] > 0:
		var n: int = say[Motor.YESIL]
		var iy := Rpg.iyilesme(n, c.C) * (1.0 + float(rb.get("yesil", 0.0)))
		t.kaptan.can = minf(float(t.kaptan.can_max), float(t.kaptan.can) + iy)
		_sayi(_portre(t) + Vector2(0, 10), "+%d" % int(iy), Color(0.45, 1, 0.5))
		var kaldirildi := false
		for u in t.kadro:
			if u.durum == "baygin" and not kaldirildi:
				Rpg.tedavi(u, 0.0)
				kaldirildi = true
				_kayan_ekle("%s ayağa kalktı!" % u.ad, Color(0.45, 1, 0.5))
			elif u.durum == "yarali" or (u.durum == "saglam" and float(u.can) < float(u.can_max)):
				Rpg.tedavi(u, n * 1.5 * c.C)
		if t.zehir > 0.0:
			t.zehir = 0.0
			_kayan_ekle("Zehir temizlendi", Color(0.45, 1, 0.5))
		_ses("iksir", -6.0)
	# SARI: enerji + kritik yükü
	if say[Motor.SARI] > 0:
		var n: int = say[Motor.SARI]
		var sb := 1.0 + float(rb.get("sari", 0.0))
		for u in t.kadro:
			if Rpg.ayakta(u) and float(u.get("bekleme", 0.0)) <= 0.0:
				u.enerji = minf(100.0, float(u.get("enerji", 0.0)) + Rpg.enerji_degeri(n, c.H) * sb)
		if t.kguc != "" and t.kbekleme <= 0.0:
			t.kenerji = minf(100.0, t.kenerji + n * float(Yet.veri().get("kaptan_sarj", {}).get("sari_tas", 2.5)))
		t.kritik = minf(1.0, t.kritik + n * 0.05 * sb)
		_ses("enerji", -9.0)
	# MOR: sabotaj — rakip tahtada kilit, büyük morda mürekkep sisi
	if say[Motor.MOR] > 0:
		var n: int = say[Motor.MOR]
		t.sabotaj += n * (1.0 + float(rb.get("mor", 0.0))) + (1 if Rpg.sinif_ayakta(t.kadro, "casus") else 0)
		var kilit := 0
		while t.sabotaj >= 3.0:
			t.sabotaj -= 3.0
			kilit += 1
		if kilit > 0:
			for i in r.motor.kilitle(kilit):
				r.kilit_parilti[i] = 0.0
			_ses("sabotaj", -6.0)
		# G8: büyük mor (5+) rakibin birkaç taşını mürekkepler — renk "?" olur, tahta HİÇ kararmaz
		if n >= 5:
			var adet := 3 + (1 if n >= 7 else 0) + (1 if Rpg.sinif_ayakta(t.kadro, "casus") else 0)
			r.motor.murekkeple(adet)
			_kayan_ekle("Mürekkep! %s" % ("Düşmanın %d taşı lekelendi" % adet if t.oyuncu else "%d taşın lekelendi — yanında eşleştir!" % adet), Color(0.8, 0.55, 1))


## Saldırı: kaçınma → kalkan → kılıç ustası payı → kaptan; büyük vuruşta ön safa alan hasarı.
func _vur(t: Taraf, r: Taraf, hasar: float, buyuk: bool, onek := "") -> void:
	if hasar <= 0.0:
		return
	if r.kalkan > 0.0 and Rpg.sinif_ayakta(r.kadro, "dumenci") and _rng.randf() < 0.15:
		_sayi(_portre(r), "KAÇINDI!", Color(0.6, 0.85, 1))
		_ses("kacinma", -4.0)
		return
	# G20: Siper vuruşu tamamen bloklar; Manevra gelen hasarı azaltır
	if r.siper > 0:
		r.siper -= 1
		r.yetenek_say["_blok"] = int(r.yetenek_say.get("_blok", 0)) + 1
		_sayi(_portre(r), "SİPER! (%d)" % int(round(hasar)), Color(0.6, 0.8, 1))
		_ses("kalkan_darbe", -3.0)
		return
	if r.manevra > 0.0:
		hasar *= 1.0 - r.manevra_oran
	hasar *= Rpg.yorgunluk(savas_suresi) * t.guc_carpan   # G21: uzayan savaşta fırtına; güç farkı
	t.hasar_toplam += hasar
	t.en_buyuk = maxf(t.en_buyuk, hasar)
	var kalan := hasar
	if r.kalkan > 0.0:
		var em := minf(r.kalkan, kalan)
		r.kalkan -= em
		kalan -= em
	if kalan > 0.0:
		for u in r.kadro:
			if u.sinif == "kilic_ustasi" and Rpg.ayakta(u):
				var pay := kalan * Rpg.KILIC_USTASI_PAYI
				kalan -= pay
				_uye_hasar(r, u, pay, false)
				break
		r.kaptan.can = maxf(0.0, float(r.kaptan.can) - kalan)
		if canavar and not t.oyuncu and kalan > 6.0:
			r.zehir = 4.0
	r.sarsinti = minf(1.0, r.sarsinti + (0.6 if buyuk else 0.25))
	_sayi(_portre(r), "%s-%d" % [onek, int(round(hasar))], Color(1, 0.4, 0.3) if onek == "" else Color(1, 0.85, 0.2))
	if buyuk:
		var on := Rpg.on_saf(r.kadro)
		var bayginlar: Array = r.kadro.filter(func(u): return u.durum == "baygin")
		var hedef: Dictionary = {}
		if not bayginlar.is_empty() and _rng.randf() < 0.3:
			hedef = bayginlar[_rng.randi_range(0, bayginlar.size() - 1)]
		elif not on.is_empty():
			hedef = on[_rng.randi_range(0, on.size() - 1)]
		if not hedef.is_empty():
			_uye_hasar(r, hedef, hasar * Rpg.ALAN_PAYI, true)


func _uye_hasar(r: Taraf, u: Dictionary, miktar: float, alan: bool) -> void:
	var s := Rpg.hasar_al(u, miktar, alan)
	r.anim[u.id] = ["hit", _zaman]
	if s == "baygin":
		r.anim[u.id] = ["death", _zaman]
		_kayan_ekle("%s bayıldı! (%s)" % [u.ad, "yeşille kaldır" if r.oyuncu else "rehin alınabilir"], Color(1, 0.6, 0.3))
		_ses("bayilma", -3.0)
		if not r.oyuncu:
			r.moral -= 15.0
		_yedek_cagir(r)
	elif s == "olu":
		_olum(r, u)


func _olum(r: Taraf, u: Dictionary) -> void:
	r.anim[u.id] = ["death", _zaman]
	_kayan_ekle("%s öldü!" % u.ad, Color(1, 0.35, 0.3))
	_ses("bayilma", -6.0)
	if not r.oyuncu:
		r.moral -= 20.0
	_yedek_cagir(r)


## G21(c): iki tarafın savaş gücünden hasar çarpanları (güçlü zayıfı hızlı yener, güçlü düşman hâlâ tehlikeli).
func guc_farki_kur() -> void:
	var go := Rpg.savas_gucu(oyuncu.kaptan, oyuncu.kadro, oyuncu.ekipman, oyuncu.yedek)
	var gd := Rpg.savas_gucu(dusman.kaptan, dusman.kadro, dusman.ekipman, dusman.yedek)
	oyuncu.guc_carpan = Rpg.guc_farki_carpani(go, gd)
	dusman.guc_carpan = Rpg.guc_farki_carpani(gd, go)


## G21(d): ön saftan biri düşünce yedekteki ilk ayaktaki tayfa öne çıkar (ön saf en çok ON_SAF_MAX, panel en çok 10 satır).
func _yedek_cagir(r: Taraf) -> void:
	if r.yedek.is_empty() or r.kadro.size() >= 10:
		return
	var ayakta := r.kadro.filter(func(v): return Rpg.ayakta(v)).size()
	if ayakta >= Rpg.ON_SAF_MAX:
		return
	var u: Dictionary = r.yedek.pop_front()
	if not Rpg.ayakta(u):
		return
	u.enerji = 0.0
	u.bekleme = 0.0
	u.tut = 0.0
	r.kadro.append(u)
	r.yedekten += 1
	_kayan_ekle("%s yedekten öne çıktı!" % u.ad, Color(0.9, 0.85, 0.5) if r.oyuncu else Color(1, 0.6, 0.55))


## Ekipman/gemi renk bonusu + G20 sınıf pasifleri ve yetenek ağacı (renk başına).
func _renk_bonusu(t: Taraf) -> Dictionary:
	var rb: Dictionary = (t.ekipman.get("renk", {}) as Dictionary).duplicate()
	var yb := Yet.taraf_renk_bonusu(t.kaptan, t.kadro if mod != "duello" else [])
	for k in yb:
		rb[k] = float(rb.get(k, 0.0)) + float(yb[k])
	return rb


## AI'nin yetenek kararı için durum özeti (0,4 sn önbellekli; rakip tahtayı taramak pahalı).
func _ai_durum(t: Taraf, r: Taraf) -> Dictionary:
	if t.ai_durum_t > 0.0 and not t.ai_durum.is_empty():
		return t.ai_durum
	t.ai_durum_t = 0.4
	var hazir := 0
	var ayakta := 0
	var baygin := 0
	for u in t.kadro:
		if Rpg.ayakta(u):
			ayakta += 1
			if float(u.get("enerji", 0.0)) >= 100.0:
				hazir += 1
		elif u.durum == "baygin":
			baygin += 1
	t.ai_durum = {"baygin": baygin, "ayakta": ayakta, "hazir_uye": hazir, "can_oran": t.can_oran(), "kendi_kalkan": t.kalkan,
		"rakip_kalkan": r.kalkan, "rakip_kritik": r.kritik, "rakip_tehdit": r.asama == "bekle" and AI.ozel_tehdit(r.motor)}
	return t.ai_durum


## Hazır yeteneği kullan (Aşama B + G20). elle: oyuncu kartına/ikonuna dokundu → ×1,2 güç. Kullanınca bekleme başlar.
func yetenek_kullan(t: Taraf, u: Dictionary, elle := true) -> bool:
	if asama != "savas" or not Rpg.ayakta(u) or float(u.get("enerji", 0.0)) < 100.0 or float(u.get("bekleme", 0.0)) > 0.0:
		return false
	var a := Yet.uye_aktif(u)
	u.enerji = 0.0
	u.hazir_t = 0.0
	u.tut = 0.0
	u.bekleme = float(a.bekleme)
	var c := t.carpan()
	var guc := float(a.guc)
	if elle:
		guc *= ELLE_BONUS
		elle_sayisi += 1
	_aktif(t, _rakip(t), u, c, a, guc, elle)
	return true


## G20 aktif yetenekler (veri/yetenekler.json aktif). guc: ağaç + elle çarpanı.
func _aktif(t: Taraf, r: Taraf, u: Dictionary, c: Dictionary, a: Dictionary, guc: float, elle := false) -> void:
	t.anim[u.id] = ["attack", _zaman]
	var id := str(a.get("id", "bagiris"))
	t.yetenek_say[id] = int(t.yetenek_say.get(id, 0)) + 1
	match id:
		"gulle_yagmuru":
			var n := int(a.get("tas", 6)) + int(a.get("ek_tas", 0))
			var olay: Dictionary = r.motor.rastgele_patlat(n)
			var koken := _tahta(r)
			for h in olay.hucreler:
				var i: int = h[0]
				var m := koken + (Vector2(i % 8, i / 8) + Vector2(0.5, 0.5)) * HC
				r.solan.append({"p": m, "r": h[1], "o": h[2], "yas": 0.0})
				if _parcaciklar.size() < 140:
					_parcacik(m, Motor.KIRMIZI, 2)
			for i in Motor.N:
				r.ofs[i] = maxf(r.ofs[i], olay.dusme[i])
			r.yeniden_coz = true
			r.ipucu = []
			_patlama(koken + Vector2(4, 3) * HC, "BUUM!", Color(1, 0.5, 0.2), 1.1)
			_vur(t, r, (olay.hucreler as Array).size() * float(a.get("hasar_tas", 3.0)) * float(c.A) * guc, true, "GÜLLE ")
			_ses("top_gurleme", -2.0)
		"acil_mudahale":
			var kalkan_say := 0
			for v in t.kadro:
				if v.durum == "baygin":
					Rpg.tedavi(v, 0.0)
					v.can = minf(float(v.can_max), float(v.can_max) * float(a.get("kaldir_can", 0.4)) * guc)
					kalkan_say += 1
			if kalkan_say > 0:
				_kayan_ekle("%d kişi ayağa kalktı!" % kalkan_say, Color(0.45, 1, 0.5))
			else:
				var iy := float(a.get("kaptan_iyi", 18.0)) * float(c.C) * guc
				t.kaptan.can = minf(float(t.kaptan.can_max), float(t.kaptan.can) + iy)
				for v in t.kadro:
					if Rpg.ayakta(v):
						Rpg.tedavi(v, float(a.get("kadro_iyi", 10.0)) * float(c.C) * guc)
				_sayi(_portre(t) + Vector2(0, 10), "+%d" % int(iy), Color(0.45, 1, 0.5))
			t.zehir = 0.0
			_ses("iksir", -4.0)
		"sabotaj":
			for i in r.motor.kilitle(int(a.get("kilit", 3)) + int(a.get("ek_tas", 0))):
				r.kilit_parilti[i] = 0.0
			if int(a.get("murekkep", 0)) > 0:
				r.motor.murekkeple(int(a.get("murekkep", 0)))
			_ses("sabotaj", -4.0)
		"siper":
			t.siper = maxi(t.siper, int(a.get("blok", 1)))
			t.siper_sure = float(a.get("sure", 12.0)) * (1.0 + (guc - 1.0))
			_vur(t, r, float(a.get("karsi_hasar", 6.0)) * float(c.A) * guc, false)
			_ses("kilic_sakirti", -3.0)
		"manevra":
			t.manevra = float(a.get("sure", 6.0))
			t.manevra_oran = minf(0.45, float(a.get("azalt", 0.3)) * guc)
			t.kalkan = minf(Rpg.KALKAN_MAX, t.kalkan + float(a.get("kalkan", 6.0)) * float(c.D) * guc)
			_ses("kalkan_darbe", -4.0)
		_:
			t.kalkan = minf(Rpg.KALKAN_MAX, t.kalkan + float(a.get("kalkan", 10.0)) * guc)
			for v in t.kadro:
				if v != u and Rpg.ayakta(v) and float(v.get("bekleme", 0.0)) <= 0.0:
					v.enerji = minf(100.0, float(v.get("enerji", 0.0)) + float(a.get("enerji", 15.0)))
	_kayan_ekle("%s%s: %s!" % ["Elle — " if elle else "", u.ad, str(a.get("ad", id))], Color(1, 0.9, 0.5) if t.oyuncu else Color(1, 0.6, 0.55))


## G20: kaptanın özel gücü (büyük düğme). Bar dolu olmalı; sonra kısa bekleme.
func kaptan_gucu_kullan(t: Taraf) -> bool:
	if asama != "savas" or t.kguc == "" or t.kenerji < 100.0 or t.kbekleme > 0.0:
		return false
	var kg := Yet.kaptan_gucu(t.kguc)
	if kg.is_empty():
		return false
	t.kenerji = 0.0
	t.ktut = 0.0
	t.kbekleme = float(Yet.veri().get("kaptan_sarj", {}).get("bekleme", 6.0))
	t.yetenek_say[t.kguc] = int(t.yetenek_say.get(t.kguc, 0)) + 1
	t.anim["kaptan"] = ["attack", _zaman]
	var r := _rakip(t)
	var c := t.carpan()
	var guc := 1.0 + float(Yet.agac_bonusu(t.kaptan).get("aktif", 0.0))
	match t.kguc:
		"kaptan_emri":
			t.emir = float(kg.get("sure", 8.0))
			for v in t.kadro:
				if Rpg.ayakta(v) and float(v.get("bekleme", 0.0)) <= 0.0:
					v.enerji = minf(100.0, float(v.get("enerji", 0.0)) + float(kg.get("enerji", 25.0)) * guc)
		"korsan_ofkesi":
			_vur(t, r, float(kg.get("hasar", 16.0)) * float(c.A) * guc, true, "ÖFKE ")
			t.kritik = minf(1.0, float(kg.get("kritik", 1.0)))
		"demir_irade":
			t.kalkan = minf(Rpg.KALKAN_MAX, t.kalkan + float(kg.get("kalkan", 24.0)) * float(c.D) * guc)
			t.siper = maxi(t.siper, int(kg.get("blok", 1)))
			t.siper_sure = 12.0
		"sifali_el":
			t.kaptan.can = minf(float(t.kaptan.can_max), float(t.kaptan.can) + float(t.kaptan.can_max) * float(kg.get("iyi_oran", 0.18)) * guc)
			for v in t.kadro:
				if v.durum == "baygin":
					Rpg.tedavi(v, 0.0)
			t.zehir = 0.0
	var m := _portre(t) + Vector2(0, 160)
	_patlama(m, str(kg.get("ad", t.kguc)).to_upper(), Color(1, 0.85, 0.3), 0.9)
	_kayan_ekle("%s: %s!" % ["Kaptan" if t.oyuncu else str(t.kaptan.ad), str(kg.get("ad", ""))], Color(1, 0.85, 0.3) if t.oyuncu else Color(1, 0.6, 0.55))
	_ses("zafer", -10.0)
	return true



# --- Düşman AI ve gözcü ---------------------------------------------------------------

func _apm() -> float:
	var koz := 0.15 if koz_kullanildi else 0.0
	return Rpg.apm(dusman.kadro, koz) * (1.0 if mod != "duello" else 1.1)


func _ai_isle(delta: float) -> void:
	_ai_taraf(dusman, oyuncu, delta, _apm(), Rpg.zorluk == "kolay")
	if oyuncu.ai:
		# G21 denge simülasyonu: oyuncu tarafını da AI oynar (aynı kurallar, kendi stratejisiyle)
		_ai_taraf(oyuncu, dusman, delta, Rpg.apm(oyuncu.kadro, 0.0) * (1.0 if mod != "duello" else 1.1), false)


func _ai_taraf(d: Taraf, r: Taraf, delta: float, apm: float, kolay: bool) -> void:
	d.ai_sayac -= delta   # G2: kademe çözülürken de düşünür
	if d.asama != "bekle" or d.ai_sayac > 0.0 or d.yeniden_coz:
		return
	var gizli: Dictionary = d.motor.murekkepli_hucreler()   # G8: mürekkepli taşın rengini AI de bilmez
	var durum := {"can_oran": d.can_oran(), "kalkan": d.kalkan, "rakip_kalkan": r.kalkan,
		"rakip_tehdit": r.asama == "bekle" and AI.ozel_tehdit(r.motor),   # Aşama B: AI rakip tahtayı okur
		"casus": Rpg.sinif_ayakta(d.kadro, "casus"), "kolay": kolay, "strateji": d.strateji}
	var h := AI.hamle_sec(d.motor, durum, _rng, gizli)
	if h.is_empty():
		d.motor.karistir()
	else:
		takas_dene(d, h.a, h.b)
	d.ai_sayac = AI.bekleme(apm, _rng, d.yavas > 0.0, d.motor.murekkepli_sayisi() >= 3, kolay)


## Dümenci/Gözcü: düşman özel taş kurabilecek durumdaysa uyarır.
func _gozcu(delta: float) -> void:
	_gozcu_uyari = maxf(0.0, _gozcu_uyari - delta)
	if not Rpg.sinif_ayakta(oyuncu.kadro, "dumenci"):
		return
	_gozcu_sayac -= delta
	if _gozcu_sayac > 0.0:
		return
	_gozcu_sayac = 2.0
	if _gozcu_uyari <= 0.0 and dusman.asama == "bekle" and AI.ozel_tehdit(dusman.motor):
		_gozcu_uyari = 6.0
		_kayan_ekle("Gözcü: düşman özel taş kuruyor! Kalkan kaldır!", Color(0.6, 0.85, 1))


## Koz: ambardaki rehini güvertede göster — düşman morali ve hamle hızı düşer (tek sefer).
func koz_goster() -> bool:
	if koz_kullanildi or oyun == null or canavar or talim:
		return false
	var rehineler: Array = oyun.durum.get("rehineler", [])
	if rehineler.is_empty():
		return false
	koz_kullanildi = true
	var kaptan_var := rehineler.any(func(x): return x.get("kaptan_mi", false))
	dusman.moral -= 30.0 if kaptan_var else 15.0
	_kayan_ekle("Rehin güvertede! Düşmanın morali bozuldu", Color(1, 0.8, 0.4))
	_ses("rehin", -3.0)
	return true


# --- Bitiş ------------------------------------------------------------------------

func _bitis_kontrol() -> void:
	if float(oyuncu.kaptan.can) <= 0.0:
		_bitir("yenilgi")
	elif float(dusman.kaptan.can) <= 0.0:
		dusman.kaptan.durum = "baygin"
		_bitir("zafer")
	elif dusman.moral <= 15.0 and not canavar:
		teslim = true
		_kayan_ekle("%s teslim oldu!" % rakip_ad, Color(1, 0.85, 0.3))
		_bitir("zafer")


## Oyuncu tarafının kaptanı oyuncunun kendisi mi? (her zaman evet; talimde de kaptan oyuncudur)
func talim_npc_kaptan() -> bool:
	return false


## G9: savaştan kaçış hız farkına bağlı şanstır (oyun.kacis_sansi). Başarısızsa savaş sürer, 6 sn yeniden denenemez.
var kacis_sansi := 1.0
var _kac_bekleme := 0.0


func kac() -> void:
	if asama != "savas" and asama != "basla":
		return
	if _kac_bekleme > 0.0:
		return
	if _rng.randf() < kacis_sansi:
		_bitir("kacis")
	else:
		_kac_bekleme = 6.0
		_kayan_ekle("Kaçamadın! (şans %%%d) Düşman yolunu kesti" % int(round(kacis_sansi * 100.0)), Color(1, 0.55, 0.4))
		_ses("kalkan", -6.0)


func _bitir(s: String) -> void:
	if asama == "son":
		return
	asama = "son"
	sonuc = s
	var olen := Rpg.savas_sonu_bayginlar(oyuncu.kadro)
	for u in oyuncu.kadro:
		if u.durum == "olu" and not olen.has(str(u.ad)):
			olen.append(str(u.ad))
	var rehineler: Array = []
	if s == "zafer" and not canavar and not talim:
		var ambar := int(oyun.ambar_kapasitesi()) if oyun != null and oyun.has_method("ambar_kapasitesi") else int(Rpg.gemi_bilgisi().get("ambar", 4))
		var dolu := 0
		if oyun != null:
			dolu = (oyun.durum.get("rehineler", []) as Array).size()
		var casus := Rpg.sinif_ayakta(oyuncu.kadro, "casus")
		var adaylar: Array = []
		for u in dusman.kadro:
			if u.durum == "baygin" or (teslim and Rpg.ayakta(u)):
				adaylar.append([u, false])
		if dusman.kaptan.durum == "baygin" or teslim:
			adaylar.append([dusman.kaptan, true])
		for a in adaylar:
			if dolu + rehineler.size() >= ambar:
				break
			if _rng.randf() < Rpg.rehin_sansi(a[1], casus, teslim):
				rehineler.append(Rpg.rehin_kaydi(a[0], rakip_ad, rakip_guc, a[1]))
		if not rehineler.is_empty():
			_ses("rehin", -2.0)
	var guc := rakip_guc
	var brut := 0
	if s == "zafer":
		brut = ganimet_hesapla(guc, canavar, oyuncu.kademe_max, oyuncu.ozel_sayisi)
	rapor = {
		"sonuc": s, "mod": mod, "teslim": teslim, "ganimet": brut, "rehineler": rehineler, "olenler": olen,
		"kombo": oyuncu.kademe_max, "ozel": oyuncu.ozel_sayisi, "hasar": int(oyuncu.hasar_toplam), "hamle": oyuncu.hamle,
		"alinan": int(dusman.hasar_toplam), "dusman_hamle": dusman.hamle, "sure": int(_zaman),
		"yetenek": oyuncu.yetenek_say.duplicate(), "dusman_yetenek": dusman.yetenek_say.duplicate(), "yedekten": oyuncu.yedekten,
	}
	# G20: deneyim → seviye → yetenek puanı (savaşa katılan kaptan + ön saf tam, yedekler yarım)
	var xp := Yet.savas_deneyimi(s, rakip_guc)
	var atlayan: Array = []
	var katilan: Array = [oyuncu.kaptan] + oyuncu.kadro
	for u in katilan + oyuncu.yedek:
		if str(u.get("durum", "")) == "olu":
			continue
		if Yet.deneyim_ekle(u, xp if katilan.has(u) else xp / 2) > 0:
			atlayan.append("Kaptan" if u == oyuncu.kaptan else str(u.ad))
	rapor.deneyim = xp
	rapor.seviye_atlayan = atlayan
	_ses("zafer" if s == "zafer" else ("yenilgi" if s == "yenilgi" else "kacinma"), -2.0)


## G11: zafer ganimeti ekonomi tablosundan (veri/ekonomi.json savas).
static func ganimet_hesapla(guc: int, canavar_mi: bool, kombo: int, ozel: int) -> int:
	var e: Dictionary = Rpg.veri("ekonomi").get("savas", {})
	var taban := float(e.get("canavar_taban" if canavar_mi else "taban", 120 if canavar_mi else 80))
	var gb := float(e.get("canavar_guc_basina" if canavar_mi else "guc_basina", 50 if canavar_mi else 40))
	return int(taban + gb * guc + float(e.get("kombo_basina", 5)) * kombo + float(e.get("ozel_basina", 3)) * ozel)


func devam() -> void:
	if asama == "son":
		bitti.emit(sonuc, rapor)


# --- Girdi (fare ve dokunmatik: dokunuş fareye çevrilir) -------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			var tus := _tus_bul(event.position)
			if tus != "":
				_tus_bas(tus)
				return
			var i := _hucre(event.position)
			if i >= 0:
				_surukle = {"aktif": true, "hucre": i, "p": event.position}
				_dokun(i)
		else:
			_surukle.aktif = false
	elif event is InputEventMouseMotion and _surukle.aktif:
		var d: Vector2 = event.position - _surukle.p
		if d.length() > HC * 0.45:
			var i: int = _surukle.hucre
			var yon := Vector2i(signi(int(d.x)), 0) if absf(d.x) > absf(d.y) else Vector2i(0, signi(int(d.y)))
			var nx := i % 8 + yon.x
			var ny := i / 8 + yon.y
			_surukle.aktif = false
			if nx >= 0 and ny >= 0 and nx < 8 and ny < 8:
				takas_dene(oyuncu, i, ny * 8 + nx)


func _dokun(i: int) -> void:
	if asama != "savas" or oyuncu.asama != "bekle":
		return
	var s := oyuncu.secili
	if s >= 0 and Motor.komsu_mu(s, i):
		takas_dene(oyuncu, s, i)
		_surukle.aktif = false
	elif s == i:
		oyuncu.secili = -1
	else:
		oyuncu.secili = i
		_ses("tik", -14.0)


func _hucre(p: Vector2) -> int:
	var q := (p - _sol) / HC
	if q.x < 0 or q.y < 0 or q.x >= 8 or q.y >= 8:
		return -1
	return int(q.y) * 8 + int(q.x)


func _tus_bul(p: Vector2) -> String:
	for t in _tuslar:
		if (t[0] as Rect2).has_point(p):
			return t[1]
	return ""


func _tus_bas(ad: String) -> void:
	_ses("tik", -6.0)
	if ad.begins_with("yetenek:"):
		var i := int(ad.substr(8))
		if i >= 0 and i < oyuncu.kadro.size():
			yetenek_kullan(oyuncu, oyuncu.kadro[i], true)
		return
	match ad:
		"kaptan_guc":
			kaptan_gucu_kullan(oyuncu)
		"agac":
			agac_ac()
		"kac":
			kac()
		"koz":
			koz_goster()
		"devam":
			devam()


# --- Efektler -------------------------------------------------------------------

func _parcacik(m: Vector2, r: int, adet: int) -> void:
	var kod: String = ["Yellow", "Blue", "White", "Yellow", "White"][r] if r >= 0 and r < 5 else "Yellow"
	for k in adet:
		_parcaciklar.append({"doku": V.doku("parcacik/particle%s_%d.png" % [kod, _rng.randi_range(1, 7)]), "p": m,
			"h": Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(80, 260) + Vector2(0, -140), "yas": 0.0,
			"omur": _rng.randf_range(0.35, 0.6), "boy": _rng.randf_range(0.07, 0.13), "renk": Cizim.renk(r)})


func _patlama(p: Vector2, metin: String, renk: Color, olcek := 1.0) -> void:
	# G8: aynı anda en çok 3 patlama yazısı (üst üste binip tahtanın ortasını karartmasın)
	while _patlamalar.size() > 2:
		_patlamalar.pop_front()
	_patlamalar.append({"p": p, "metin": metin, "renk": renk, "yas": 0.0, "aci": _rng.randf_range(-0.25, 0.25), "olcek": olcek})


func _sayi(p: Vector2, metin: String, renk: Color) -> void:
	_sayilar.append({"p": p + Vector2(_rng.randf_range(-20, 20), 0), "metin": metin, "renk": renk, "yas": 0.0})


func _kayan_ekle(metin: String, renk: Color) -> void:
	_kayan.push_front({"metin": metin, "renk": renk, "yas": 0.0})
	if _kayan.size() > 4:
		_kayan.pop_back()


func _efektler(delta: float) -> void:
	for i in range(_parcaciklar.size() - 1, -1, -1):
		var q: Dictionary = _parcaciklar[i]
		q.yas += delta
		q.h.y += 650.0 * delta
		q.p += q.h * delta
		if q.yas >= q.omur:
			_parcaciklar.remove_at(i)
	for l in [_patlamalar, _sayilar]:
		for i in range(l.size() - 1, -1, -1):
			l[i].yas += delta
			if l[i].yas > 1.0:
				l.remove_at(i)
	for k in _kayan:
		k.yas += delta
	for t in [oyuncu, dusman]:
		if t == null:
			continue
		for i in range(t.solan.size() - 1, -1, -1):
			t.solan[i].yas += delta
			if t.solan[i].yas > 0.22:
				t.solan.remove_at(i)


# --- Çizim ----------------------------------------------------------------------

func _tahta(t: Taraf) -> Vector2:
	return _sol if t.oyuncu else _sag


## Kaptan portresinin ekrandaki yeri (yüzen sayılar için).
func _portre(t: Taraf) -> Vector2:
	return Vector2(_sol.x + 84 + (8 * HC - 84) * 0.5 - 40, 120) if t.oyuncu else Vector2(_sag.x + (8 * HC - 84) * 0.5 - 40, 120)


func _draw() -> void:
	_tuslar.clear()
	var g := size
	# Arka plan: ahşap güverte (sol üstten ışık)
	draw_rect(Rect2(Vector2.ZERO, g), Color(0.2, 0.13, 0.08))
	var tahta_y := 0.0
	while tahta_y < g.y:
		draw_rect(Rect2(0, tahta_y, g.x, 34), Color(0.3, 0.19, 0.11) if int(tahta_y / 36) % 2 == 0 else Color(0.27, 0.17, 0.1))
		draw_line(Vector2(0, tahta_y + 34), Vector2(g.x, tahta_y + 34), Color(0.12, 0.07, 0.04), 2.0)
		tahta_y += 36.0
	draw_rect(Rect2(0, 0, g.x, 140), Color(0.08, 0.05, 0.03, 0.55))
	_ust_bar(oyuncu)
	_ust_bar(dusman)
	_tahta_ciz(oyuncu)
	_tahta_ciz(dusman)
	_orta_ciz()
	_alt_ciz()
	_efekt_ciz()
	if asama == "basla":
		var a := clampf(1.2 - _basla_t, 0.0, 1.0)
		_buyuk_yazi(Vector2(g.x / 2.0, 360), "KILIÇLAR ÇEKİLDİ!" if mod == "bordalama" else ("DÜELLO!" if mod == "duello" else "CANAVAR!"), Color(1, 0.85, 0.35, a), 44)
	if asama == "son":
		_son_ciz()


func _cubuk(r: Rect2, oran: float, renk: Color, yazi := "") -> void:
	draw_rect(r.grow(2), KOYU)
	draw_rect(r, Color(0.05, 0.03, 0.02))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(oran, 0.0, 1.0), r.size.y)), renk)
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(oran, 0.0, 1.0), r.size.y * 0.35)), Color(1, 1, 1, 0.18))
	if yazi != "":
		_metin(Vector2(r.position.x + 6, r.end.y - 3), yazi, int(r.size.y * 0.8), Color(1, 1, 1, 0.95), true)


func _metin(p: Vector2, s: String, boy: int, renk := YAZI, kontur := false) -> void:
	var f := ThemeDB.fallback_font
	if kontur:
		draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, boy, 5, Color(0.08, 0.04, 0.02, renk.a))
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, boy, renk)


func _metin_orta(r: Rect2, s: String, boy: int, renk := YAZI, kontur := false) -> void:
	var f := ThemeDB.fallback_font
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, boy).x
	_metin(r.position + Vector2((r.size.x - w) / 2.0, (r.size.y + boy * 0.72) / 2.0), s, boy, renk, kontur)


func _ust_bar(t: Taraf) -> void:
	var sol := t.oyuncu
	var x0 := _sol.x if sol else _sag.x
	var w := 8 * HC
	# Kaptan figürü
	var pp := Vector2(x0 + 38, 128) if sol else Vector2(x0 + w - 38, 128)
	var sars := Vector2(_rng.randf_range(-4, 4), 0) * t.sarsinti
	draw_circle(pp + Vector2(0, -36), 44, Color(0, 0, 0, 0.35))
	if canavar and not sol:
		CanavarBetik.canavar_ciz(self, canavar_tur, pp + Vector2(0, -40) + sars, PI, 0.55, _zaman, t.can_oran())
	else:
		var an: Array = t.anim.get("kaptan", ["", 0.0])
		# G12: kaptan portresi tek görünüm kaynağından (oyuncu kaptanı her sahnede aynı kıyafetle)
		KG.ciz(self, t.kaptan, pp + sars, Vector2(1, 0.6) if sol else Vector2(-1, 0.6), 0.0, false, 1.45,
			_zaman - float(an[1]) if an[0] != "" else _zaman, str(an[0]), sol and not talim_npc_kaptan())
		if sol:
			KG.kaydet("savas", t.kaptan, true)
	# Ad, can, kalkan
	var bx := x0 + 84 if sol else x0
	var bw := w - 84
	var ad := "Kaptan (sen)" if sol else str(t.kaptan.ad)
	_metin(Vector2(bx, 30), ad, 22, Color(1, 0.88, 0.5) if sol else Color(1, 0.65, 0.55), true)
	if not sol and not canavar:
		_metin(Vector2(bx + bw - 120, 30), ("Seviye %d" % rakip_seviye) if sim_korsan else (("Garnizon %d" % rakip_guc) if garnizon else ("Güç %d/3" % rakip_guc)), 18, Color(1, 0.8, 0.3), true)
	_cubuk(Rect2(bx, 42, bw, 24), t.can_oran(), Color(0.85, 0.22, 0.2) if t.can_oran() > 0.3 else Color(1, 0.4, 0.1), "%d / %d" % [int(ceil(float(t.kaptan.can))), int(t.kaptan.can_max)])
	_cubuk(Rect2(bx, 72, bw, 14), t.kalkan / Rpg.KALKAN_MAX, Color(0.35, 0.62, 1.0), "Kalkan %d" % int(t.kalkan) if t.kalkan > 0 else "")
	# Durum rozetleri: kritik, sabotaj, yavaş, sis, zehir
	var rx := bx
	var rozetler: Array = []
	if t.kritik > 0.04:
		rozetler.append(["Kritik x%.2f" % (1.0 + t.kritik), Color(1, 0.84, 0.2)])
	if t.sabotaj >= 1.0:
		rozetler.append(["Sabotaj %d/3" % int(t.sabotaj), Color(0.78, 0.45, 1)])
	if t.yavas > 0.0:
		rozetler.append(["Yavaş %.0f" % ceil(t.yavas), Color(0.5, 0.75, 1)])
	var mk: int = t.motor.murekkepli_sayisi()
	if mk > 0:
		rozetler.append(["Mürekkep %d" % mk, Color(0.7, 0.6, 0.9)])
	if t.zehir > 0.0:
		rozetler.append(["Zehir", Color(0.5, 0.95, 0.3)])
	if t.siper > 0:
		rozetler.append(["Siper %.0f" % ceil(t.siper_sure), Color(0.6, 0.8, 1)])
	if t.manevra > 0.0:
		rozetler.append(["Manevra -%d%%" % int(round(t.manevra_oran * 100.0)), Color(0.45, 0.75, 1)])
	if t.emir > 0.0:
		rozetler.append(["Emir +%%25 %.0f" % ceil(t.emir), Color(1, 0.82, 0.3)])
	if not sol and not canavar:
		rozetler.append(["Moral %d" % maxi(0, int(t.moral)), Color(1, 0.7, 0.45) if t.moral > 40 else Color(1, 0.4, 0.3)])
	var f := ThemeDB.fallback_font
	for rz in rozetler:
		var yw := f.get_string_size(rz[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 14
		if rx + yw > bx + bw + 4:
			break   # sığmayan rozet çizilmez (orta sütuna taşmasın)
		var rr := Rect2(rx, 96, yw, 22)
		draw_rect(rr, Color(rz[1], 0.25))
		draw_rect(rr, rz[1], false, 1.5)
		_metin(Vector2(rx + 7, 112), rz[0], 15, YAZI)
		rx += yw + 6


func _tahta_ciz(t: Taraf) -> void:
	var o := _tahta(t) + Vector2(_rng.randf_range(-5, 5), _rng.randf_range(-3, 3)) * t.sarsinti
	var alan := Rect2(o, Vector2(8, 8) * HC)
	# Çerçeve: kalın ahşap, kalkan varsa mavi parıltı
	draw_rect(alan.grow(10), Color(0.12, 0.07, 0.03))
	draw_rect(alan.grow(7), Color(0.55, 0.36, 0.17))
	if t.kalkan > 0.0:
		draw_rect(alan.grow(9), Color(0.4, 0.7, 1.0, 0.25 + 0.25 * t.kalkan / Rpg.KALKAN_MAX), false, 4.0)
	draw_rect(alan, Color(0.13, 0.09, 0.07))
	for y in 8:
		for x in 8:
			if (x + y) % 2 == 0:
				draw_rect(Rect2(o + Vector2(x, y) * HC, Vector2(HC, HC)), Color(1, 1, 1, 0.045))
	var m: RefCounted = t.motor
	for i in Motor.N:
		var r: int = m.renk[i]
		if r < 0:
			continue
		var p := _cizim_yeri(t, i, o)
		if p.y < o.y - HC * 0.8:
			continue
		var kutu := Rect2(p, Vector2(HC, HC)).grow(-3)
		var alfa := 1.0
		if p.y < o.y:   # tahtanın üstünden giren taş: belirerek girer
			alfa = clampf(1.0 - (o.y - p.y) / (HC * 0.8), 0.0, 1.0)
		if t.oyuncu and (i == t.secili or t.ipucu.has(i)):
			var a := 0.45 + 0.35 * sin(_zaman * 9.0)
			draw_rect(Rect2(p, Vector2(HC, HC)), Color(1, 1, 0.7, a * (0.7 if i == t.secili else 0.45)))
		if m.murekkep[i] > 0:
			Cizim.murekkep_ciz(self, kutu, _zaman + i * 0.3, int(m.murekkep[i]), alfa)   # G8: taş görünür, rengi gizli
		else:
			Cizim.tas_ciz(self, kutu, r, m.ozel[i], _zaman + i * 0.13, alfa)
		if m.kilit[i] == 1:
			Cizim.kilit_ciz(self, kutu, _zaman)
			if t.kilit_parilti.has(i):
				draw_rect(kutu.grow(4), Color(0.8, 0.55, 1, 0.6 - t.kilit_parilti[i]), false, 3.0)
	for s in t.solan:
		var a: float = 1.0 - s.yas / 0.22
		var b := HC * (0.9 + 0.6 * (1.0 - a))
		var kutu := Rect2(s.p - Vector2(b, b) / 2.0, Vector2(b, b))
		Cizim.tas_ciz(self, kutu, int(s.r), int(s.o), _zaman, a)
		draw_circle(s.p, b * 0.35 * a, Color(1, 1, 0.9, 0.5 * a))
	if t.yavas > 0.0:
		draw_rect(alan.grow(3), Color(0.5, 0.75, 1, 0.35 + 0.2 * sin(_zaman * 6.0)), false, 3.0)
	if t.asama == "coz" and t.motor.kademe >= 2:
		_metin_orta(Rect2(o.x, o.y + 8 * HC + 6, 8 * HC, 26), "Kademe x%d" % t.motor.kademe, 20, Color(1, 0.85, 0.3), true)


func _cizim_yeri(t: Taraf, i: int, o: Vector2) -> Vector2:
	var p := o + Vector2(i % 8, float(i / 8) - t.ofs[i]) * HC
	if (t.asama == "takas" or t.asama == "geri") and (i == t.ta or i == t.tb):
		var diger := t.tb if i == t.ta else t.ta
		var hedef := o + Vector2(diger % 8, diger / 8) * HC
		var k := clampf(t.t, 0.0, 1.0)
		if t.asama == "geri":
			return p.lerp(hedef, sin(k * PI) * 0.45)
		return hedef.lerp(p, k)   # takas yapıldı: eski yerinden yeni yerine kayar
	return p


## Orta sütun: iki kadro (mürettebat paneli) ve renk rehberi.
func _orta_ciz() -> void:
	var x0 := _sol.x + 8 * HC + 14
	var x1 := _sag.x - 14
	var w := x1 - x0
	if w < 120:
		return
	var orta := Rect2(x0, UST - 4, w, 8 * HC + 8)
	draw_rect(orta, Color(0.08, 0.05, 0.03, 0.6))
	var yari := w / 2.0
	_metin_orta(Rect2(x0, UST - 30, w, 24), "BORDALAMA" if mod == "bordalama" and not canavar else ("KAPTAN DÜELLOSU" if mod == "duello" else "CANAVAR SAVAŞI"), 20, Color(1, 0.85, 0.4), true)
	var yg := Rpg.yorgunluk(savas_suresi)
	if yg > 1.0 and asama == "savas":
		# G21(a): uzayan savaşta fırtına — iki taraf da daha çok hasar alır (kilitlenme olmaz)
		_metin_orta(Rect2(x0, UST - 62, w, 26), "FIRTINA! hasar ×%.1f" % yg, 18, Color(1, 0.55 + 0.2 * sin(_zaman * 5.0), 0.4), true)
	elif asama == "savas" and savas_suresi > Rpg.YORGUNLUK_BAS - 15.0:
		_metin_orta(Rect2(x0, UST - 62, w, 26), "Fırtına yaklaşıyor: %d" % int(ceil(Rpg.YORGUNLUK_BAS - savas_suresi)), 15, SOLUK, true)
	if oyuncu.kadro.is_empty() and dusman.kadro.is_empty():
		_rehber(Rect2(x0 + 10, UST + 10, w - 20, 8 * HC - 20))
		return
	_kadro_ciz(oyuncu, Rect2(x0 + 4, UST, yari - 6, 8 * HC))
	if dusman.kadro.is_empty():
		_rehber(Rect2(x0 + yari + 4, UST + 4, yari - 10, 8 * HC - 8))
	else:
		_kadro_ciz(dusman, Rect2(x0 + yari + 2, UST, yari - 6, 8 * HC))


func _kadro_ciz(t: Taraf, r: Rect2) -> void:
	var n := maxi(1, t.kadro.size())
	var h := minf(86.0, r.size.y / n)
	# Sıkışık düzen: 7'den kalabalık kadroda satır 62 px'in altına iner → ad + sınıf tek satır, ince çubuklar (taşma olmaz)
	var sik := h < 62.0
	for k in t.kadro.size():
		var u: Dictionary = t.kadro[k]
		var satir := Rect2(r.position.x, r.position.y + k * h, r.size.x, h - 4)
		var dur := str(u.durum)
		var arka := Color(0.18, 0.12, 0.08, 0.85)
		if dur == "baygin":
			arka = Color(0.4, 0.12, 0.08, 0.6 + 0.3 * sin(_zaman * 6.0))
		elif dur == "olu":
			arka = Color(0.1, 0.1, 0.1, 0.85)
		draw_rect(satir, arka)
		draw_rect(satir, Color(0.55, 0.38, 0.2), false, 1.5)
		# figür: sol taraf sağa, düşman sola bakar
		var fp := Vector2(satir.position.x + 26, satir.end.y - 6) if t.oyuncu else Vector2(satir.end.x - 26, satir.end.y - 6)
		var an: Array = t.anim.get(u.id, ["", 0.0])
		var anim := str(an[0])
		if dur == "olu" or dur == "baygin":
			anim = "death"
		elif anim != "" and _zaman - float(an[1]) > 0.8:
			t.anim.erase(u.id)
			anim = ""
		if dur == "baygin" or dur == "olu":
			fp.x += 14.0 if t.oyuncu else -14.0   # yatan figür panelden taşmasın
		var olc := 0.95 if not sik else clampf(h / 62.0, 0.6, 0.95)
		if dur == "olu" and str(KG.gorunum(u).sayfa) == "":
			KG.yatik_ciz(self, u, fp, 0.9 * olc, true)
		else:
			KG.ciz(self, u, fp, Vector2(1, 0.5) if t.oyuncu else Vector2(-1, 0.5), 0.0, false, olc,
				_zaman - float(an[1]) if anim != "" else _zaman + k, anim)
		# G20: yetenek ikonu + enerji/bekleme halkası (oyuncu: kartın sağı, düşman: figürün solu)
		var ir := clampf(h * 0.3, 10.0, 17.0)
		var im := Vector2(satir.end.x - ir - 5 if t.oyuncu else satir.end.x - 52 - ir, satir.position.y + satir.size.y / 2.0)
		if dur != "olu":
			var ya := Yet.uye_aktif(u)
			_yetenek_ikon(im, ir, str(ya.get("id", "bagiris")), float(u.get("enerji", 0.0)) / 100.0, float(u.get("bekleme", 0.0)),
				t.oyuncu and float(u.get("enerji", 0.0)) >= 100.0 and asama == "savas", dur == "baygin")
		var tx := satir.position.x + 54 if t.oyuncu else satir.position.x + 6
		var tw := satir.size.x - 60 - ir * 2.0 - 8.0
		var sy := satir.position.y
		var sh := satir.size.y
		if sik:
			_metin(Vector2(tx, sy + 15), str(u.ad), 14, YAZI if dur != "olu" else Color(0.6, 0.6, 0.6))
			_metin(Vector2(tx, sy + 28), Rpg.sinif_adi(str(u.sinif)), 11, SOLUK)
		else:
			_metin(Vector2(tx, sy + 18), str(u.ad), 16, YAZI if dur != "olu" else Color(0.6, 0.6, 0.6))
			_metin(Vector2(tx, sy + 34), Rpg.sinif_adi(str(u.sinif)), 13, SOLUK)
		if dur == "olu":
			_metin(Vector2(tx, sy + (sh - 4 if sik else 56)), "ÖLDÜ", 15 if sik else 18, Color(0.9, 0.3, 0.25), true)
			continue
		if dur == "baygin":
			var sure := "(cerrah var)" if Rpg.sinif_ayakta(t.kadro, "cerrah") else "%d sn" % int(ceil(float(u.get("olum_sayaci", 0.0))))
			_metin(Vector2(tx, sy + (sh - 4 if sik else 56)), "BAYGIN " + sure, 13 if sik else 15, Color(1, 0.75, 0.4), true)
			continue
		if sik:
			_cubuk(Rect2(tx, sy + sh - 15, tw, 7), float(u.can) / float(u.can_max), Color(0.85, 0.25, 0.2))
			_cubuk(Rect2(tx, sy + sh - 6, tw, 4), float(u.get("enerji", 0.0)) / 100.0, Color(1, 0.82, 0.25))
		else:
			_cubuk(Rect2(tx, sy + 42, tw, 10), float(u.can) / float(u.can_max), Color(0.85, 0.25, 0.2))
			_cubuk(Rect2(tx, sy + 58, tw, 7), float(u.get("enerji", 0.0)) / 100.0, Color(1, 0.82, 0.25))
		if t.oyuncu and float(u.get("enerji", 0.0)) >= 100.0 and asama == "savas":
			# Hazır yetenek: kart parlar, dokununca çalışır
			var parla := 0.55 + 0.45 * sin(_zaman * 9.0)
			draw_rect(satir.grow(1), Color(1, 0.85, 0.25, parla), false, 3.0)
			_metin(Vector2(im.x - 21, minf(satir.end.y - 2, im.y + ir + 13)), "DOKUN!", 11, Color(1, 0.9, 0.35, parla), true)
			_tuslar.append([satir, "yetenek:%d" % k])


## Renk rehberi (kadrosuz düelloda orta sütunda).
func _rehber(r: Rect2) -> void:
	var satirlar := [[0, "Kırmızı", "hasar + zırh kırma"], [1, "Mavi", "kalkan + yavaşlat"], [2, "Yeşil", "can + zehir sil"],
		[3, "Sarı", "enerji + kritik"], [4, "Mor", "kilit + mürekkep"]]
	var y := r.position.y + 6
	var h := minf(62.0, (r.size.y - 120) / 5.0)
	for s in satirlar:
		Cizim.tas_ciz(self, Rect2(r.position.x, y, 40, 40), s[0], 0, _zaman)
		_metin(Vector2(r.position.x + 48, y + 18), s[1], 17, Cizim.renk(s[0]), true)
		_metin(Vector2(r.position.x + 48, y + 36), s[2], 13, SOLUK)
		y += h
	_metin(Vector2(r.position.x, y + 14), "4'lü: Çizgili · L/T: Fıçı", 14, YAZI)
	_metin(Vector2(r.position.x, y + 32), "5'li: Lanetli Pusula", 14, YAZI)


func _alt_ciz() -> void:
	var y0 := UST + 8 * HC + 34
	var g := size
	# Kayan bilgiler (sol alt)
	for k in _kayan.size():
		var s: Dictionary = _kayan[k]
		var a := clampf(4.0 - s.yas, 0.0, 1.0) * (1.0 - k * 0.18)
		if a <= 0.0:
			continue
		_metin(Vector2(_sol.x, y0 + 22 + k * 22), s.metin, 18 - k, Color(s.renk, a), true)
	# G6: iki gemi yan yana (gemideyken): sınıfa göre büyüklük, top, yelken, sancak, zırh görünür
	if mod != "duello" and not oyuncu_gemi.is_empty():
		var gx := g.x / 2.0
		draw_rect(Rect2(gx - 175, g.y - 34, 350, 34), Color(0.18, 0.4, 0.6, 0.85))
		for i in 6:
			var dx := fmod(_zaman * 20.0 + i * 60.0, 350.0)
			draw_line(Vector2(gx - 175 + dx, g.y - 28 + (i % 2) * 10), Vector2(gx - 160 + dx, g.y - 28 + (i % 2) * 10), Color(1, 1, 1, 0.35), 2.0)
		GemiGorunum.yan_ciz(self, oyuncu_gemi, Vector2(gx - 85, g.y - 26), 0.5, 1.0, _zaman)
		if not dusman_gemi.is_empty():
			GemiGorunum.yan_ciz(self, dusman_gemi, Vector2(gx + 85, g.y - 26), 0.5, -1.0, _zaman + 1.3, 1.0 - dusman.can_oran() * 0.7 - 0.3)
	# G20: kaptan güçleri — oyuncunun büyük düğmesi sol tahtanın sağ altında, düşmanınki sağ tahtanın sol altında
	if asama == "savas" or asama == "basla":
		_kaptan_guc_ciz(oyuncu, Vector2(_sol.x + 8 * HC - 40, g.y - 60), 30.0)
		_kaptan_guc_ciz(dusman, Vector2(_sag.x + 30, g.y - 56), 22.0)
	# Tuşlar (sağ alt): Rehin göster, Kaç
	if asama != "savas":
		return
	var tx := g.x - KENAR
	var tuslar: Array = []
	if mod != "duello":
		var kt := "Kaç %%%d" % int(round(kacis_sansi * 100.0)) if _kac_bekleme <= 0.0 else "Kaç (%d)" % int(ceil(_kac_bekleme))
		tuslar.append(["kac", kt, Color(0.45, 0.2, 0.15) if _kac_bekleme <= 0.0 else Color(0.3, 0.25, 0.22)])
	if not canavar and not talim and not koz_kullanildi and oyun != null and not (oyun.durum.get("rehineler", []) as Array).is_empty():
		tuslar.append(["koz", "Rehini Göster", Color(0.5, 0.35, 0.1)])
	for tt in tuslar:
		var w := 150.0 if tt[0] == "koz" else 110.0
		var r := Rect2(tx - w, g.y - 64, w, 50)
		_tus_ciz(r, tt[1], tt[2])
		_tuslar.append([r, tt[0]])
		tx -= w + 10
	# APM ve hamle bilgisi
	_metin(Vector2(_sag.x + (64 if dusman.kguc != "" else 0), y0 + 30), "Düşman hızı: %d hamle/dk%s" % [int(_apm()), "  (kolay mod)" if Rpg.zorluk == "kolay" else ""], 14, SOLUK)


func _tus_ciz(r: Rect2, yazi: String, renk: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = renk
	sb.border_color = Color(0.95, 0.75, 0.4)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 4
	draw_style_box(sb, r)
	_metin_orta(r, yazi, 20, YAZI, true)


## G20 yetenek ikonu: Sprite Atölye ikonu (yoksa renkli rozet + harf), enerji halkası, bekleme sayacı, hazırken parıltı.
func _yetenek_ikon(m: Vector2, r: float, id: String, oran: float, bekleme: float, hazir: bool, sonuk := false) -> void:
	var renk: Color = YETENEK_RENK.get(id, Color(1, 0.85, 0.4))
	if hazir:
		draw_circle(m, r + 5.0 + 2.0 * sin(_zaman * 8.0), Color(1, 0.88, 0.3, 0.35 + 0.25 * sin(_zaman * 8.0)))
	draw_circle(m, r + 2.5, KOYU)
	draw_circle(m, r, renk.darkened(0.55))
	var tx := V.uretilen(Yet.ikon_yolu(id))
	if tx != null:
		draw_texture_rect(tx, Rect2(m - Vector2(r, r) * 0.95, Vector2(r, r) * 1.9), false)
	else:
		draw_circle(m + Vector2(-r * 0.25, -r * 0.25), r * 0.55, Color(renk, 0.55))
		var f := ThemeDB.fallback_font
		var harf: String = YETENEK_HARF.get(id, "?")
		var b := int(r * 1.15)
		var w := f.get_string_size(harf, HORIZONTAL_ALIGNMENT_LEFT, -1, b).x
		draw_string_outline(f, m + Vector2(-w / 2.0, b * 0.36), harf, HORIZONTAL_ALIGNMENT_LEFT, -1, b, 4, KOYU)
		draw_string(f, m + Vector2(-w / 2.0, b * 0.36), harf, HORIZONTAL_ALIGNMENT_LEFT, -1, b, Color(1, 1, 0.92))
	if bekleme > 0.0 or sonuk:
		draw_circle(m, r, Color(0, 0, 0, 0.55))
		if bekleme > 0.0:
			_metin_orta(Rect2(m - Vector2(r, r), Vector2(r, r) * 2.0), "%d" % int(ceil(bekleme)), int(r * 1.05), Color(1, 1, 1), true)
	# Enerji halkası (bekleme sırasında boş)
	draw_arc(m, r + 1.5, 0.0, TAU, 28, Color(0.15, 0.1, 0.05), 3.0)
	if bekleme <= 0.0 and oran > 0.0:
		draw_arc(m, r + 1.5, -PI / 2.0, -PI / 2.0 + TAU * clampf(oran, 0.0, 1.0), 28, Color(1, 0.85, 0.25) if oran < 1.0 else Color(1, 1, 0.6), 3.0)


## G20: kaptanın özel gücü büyük düğmesi (oyuncu) ya da küçük göstergesi (düşman).
func _kaptan_guc_ciz(t: Taraf, m: Vector2, r: float) -> void:
	if t.kguc == "":
		return
	var hazir := t.kenerji >= 100.0 and t.kbekleme <= 0.0 and asama == "savas"
	_yetenek_ikon(m, r, t.kguc, t.kenerji / 100.0, t.kbekleme, hazir and t.oyuncu)
	var ad := str(Yet.kaptan_gucu(t.kguc).get("ad", ""))
	var f := ThemeDB.fallback_font
	var w := f.get_string_size(ad, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	_metin(m + Vector2(-w / 2.0, r + 17), ad, 13, Color(1, 0.88, 0.5) if hazir else SOLUK, true)
	if t.oyuncu and hazir:
		_tuslar.append([Rect2(m - Vector2(r + 6, r + 6), Vector2(r + 6, r + 6) * 2.0), "kaptan_guc"])


func _bekleyen_puan() -> int:
	var n := 0
	for u in [oyuncu.kaptan] + oyuncu.kadro + oyuncu.yedek:
		n += int(u.get("puan", 0))
	return n


## Yetenek ağacı paneli (savaş sonu kartından ya da oyun menüsünden).
func agac_ac() -> void:
	if oyun == null:
		return
	var p := YetenekAgaci.new()
	add_child(p)
	p.kur(oyun.kaptan(), oyun.kadro())


func _efekt_ciz() -> void:
	for q in _parcaciklar:
		var tx: Texture2D = q.doku
		var a: float = 1.0 - q.yas / q.omur
		var b: Vector2 = tx.get_size() * q.boy
		draw_texture_rect(tx, Rect2(q.p - b / 2.0, b), false, Color(q.renk.lightened(0.3), a))
	var font := V.font()
	for b in _patlamalar:
		var y: float = b.yas
		var olcek: float = (lerpf(0.2, 1.2, y / 0.12) if y < 0.12 else (lerpf(1.2, 1.0, (y - 0.12) / 0.1) if y < 0.22 else 1.0)) * b.olcek
		var a := clampf((0.75 - y) / 0.25, 0.0, 1.0)   # G8: daha kısa ömür
		olcek *= 0.8
		draw_set_transform(b.p, b.aci, Vector2(olcek, olcek))
		var yildiz := PackedVector2Array()
		var golge := PackedVector2Array()
		for i in 20:
			var rr := 58.0 if i % 2 == 0 else 36.0
			var v := Vector2.from_angle(TAU * i / 20.0) * Vector2(rr * 1.3, rr)
			yildiz.append(v)
			golge.append(v * 1.12)
		draw_colored_polygon(golge, Color(0.15, 0.05, 0.02, a * 0.3))   # G8: koyu gölge hafif (taşlar arkadan görünür)
		draw_colored_polygon(yildiz, Color(b.renk, a * 0.7))
		var s := font.get_string_size(b.metin, HORIZONTAL_ALIGNMENT_LEFT, -1, 28)
		draw_string_outline(font, Vector2(-s.x / 2.0, 10), b.metin, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 7, Color(0.25, 0.05, 0.02, a))
		draw_string(font, Vector2(-s.x / 2.0, 10), b.metin, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 1, a))
	draw_set_transform(Vector2.ZERO)
	for s in _sayilar:
		var a := clampf((1.0 - s.yas) / 0.4, 0.0, 1.0)
		_metin(s.p + Vector2(0, -50.0 * s.yas), s.metin, 26, Color(s.renk, a), true)


func _buyuk_yazi(m: Vector2, s: String, renk: Color, boy: int) -> void:
	var f := ThemeDB.fallback_font
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, boy).x
	draw_string_outline(f, m - Vector2(w / 2.0, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, boy, 12, Color(0.1, 0.03, 0.01, renk.a))
	draw_string(f, m - Vector2(w / 2.0, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, boy, renk)


## Sonuç kartı: ganimet, rehineler, ölenler, istatistik.
func _son_ciz() -> void:
	var g := size
	draw_rect(Rect2(Vector2.ZERO, g), Color(0, 0, 0, 0.55))
	var r := Rect2(g.x / 2.0 - 330, 70, 660, 560)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.2, 0.13, 0.08, 0.97)
	sb.border_color = Color(0.9, 0.7, 0.35)
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(16)
	draw_style_box(sb, r)
	var baslik: String = {"zafer": "ZAFER!", "yenilgi": "YENİLDİN", "kacis": "KAÇTIN"}.get(sonuc, sonuc)
	_buyuk_yazi(Vector2(g.x / 2.0, r.position.y + 62), baslik, Color(1, 0.85, 0.3) if sonuc == "zafer" else Color(1, 0.5, 0.4), 48)
	var y := r.position.y + 110
	var x := r.position.x + 36
	if teslim:
		_metin(Vector2(x, y), "%s teslim oldu: tayfası silahlarını bıraktı." % rakip_ad, 19, Color(1, 0.85, 0.5))
		y += 30
	if sonuc == "zafer":
		_metin(Vector2(x, y), "Ganimet: %d altın (%%25 bakım payı onarıma)" % int(rapor.get("ganimet", 0)), 21, Color(1, 0.88, 0.4))
		y += 34
	_metin(Vector2(x, y), "En uzun kombo x%d · özel taş %d · verilen hasar %d · alınan %d" % [rapor.kombo, rapor.ozel, rapor.hasar, rapor.alinan], 17, SOLUK)
	y += 40
	var rh: Array = rapor.get("rehineler", [])
	if not rh.is_empty():
		_metin(Vector2(x, y), "Rehin alınanlar (ambara):", 20, Color(1, 0.8, 0.4))
		y += 28
		for h in rh:
			_metin(Vector2(x + 16, y), "• %s — %s, değeri %d altın" % [h.ad, "DÜŞMAN KAPTANI" if h.kaptan_mi else Rpg.sinif_adi(h.sinif), h.deger], 18, YAZI)
			y += 26
		_metin(Vector2(x + 16, y), "Limanda fidye, esir takası, ikna ya da sonraki savaşta koz.", 15, SOLUK)
		y += 34
	elif sonuc == "zafer" and not canavar:
		_metin(Vector2(x, y), "Rehin alınamadı (baygın düşman yok ya da ambar dolu).", 17, SOLUK)
		y += 34
	var ol: Array = rapor.get("olenler", [])
	if not ol.is_empty():
		_metin(Vector2(x, y), "Kaybedilen mürettebat: " + ", ".join(ol), 19, Color(1, 0.45, 0.4))
		y += 30
	var yarali := oyuncu.kadro.filter(func(u): return u.durum == "yarali")
	if not yarali.is_empty():
		_metin(Vector2(x, y), "Yaralılar limanda iyileşir: " + ", ".join(yarali.map(func(u): return str(u.ad))), 17, SOLUK)
		y += 28
	# G20: deneyim ve seviye
	if int(rapor.get("deneyim", 0)) > 0:
		var sa: Array = rapor.get("seviye_atlayan", [])
		_metin(Vector2(x, y), "Deneyim +%d%s" % [int(rapor.deneyim), ("  ·  Seviye atlayan: " + ", ".join(sa)) if not sa.is_empty() else ""], 17, Color(0.75, 0.9, 1))
		y += 28
	var br := Rect2(g.x / 2.0 - 90, r.end.y - 76, 180, 56)
	var puan := _bekleyen_puan()
	if puan > 0 and oyun != null:
		br.position.x = g.x / 2.0 + 10
		var ar := Rect2(g.x / 2.0 - 250, r.end.y - 76, 240, 56)
		_tus_ciz(ar, "Yetenek Ağacı (%d)" % puan, Color(0.2, 0.32, 0.45))
		_tuslar.append([ar, "agac"])
	_tus_ciz(br, "Devam", Color(0.4, 0.28, 0.12))
	_tuslar.append([br, "devam"])


# --- Deneme ve önizleme yardımcıları --------------------------------------------------

## Test botu: oyuncu tarafında AI ile en iyi hamleyi oynar.
func bot_hamle() -> bool:
	if asama != "savas" or oyuncu.asama != "bekle":
		return false
	var h := AI.hamle_sec(oyuncu.motor, {"kolay": false, "can_oran": oyuncu.can_oran(), "kalkan": oyuncu.kalkan, "rakip_kalkan": dusman.kalkan}, _rng)
	if h.is_empty():
		return false
	return takas_dene(oyuncu, h.a, h.b)


## Önizleme: tahtaya özel taşlar ve bir kilit koyar (ekran görüntüsünde hepsi görünsün).
func vitrin() -> void:
	var m: RefCounted = oyuncu.motor
	m.ozel[2 * 8 + 2] = Motor.OZ_YATAY
	m.ozel[5 * 8 + 6] = Motor.OZ_DIKEY
	m.ozel[6 * 8 + 1] = Motor.OZ_VARIL
	m.ozel[4 * 8 + 4] = Motor.OZ_PUSULA
	m.renk[4 * 8 + 4] = Motor.PUSULA_RENK
	for i in dusman.motor.kilitle(4):
		dusman.kilit_parilti[i] = 0.0
