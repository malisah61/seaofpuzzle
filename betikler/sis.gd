extends Sprite2D
## Keşfedilmemiş denizi örten DENİZ SİSİ (G1 düzeltmesi, 29 Kasım).
## Eskiden sis hücre hücre neredeyse siyah (%92 koyu) dikdörtgenlerle çiziliyordu ve keşif yarıçapı ekranın
## yarı köşegeninden (≈734 px) küçüktü: gemi ilerlerken ekranın önü/köşeleri siyah görünüyor, gemi yaklaşınca
## "yükleniyordu". Şimdi:
##  - sis hücre başına 1 piksellik küçük bir dokudur (yumuşak kenarlı, doğrusal süzgeç) → tek çizim çağrısı,
##    açılan hücrede yalnız bir piksel güncellenir (telefon dostu);
##  - rengi siyah değil, açık deniz pusu: altındaki deniz dokusu görünmeye devam eder;
##  - keşif ekranı + 1-2 hücre önden yapılır (deniz.gd KESIF_YARICAP ve gemi yönünde ileri bakış).

const PUS := Color(0.78, 0.86, 0.92, 0.62)     # keşfedilmemiş: açık mavi-gri pus (deniz rengi altından görünür)
const ACIK := Color(0.78, 0.86, 0.92, 0.0)

var deniz: Node2D
var _img: Image
var _doku: ImageTexture
var _kirli := false


func _ready() -> void:
	centered = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if deniz != null:
		_kur()


func _kur() -> void:
	_img = Image.create(deniz.sis_w, deniz.sis_h, false, Image.FORMAT_RGBA8)
	for y in deniz.sis_h:
		for x in deniz.sis_w:
			_img.set_pixel(x, y, ACIK if deniz.acik[y * deniz.sis_w + x] == 1 else PUS)
	_doku = ImageTexture.create_from_image(_img)
	texture = _doku
	scale = Vector2(deniz.HUCRE, deniz.HUCRE)
	# Yarım hücre kaydırma: doğrusal süzgeçte piksel merkezleri hücre merkezlerine otursun
	position = Vector2.ZERO


## Yeni hücre açılınca çağrılır (bir sonraki karede doku güncellenir).
func yenile() -> void:
	_kirli = true


func _process(_d: float) -> void:
	if not _kirli or deniz == null:
		return
	_kirli = false
	if _img == null or _img.get_width() != deniz.sis_w:
		_kur()
		return
	for y in deniz.sis_h:
		for x in deniz.sis_w:
			var hedef := ACIK if deniz.acik[y * deniz.sis_w + x] == 1 else PUS
			if _img.get_pixel(x, y).a != hedef.a:
				_img.set_pixel(x, y, hedef)
	_doku.update(_img)


## Test: noktadaki sis örtüsü (0 = açık, PUS.a = örtülü). Siyah değil, açık renkli mi?
func ortu(p: Vector2) -> Color:
	if _img == null:
		return ACIK
	var x := clampi(int(p.x / deniz.HUCRE), 0, deniz.sis_w - 1)
	var y := clampi(int(p.y / deniz.HUCRE), 0, deniz.sis_h - 1)
	return _img.get_pixel(x, y)
