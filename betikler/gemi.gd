extends Node2D
## Oyuncunun gemisi: dokunulan noktaya gider. Hız rüzgara, gövde hasarına ve sintinedeki suya bağlıdır.
## Yapay zekâ tayfa boş istasyonları yavaşça çalıştırır; oyuncunun puzzle'ları çok daha etkilidir.

signal hasar_aldi(miktar: float)

const V := preload("res://betikler/varlik.gd")
const GemiGorunum := preload("res://betikler/gemi_gorunum.gd")
const Dukkan := preload("res://betikler/dukkan.gd")
const OLCEK := 0.85
const HIZ_TABAN := 175.0
const DONUS_HIZI := 2.4

var hedef := Vector2.ZERO
var hareketli := false
var govde := 100.0   # gövde sağlığı (Tamir puzzle'ı onarır)
var su := 0.0        # sintinedeki su (Pompa puzzle'ı boşaltır)
var ruzgar := 55.0   # yelken gücü (Yelken puzzle'ı doldurur)
var yapay_tayfa := true
# Savaş jetonları (2. aşama): hareket jetonları Yelken'den, gülleler Top puzzle'ından gelir.
const JETON_SINIR := 16
const MERMI_SINIR := 12
var hareket := 4
var mermi := {"demir": 4, "zincir": 0, "ates": 0, "harpun": 0}   # harpun: deniz canavarlarına karşı
var _tayfa_jeton := 0.0
var renk := 4        # oyuncu: mavi yelkenli
var _iz: Array = []  # [konum, yaş]
var _iz_sayac := 0.0
var _zaman := 0.0
var veri: Dictionary = {}   # oyun.durum.gemi (sınıf, yükseltmeler, eşyalar) — katmanlı çizim ve hız (G6)
var joy := Vector2.ZERO   # sanal joystick yönü (oyun.gd her karede verir); boşsa dokunulan hedefe gidilir


func hedef_ver(p: Vector2) -> void:
	hedef = p
	hareketli = true


func hiz_carpani() -> float:
	var sinif_hiz := Dukkan.gemi_harita_hiz(veri) if not veri.is_empty() else 1.0
	return (0.4 + 0.6 * ruzgar / 100.0) * (1.0 - 0.55 * su / 100.0) * (0.6 + 0.4 * govde / 100.0) * sinif_hiz


func jeton_ekle(tur: String, n: int) -> void:
	if tur == "hareket":
		hareket = mini(JETON_SINIR, hareket + n)
	elif mermi.has(tur):
		mermi[tur] = mini(MERMI_SINIR, mermi[tur] + n)


func hasar_ver(m: float) -> void:
	govde = clampf(govde - m, 0.0, 100.0)
	hasar_aldi.emit(m)


func _process(delta: float) -> void:
	_zaman += delta
	# Doğal yıpranma: seyir rüzgarı tüketir ve gövdeyi yorar.
	if hareketli:
		ruzgar -= 3.2 * delta
		govde -= 0.22 * delta
	# Hasarlı gövde su alır.
	su += (100.0 - govde) * 0.014 * delta
	if yapay_tayfa:
		ruzgar += 1.3 * delta
		govde += 0.12 * delta
		su -= 0.3 * delta
		# Yapay tayfa savaş için yavaşça jeton biriktirir (en çok 4'e kadar).
		_tayfa_jeton += delta
		if _tayfa_jeton >= 7.0:
			_tayfa_jeton = 0.0
			if hareket < 4:
				hareket += 1
			if mermi.demir < 4:
				mermi.demir += 1
	ruzgar = clampf(ruzgar, 0.0, 100.0)
	govde = clampf(govde, 0.0, 100.0)
	su = clampf(su, 0.0, 100.0)

	var itki := 1.0
	if joy != Vector2.ZERO:
		# Joystick: dümen doğrudan parmağın yönüne kırılır, itme gücü hızı belirler
		hedef = position + joy.normalized() * 160.0
		hareketli = true
		itki = clampf(joy.length(), 0.45, 1.0)
	if hareketli:
		var fark := hedef - position
		if fark.length() < 10.0:
			hareketli = false
		else:
			rotation = rotate_toward(rotation, fark.angle(), DONUS_HIZI * delta)
			var ileri := Vector2.RIGHT.rotated(rotation)
			var hizalama := maxf(0.15, ileri.dot(fark.normalized()))
			position += ileri * HIZ_TABAN * hiz_carpani() * hizalama * itki * delta
			_iz_sayac += delta
			if _iz_sayac > 0.06:
				_iz_sayac = 0.0
				_iz.append([position - ileri * 36.0, 0.0])
	for i in range(_iz.size() - 1, -1, -1):
		_iz[i][1] += delta
		if _iz[i][1] > 1.6:
			_iz.remove_at(i)
	queue_redraw()


func _draw() -> void:
	# Köpük izi (dünya koordinatından yerel koordinata çevrilir)
	for nokta in _iz:
		var yas: float = nokta[1]
		var p := to_local(nokta[0])
		draw_circle(p, 6.0 + yas * 14.0, Color(1, 1, 1, 0.35 * (1.0 - yas / 1.6)))
	if not veri.is_empty():
		# Katmanlı gemi (G6): sınıfa göre boy, top/yelken/direk/bayrak/fener/zırh katmanları; yerel +X = pruva
		var renk_tonu := Color(1, 1, 1).lerp(Color(0.6, 0.75, 0.95), su / 100.0 * 0.6)
		GemiGorunum.ciz(self, veri, Vector2.ZERO, 0.0, 1.0, _zaman, (1.0 - govde / 100.0) * 0.7 + (1.0 - renk_tonu.r) * 0.3)
		return
	# Eski Kenney gemi sprite'ı (veri yoksa): pruva aşağı baktığı için -90° döndürülür.
	var seviye := 0
	if govde < 30.0:
		seviye = 2
	elif govde < 65.0:
		seviye = 1
	var t: Texture2D = V.doku("gemiler/gemi_%02d.png" % (renk + 1 + seviye * 6))
	var sallanma := sin(_zaman * 2.0) * 0.04
	var renk_tonu2 := Color(1, 1, 1).lerp(Color(0.6, 0.75, 0.95), su / 100.0 * 0.6)
	draw_set_transform(Vector2(4, 6), -PI / 2.0 + sallanma, Vector2(OLCEK, OLCEK))
	draw_texture(t, -t.get_size() / 2.0, Color(0, 0, 0, 0.22))
	draw_set_transform(Vector2.ZERO, -PI / 2.0 + sallanma, Vector2(OLCEK, OLCEK))
	draw_texture(t, -t.get_size() / 2.0, renk_tonu2)
	draw_set_transform(Vector2.ZERO)
