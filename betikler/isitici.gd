extends Node2D
## G22: ISITICI (warm-up). Yazı tipi glifleri her (boyut, kontur) çifti için ilk kullanıldığı karede çiziliyordu:
## liman ekranı / savaş ilk açılışında 20-30 ms takılmanın büyük kısmı buydu (46 boyut ≈ 80 ms masaüstü).
## Oyun başında, kare başına küçük bir bütçeyle (~1,5 ms), oyunda gerçekten kullanılan boyutların Türkçe glifleri
## ekran dışına bir kez çizilerek önbelleğe alınır; sonra düğüm kendini siler. Görüntüye hiçbir etkisi yoktur.

const V := preload("res://betikler/varlik.gd")
const BUTCE_US := 1500
## Oyunda kullanılan (boyut, kontur) çiftleri — `-- --performans` sonunda FontFile.get_size_cache_list ile ölçüldü.
const VARSAYILAN := [[16, 0], [20, 0], [14, 0], [18, 0], [15, 0], [13, 0], [12, 0], [17, 0], [22, 0], [24, 0], [26, 0],
	[30, 0], [11, 0], [19, 0], [21, 0], [25, 0], [28, 0], [44, 0], [48, 0],
	[13, 4], [14, 4], [15, 4], [19, 4], [20, 4], [21, 4], [22, 4], [24, 4], [25, 4], [30, 4],
	[11, 5], [13, 5], [15, 5], [16, 5], [17, 5], [18, 5], [19, 5], [20, 5], [22, 5], [26, 5],
	[20, 6], [30, 6], [26, 7], [28, 7], [30, 8], [34, 8], [44, 12], [48, 12]]
const COMIC := [[16, 0], [28, 0], [28, 7], [22, 0], [22, 6], [34, 8], [40, 8]]
const HARFLER := "ABCÇDEFGĞHIİJKLMNOÖPRSŞTUÜVYZXWQ abcçdefgğhıijklmnoöprsştuüvyzxwq0123456789.,:;!?%+-/()'\"×·—…<>=*#@&_[]"

var _is: Array = []   # [font, boy, kontur, parça]
var bitti := false


func _ready() -> void:
	# Taş atlası (savaş tahtası çizim çağrılarını toplar) — ebeveyn kurulumu bitince
	var ebeveyn := get_parent()
	(func(): preload("res://betikler/harita/cizim.gd").atlas_kur(ebeveyn)).call_deferred()
	# Karo atlası (ada/kayalık karoları tek doku) — hazır olunca yüklü dünya parçaları yeniden çizilir
	(func():
		if await V.karo_atlasi_kur(ebeveyn) and ebeveyn.get("deniz") != null:
			for n in ebeveyn.deniz.yuklu.values():
				n.queue_redraw()
	).call_deferred()
	position = Vector2(-100000, -100000)
	z_index = -100
	var parcalar: Array = [HARFLER.substr(0, 48), HARFLER.substr(48)]
	for c in VARSAYILAN:
		for p in parcalar:
			_is.append([ThemeDB.fallback_font, c[0], c[1], p])
	var cf: Font = V.font()
	for c in COMIC:
		_is.append([cf, c[0], c[1], "ABCDEFGHIJLMNOPRSTUVYZ!?0123456789"])


func _process(_d: float) -> void:
	if _is.is_empty():
		bitti = true
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t0 := Time.get_ticks_usec()
	while not _is.is_empty() and Time.get_ticks_usec() - t0 < BUTCE_US:
		var i: Array = _is.pop_front()
		var f: Font = i[0]
		if int(i[2]) > 0:
			draw_string_outline(f, Vector2.ZERO, str(i[3]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(i[1]), int(i[2]), Color.BLACK)
		draw_string(f, Vector2.ZERO, str(i[3]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(i[1]), Color.WHITE)

