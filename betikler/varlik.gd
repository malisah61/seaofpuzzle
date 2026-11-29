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
	return doku("karo/tile_%02d.png" % no)


## Başlık ve patlama yazıları için çizgi roman fontu. Türkçe harfler sistem fontuna düşer.
static func font() -> Font:
	if _font == null:
		var f: FontFile = load(KOK + "font/kenney_future.ttf")
		f.fallbacks = [ThemeDB.fallback_font]
		_font = f
	return _font
