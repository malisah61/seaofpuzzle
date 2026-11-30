extends RefCounted
## Görsel/ses varlıklarının tek yerden yüklenmesi (önbellekli).
## Temel varlıklar Kenney CC0 paketlerinden: bkz. varliklar/LISANS.md
## SPRITE ATÖLYE: kullanıcının kendi görsel üreticisinden gelen görseller varliklar/uretilen/ altına konur
## (sipariş listesi: varliklar/siparis.json). Aynı yolda üretilmiş bir görsel varsa doku() onu tercih eder;
## yoksa Kenney görseline (ya da kodla çizime) düşülür — oyun görsel eksik diye asla bozulmaz.

const KOK := "res://varliklar/"
const URETILEN := "res://varliklar/uretilen/"
static var _dokular := {}
static var _uretilen := {}
static var _font: Font


static func doku(yol: String) -> Texture2D:
	if not _dokular.has(yol):
		var u := uretilen(yol)
		if u != null:
			_dokular[yol] = u
		elif _bekleyen.has(KOK + yol):
			_dokular[yol] = ResourceLoader.load_threaded_get(KOK + yol)   # arka planda yükleniyordu
			_bekleyen.erase(KOK + yol)
		else:
			_dokular[yol] = load(KOK + yol)
	return _dokular[yol]


static var _bekleyen := {}


## Harita dokularını arka planda önden yükler (G1): gemi bir bölgeye varmadan karo, gemi ve canavar dokuları
## hazır olur, ilk görüldükleri karede takılma/boş kare olmaz. doku() bekleyen isteği tamamlar.
static func on_yukle(yollar: Array) -> int:
	var n := 0
	for yol in yollar:
		var tam: String = KOK + str(yol)
		if _dokular.has(yol) or _bekleyen.has(tam) or not ResourceLoader.exists(tam):
			continue
		if ResourceLoader.load_threaded_request(tam) == OK:
			_bekleyen[tam] = true
			n += 1
	return n


## Sprite Atölye'de üretilmiş görsel (varliklar/uretilen/<yol>); yoksa null.
static func uretilen(yol: String) -> Texture2D:
	if not _uretilen.has(yol):
		var tam := URETILEN + yol
		_uretilen[yol] = load(tam) if ResourceLoader.exists(tam) else null
	return _uretilen[yol]


static func karo(no: int) -> Texture2D:
	if no >= 0 and no < _karo_atlas.size() and _karo_atlas[no] != null:
		return _karo_atlas[no]
	return doku("karo/tile_%02d.png" % no)


# --- G22: karo atlası ------------------------------------------------------------------------
## Ada/kayalık karoları (96 ayrı 64 px doku) her karede dokular arasında geçiş yaptığı için ayrı ayrı çizim çağrısı
## oluyordu. Açılışta hepsi ekran dışı bir SubViewport'ta tek dokuya (10×10, hücre 68 px) birebir piksel çizilir;
## her karonun kenar pikselleri 2 px dışarı uzatılır (kamera kayarken/yakınlaşırken dikiş olmasın, ayrı dokudaki
## kenara-kıstırma ile aynı). karo() bundan sonra aynı atlasa işaret eden AtlasTexture döndürür → toplu çizim.
## Headless'ta (çizim yok) eski ayrı dokular kalır.
const KARO_SAYI := 96
const KARO_BOY := 64
const KARO_PAY := 2
static var _karo_atlas: Array = []
static var karo_atlas_doku: Texture2D = null


class _KaroCizer extends Node2D:
	var dokular: Array = []

	func _draw() -> void:
		var h := KARO_BOY + 2 * KARO_PAY
		var b := float(KARO_BOY)
		var p := float(KARO_PAY)
		for no in range(1, dokular.size()):
			var t: Texture2D = dokular[no]
			if t == null:
				continue
			var c := Vector2(((no - 1) % 10) * h + KARO_PAY, ((no - 1) / 10) * h + KARO_PAY)
			# kenar uzatma: yalnız pay alanına, kenar şeridi esnetilerek (iç piksellere dokunmaz)
			draw_texture_rect_region(t, Rect2(c + Vector2(-p, 0), Vector2(p, b)), Rect2(0, 0, 1, b))
			draw_texture_rect_region(t, Rect2(c + Vector2(b, 0), Vector2(p, b)), Rect2(b - 1, 0, 1, b))
			draw_texture_rect_region(t, Rect2(c + Vector2(0, -p), Vector2(b, p)), Rect2(0, 0, b, 1))
			draw_texture_rect_region(t, Rect2(c + Vector2(0, b), Vector2(b, p)), Rect2(0, b - 1, b, 1))
			draw_texture_rect_region(t, Rect2(c + Vector2(-p, -p), Vector2(p, p)), Rect2(0, 0, 1, 1))
			draw_texture_rect_region(t, Rect2(c + Vector2(b, -p), Vector2(p, p)), Rect2(b - 1, 0, 1, 1))
			draw_texture_rect_region(t, Rect2(c + Vector2(-p, b), Vector2(p, p)), Rect2(0, b - 1, 1, 1))
			draw_texture_rect_region(t, Rect2(c + Vector2(b, b), Vector2(p, p)), Rect2(b - 1, b - 1, 1, 1))
			draw_texture_rect(t, Rect2(c, Vector2(b, b)), false)


static func karo_atlasi_kur(ebeveyn: Node) -> bool:
	if karo_atlas_doku != null or DisplayServer.get_name() == "headless":
		return false
	var dokular: Array = [null]
	for no in range(1, KARO_SAYI + 1):
		var t: Texture2D = doku("karo/tile_%02d.png" % no)
		dokular.append(t if t != null and t.get_size() == Vector2(KARO_BOY, KARO_BOY) else null)
	var h := KARO_BOY + 2 * KARO_PAY
	var vp := SubViewport.new()
	vp.size = Vector2i(10 * h, int(ceil(KARO_SAYI / 10.0)) * h)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var c := _KaroCizer.new()
	c.dokular = dokular
	vp.add_child(c)
	ebeveyn.add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		return false
	img.convert(Image.FORMAT_RGBA8)
	duz_alfa(img)
	karo_atlas_doku = ImageTexture.create_from_image(img)
	_karo_atlas.resize(KARO_SAYI + 1)
	for no in range(1, KARO_SAYI + 1):
		if dokular[no] == null:
			continue
		var at := AtlasTexture.new()
		at.atlas = karo_atlas_doku
		at.region = Rect2(((no - 1) % 10) * h + KARO_PAY, ((no - 1) / 10) * h + KARO_PAY, KARO_BOY, KARO_BOY)
		_karo_atlas[no] = at
	return true


## Saydam SubViewport'a çizilen renk alfayla çarpılmış (premultiplied) okunur: düz alfaya geri çevirir ve saydam
## piksellerin rengini komşudan doldurur (ayrı dokudaki içe aktarma ayarıyla aynı sonuç).
static func duz_alfa(img: Image) -> void:
	var veri := img.get_data()
	for i in range(0, veri.size(), 4):
		var a := veri[i + 3]
		if a > 0 and a < 255:
			veri[i] = mini(255, int(round(veri[i] * 255.0 / a)))
			veri[i + 1] = mini(255, int(round(veri[i + 1] * 255.0 / a)))
			veri[i + 2] = mini(255, int(round(veri[i + 2] * 255.0 / a)))
	img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, veri)
	# Tamamen saydam piksellerin rengi siyah okunur; içe aktarmadaki "fix_alpha_border" gibi komşu renkle doldur
	# (yoksa doğrusal süzmede saydam kenarlarda koyu saçak olur)
	img.fix_alpha_edges()


## Başlık ve patlama yazıları için çizgi roman fontu. Türkçe harfler sistem fontuna düşer.
static func font() -> Font:
	if _font == null:
		var f: FontFile = load(KOK + "font/kenney_future.ttf")
		f.fallbacks = [ThemeDB.fallback_font]
		_font = f
	return _font
